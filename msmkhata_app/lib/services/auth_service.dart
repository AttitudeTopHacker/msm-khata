import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:shared_preferences/shared_preferences.dart';
import '../config/api_config.dart';

import 'connectivity_service.dart';
import 'desktop_auth_service.dart';
import 'google_drive_service.dart';
import 'sync_service.dart';
import 'grocery_service.dart';
import 'routine_service.dart';
import 'account_service.dart';
import 'security_service.dart';

class AuthService {
  static SupabaseClient get _client => Supabase.instance.client;

  static const String _kIsLoggedInKey = 'msm_auth_is_logged_in';
  static const String _kCachedUserIdKey = 'msm_auth_user_id';
  static const String _kCachedUserEmailKey = 'msm_auth_user_email';
  static const String _kCachedUserNameKey = 'msm_auth_user_name';
  static const String _kCachedAvatarUrlKey = 'msm_auth_avatar_url';

  static bool isPersistentLoggedIn = false;
  static String? cachedUserId;
  static String? cachedUserEmail;
  static String? cachedDisplayName;
  static String? cachedAvatarUrl;

  /// Emits true when the server explicitly rejects/revokes the refresh token
  /// (never triggered by offline/network errors).
  static final ValueNotifier<bool> sessionExpiredNotifier = ValueNotifier<bool>(false);

  static bool _initialized = false;
  static StreamSubscription<AuthState>? _authStateSub;
  static Future<bool>? _refreshInFlight;

  /// Initialize and restore persistent authentication state
  static Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final prefs = await SharedPreferences.getInstance();
      isPersistentLoggedIn = prefs.getBool(_kIsLoggedInKey) ?? false;
      cachedUserId = prefs.getString(_kCachedUserIdKey);
      cachedUserEmail = prefs.getString(_kCachedUserEmailKey);
      cachedDisplayName = prefs.getString(_kCachedUserNameKey);
      cachedAvatarUrl = prefs.getString(_kCachedAvatarUrlKey);

      // Check current Supabase session on startup
      final session = currentSession;
      if (session != null) {
        isPersistentLoggedIn = true;
        cachedUserId = session.user.id;
        cachedUserEmail = session.user.email;
        final meta = session.user.userMetadata ?? {};
        cachedDisplayName = meta['full_name'] ?? meta['name'] ?? session.user.email?.split('@').first;
        cachedAvatarUrl = meta['avatar_url'] ?? meta['picture'];
        await _saveLoginState(prefs);
      }

      // Listen to Supabase auth events (single subscription)
      await _authStateSub?.cancel();
      _authStateSub = _client.auth.onAuthStateChange.listen((data) async {
        final s = data.session;
        if (data.event == AuthChangeEvent.signedOut) {
          isPersistentLoggedIn = false;
          sessionExpiredNotifier.value = false;
          cachedUserId = null;
          cachedUserEmail = null;
          cachedDisplayName = null;
          cachedAvatarUrl = null;
          try {
            final p = await SharedPreferences.getInstance();
            await p.remove(_kIsLoggedInKey);
            await p.remove(_kCachedUserIdKey);
            await p.remove(_kCachedUserEmailKey);
            await p.remove(_kCachedUserNameKey);
            await p.remove(_kCachedAvatarUrlKey);
            await clearGoogleAccessToken();
          } catch (_) {}

          // Master Purge on signedOut event (local device cache only; cloud intact)
          try {
            await SyncService.clearCache();
            await GroceryService.clearAllData();
            await RoutineService.clearAllData();
            await AccountService.resetToDefault();
          } catch (_) {}
        } else if (s != null) {
          isPersistentLoggedIn = true;
          sessionExpiredNotifier.value = false;
          cachedUserId = s.user.id;
          cachedUserEmail = s.user.email;
          final meta = s.user.userMetadata ?? {};
          cachedDisplayName = meta['full_name'] ?? meta['name'] ?? s.user.email?.split('@').first;
          cachedAvatarUrl = meta['avatar_url'] ?? meta['picture'];
          if (s.providerToken != null && s.providerToken!.isNotEmpty) {
            await saveGoogleAccessToken(s.providerToken!);
          }
          final p = await SharedPreferences.getInstance();
          await _saveLoginState(p);

          // Trigger cloud hydration on explicit fresh sign-in while online;
          // initialSession / tokenRefreshed are handled cleanly by startup sync without wiping other books.
          if (data.event == AuthChangeEvent.signedIn && ConnectivityService().isOnline.value) {
            AccountService.syncAccounts();
            SyncService.syncAll(forceFull: false);
            GroceryService.fetchStores();
            RoutineService.fetchEntries();
            RoutineService.fetchCategories();
          }
        }
      });

      // Silently refresh expired session without kicking user out
      ensureSessionRefreshed();
    } catch (e) {
      debugPrint('AuthService init notice: $e');
    }
  }

  static Future<void> _saveLoginState(SharedPreferences p) async {
    try {
      await p.setBool(_kIsLoggedInKey, true);
      if (cachedUserId != null) await p.setString(_kCachedUserIdKey, cachedUserId!);
      if (cachedUserEmail != null) await p.setString(_kCachedUserEmailKey, cachedUserEmail!);
      if (cachedDisplayName != null) await p.setString(_kCachedUserNameKey, cachedDisplayName!);
      if (cachedAvatarUrl != null) await p.setString(_kCachedAvatarUrlKey, cachedAvatarUrl!);
    } catch (_) {}
  }

  /// Silently refresh the session without logging out or interrupting the user.
  /// Concurrent callers await the same in-flight refresh.
  static Future<bool> ensureSessionRefreshed() {
    if (!isPersistentLoggedIn) return Future.value(true);
    if (_refreshInFlight != null) return _refreshInFlight!;
    _refreshInFlight = _performSessionRefresh().whenComplete(() {
      _refreshInFlight = null;
    });
    return _refreshInFlight!;
  }

  static Future<bool> _performSessionRefresh() async {
    if (!ConnectivityService().isOnline.value) return false;
    try {
      final session = currentSession;
      if (session == null || session.isExpired) {
        debugPrint('Refreshing Supabase session in background...');
        await _client.auth.refreshSession();
        sessionExpiredNotifier.value = false;
        debugPrint('Session refreshed successfully.');
      } else {
        sessionExpiredNotifier.value = false;
      }
      return true;
    } on AuthException catch (e) {
      debugPrint('Session refresh AuthException: ${e.message}');
      final msg = e.message.toLowerCase();
      if (msg.contains('invalid_grant') ||
          msg.contains('refresh_token_not_found') ||
          msg.contains('invalid refresh token') ||
          msg.contains('session_not_found')) {
        sessionExpiredNotifier.value = true;
      }
      // Keep local offline access intact; do not clear cached data on refresh errors
      return false;
    } catch (e) {
      debugPrint('Background session refresh notice: $e');
      // NEVER log out or set isPersistentLoggedIn = false on network failure!
      return false;
    }
  }

  /// Currently logged in Supabase user
  static User? get currentUser {
    try {
      return _client.auth.currentUser;
    } catch (_) {
      return null;
    }
  }

  /// Current session
  static Session? get currentSession {
    try {
      return _client.auth.currentSession;
    } catch (_) {
      return null;
    }
  }

  /// Auth state changes stream (login, logout, token refresh)
  static Stream<AuthState> get onAuthStateChange {
    try {
      return _client.auth.onAuthStateChange;
    } catch (_) {
      return const Stream.empty();
    }
  }

  /// Whether user is authenticated
  static bool get isAuthenticated => currentUser != null || isPersistentLoggedIn;

  /// Unique Supabase User UUID
  static String? get currentUserId => currentUser?.id ?? cachedUserId;

  /// User display name
  static String get displayName {
    final user = currentUser;
    if (user != null) {
      final meta = user.userMetadata ?? {};
      return meta['full_name'] ?? meta['name'] ?? user.email?.split('@').first ?? 'User';
    }
    return cachedDisplayName ?? 'User';
  }

  /// User email
  static String get email => currentUser?.email ?? cachedUserEmail ?? '';

  /// Primary administrator email
  static const String primaryAdminEmail = 'mohdsalman4151@gmail.com';

  /// Whether current logged-in user possesses administrator privileges
  static bool get isAdmin => email.trim().toLowerCase() == primaryAdminEmail;

  /// User avatar image URL
  static String? get avatarUrl {
    final meta = currentUser?.userMetadata ?? {};
    return meta['avatar_url'] ?? meta['picture'] ?? cachedAvatarUrl;
  }

  static bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.macOS);

  static Future<String> _getRedirectUrl() async {
    if (kIsWeb) {
      return Uri.base.origin;
    }
    if (_isDesktop) {
      try {
        final port = await DesktopLoopbackAuth.start();
        return 'http://localhost:$port';
      } catch (e) {
        debugPrint('Loopback start notice: $e');
      }
    }
    return 'io.supabase.msmkhata://login-callback/';
  }

  static const String _kGoogleDriveEmailKey = 'google_drive_connected_email';
  static const String _kGoogleDriveNameKey = 'google_drive_connected_name';
  static const String _kGoogleDriveAvatarKey = 'google_drive_connected_avatar';

  /// Save Google access token and account metadata for Drive backup
  static Future<void> saveGoogleAccessToken(
    String token, {
    String? email,
    String? name,
    String? avatar,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('google_drive_access_token', token);
    if (email != null && email.isNotEmpty) {
      await prefs.setString(_kGoogleDriveEmailKey, email);
    }
    if (name != null && name.isNotEmpty) {
      await prefs.setString(_kGoogleDriveNameKey, name);
    }
    if (avatar != null && avatar.isNotEmpty) {
      await prefs.setString(_kGoogleDriveAvatarKey, avatar);
    }
  }

  /// Get connected Google Drive email
  static Future<String?> getGoogleDriveEmail() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kGoogleDriveEmailKey);
  }

  /// Get connected Google Drive name
  static Future<String?> getGoogleDriveName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kGoogleDriveNameKey);
  }

  /// Get connected Google Drive avatar URL
  static Future<String?> getGoogleDriveAvatar() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_kGoogleDriveAvatarKey);
  }

  /// Clear stored Google Drive credentials
  static Future<void> clearGoogleAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('google_drive_access_token');
    await prefs.remove(_kGoogleDriveEmailKey);
    await prefs.remove(_kGoogleDriveNameKey);
    await prefs.remove(_kGoogleDriveAvatarKey);
  }

  /// Disconnect Google Drive account completely
  static Future<void> disconnectGoogleDrive() async {
    await clearGoogleAccessToken();
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final googleSignIn = GoogleSignIn(
          clientId: ApiConfig.googleAndroidClientId,
          serverClientId: ApiConfig.googleWebClientId,
        );
        await googleSignIn.signOut();
      } catch (_) {}
    }
  }

  /// Retrieve Google access token
  static Future<String?> getGoogleAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    final savedToken = prefs.getString('google_drive_access_token');
    if (savedToken != null && savedToken.isNotEmpty) {
      if (savedToken.startsWith('eyJ')) {
        await prefs.remove('google_drive_access_token');
      } else {
        return savedToken;
      }
    }
    final token = currentSession?.providerToken;
    if (token != null && token.isNotEmpty && !token.startsWith('eyJ')) {
      return token;
    }
    return null;
  }

  /// Sign in with Google (Uses 100% native Google Play Services bottom-sheet on Android; loopback auto-close on Desktop; Web OAuth)
  static Future<void> signInWithGoogle() async {
    SecurityService.isExternalAuthInProgress = true;
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        try {
          final googleSignIn = GoogleSignIn(
            clientId: ApiConfig.googleAndroidClientId,
            serverClientId: ApiConfig.googleWebClientId,
            scopes: [
              'email',
              'profile',
              'https://www.googleapis.com/auth/drive.file',
            ],
          );
          final googleUser = await googleSignIn.signIn();
          if (googleUser != null) {
            final googleAuth = await googleUser.authentication;
            final idToken = googleAuth.idToken;
            if (idToken != null && idToken.isNotEmpty) {
              if (googleAuth.accessToken != null && googleAuth.accessToken!.isNotEmpty) {
                await saveGoogleAccessToken(googleAuth.accessToken!);
              }
              await _client.auth.signInWithIdToken(
                provider: OAuthProvider.google,
                idToken: idToken,
                accessToken: googleAuth.accessToken,
              );
              return;
            } else {
              throw Exception('Google Play Services returned null ID token. Ensure Android Client ID is registered in Google Cloud Console.');
            }
          } else {
            // User cancelled or tapped outside the native account picker bottom sheet
            debugPrint('User cancelled native Google Sign-In bottom sheet.');
            return;
          }
        } catch (nativeErr) {
          debugPrint('Native Google Sign-In error: $nativeErr');
          rethrow;
        }
      }

      final redirect = await _getRedirectUrl();
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirect,
        scopes: 'https://www.googleapis.com/auth/drive.file',
        queryParams: {'access_type': 'offline', 'prompt': 'consent'},
      );
    } catch (e) {
      debugPrint('Google Sign-In Error: $e');
      rethrow;
    } finally {
      Future.delayed(const Duration(milliseconds: 1500), () {
        SecurityService.isExternalAuthInProgress = false;
      });
    }
  }

  /// Explicitly authorize Google Drive scope for cloud backup with account selection
  static Future<String?> authorizeGoogleDrive({bool forceAccountPicker = true}) async {
    SecurityService.isExternalAuthInProgress = true;
    try {
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
        final googleSignIn = GoogleSignIn(
          clientId: ApiConfig.googleAndroidClientId,
          serverClientId: ApiConfig.googleWebClientId,
          scopes: [
            'email',
            'profile',
            'https://www.googleapis.com/auth/drive.file',
          ],
        );

        // Sign out first so the Google Account Chooser is ALWAYS presented,
        // allowing the user to select ANY Google email on their phone or add a new one.
        if (forceAccountPicker) {
          try {
            await googleSignIn.signOut();
          } catch (_) {}
        }

        final googleUser = await googleSignIn.signIn();
        if (googleUser != null) {
          final googleAuth = await googleUser.authentication;
          final token = googleAuth.accessToken;
          if (token != null && token.isNotEmpty) {
            await saveGoogleAccessToken(
              token,
              email: googleUser.email,
              name: googleUser.displayName,
              avatar: googleUser.photoUrl,
            );
            return token;
          }
        }
        return null;
      }

      if (_isDesktop) {
        final port = await DesktopLoopbackAuth.start();
        final redirect = 'http://localhost:$port';

        await _client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: redirect,
          scopes: 'https://www.googleapis.com/auth/drive.file',
          queryParams: {
            'access_type': 'offline',
            'prompt': 'select_account consent',
          },
        );

        // Await loopback server to capture authorization credentials from the browser
        final token = await DesktopLoopbackAuth.waitForAuth(timeout: const Duration(minutes: 3));
        if (token != null && token.isNotEmpty) {
          final profile = await GoogleDriveDirectService.getConnectedAccountProfile(token);
          await saveGoogleAccessToken(
            token,
            email: profile?['email'],
            name: profile?['name'],
            avatar: profile?['picture'],
          );
          return token;
        }

        final saved = await getGoogleAccessToken();
        if (saved != null && saved.isNotEmpty) return saved;
        return null;
      }

      final redirect = await _getRedirectUrl();
      await _client.auth.signInWithOAuth(
        OAuthProvider.google,
        redirectTo: redirect,
        scopes: 'https://www.googleapis.com/auth/drive.file',
        queryParams: {
          'access_type': 'offline',
          'prompt': 'select_account consent',
        },
      );
      final token = await getGoogleAccessToken();
      if (token != null && token.isNotEmpty) {
        final profile = await GoogleDriveDirectService.getConnectedAccountProfile(token);
        await saveGoogleAccessToken(
          token,
          email: profile?['email'],
          name: profile?['name'],
          avatar: profile?['picture'],
        );
      }
      return token;
    } catch (e) {
      debugPrint('Google Drive Authorization Error: $e');
      rethrow;
    } finally {
      Future.delayed(const Duration(milliseconds: 1500), () {
        SecurityService.isExternalAuthInProgress = false;
      });
    }
  }

  /// Sign in with GitHub OAuth
  static Future<void> signInWithGitHub() async {
    SecurityService.isExternalAuthInProgress = true;
    try {
      final redirect = await _getRedirectUrl();
      await _client.auth.signInWithOAuth(
        OAuthProvider.github,
        redirectTo: redirect,
      );
    } catch (e) {
      debugPrint('GitHub Sign-In Error: $e');
      rethrow;
    } finally {
      Future.delayed(const Duration(milliseconds: 1500), () {
        SecurityService.isExternalAuthInProgress = false;
      });
    }
  }

  /// Sign in with Email and Password (100% In-App, Zero Browser, Zero xdg-open)
  static Future<AuthResponse> signInWithEmailPassword({
    required String email,
    required String password,
  }) async {
    try {
      return await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
    } catch (e) {
      debugPrint('Email Sign-In Error: $e');
      rethrow;
    }
  }

  /// Create Account with Email and Password (100% In-App)
  static Future<AuthResponse> signUpWithEmailPassword({
    required String email,
    required String password,
    String? fullName,
  }) async {
    try {
      final redirect = await _getRedirectUrl();
      return await _client.auth.signUp(
        email: email.trim(),
        password: password,
        emailRedirectTo: redirect,
        data: fullName != null && fullName.trim().isNotEmpty
            ? {'full_name': fullName.trim()}
            : null,
      );
    } catch (e) {
      debugPrint('Email Sign-Up Error: $e');
      rethrow;
    }
  }

  /// Handle callback URL manually (Useful on Linux/Windows Desktop when xdg-open prompt is cancelled or unhandled)
  static Future<void> handleManualCallbackUrl(String url) async {
    try {
      final cleanUrl = url.trim();
      final uri = Uri.parse(cleanUrl);
      await _client.auth.getSessionFromUrl(uri);
    } catch (e) {
      debugPrint('Manual URL login error: $e');
      rethrow;
    }
  }

  /// Verifies real connectivity, refreshes session, flushes all offline queues,
  /// and fetches fresh data across Ledger, Accounts, Grocery, and Daily Routine.
  static Future<bool> syncAllModulesNow() async {
    final online = await ConnectivityService.checkNow();
    if (!online) return false;

    await ensureSessionRefreshed();
    await Future.wait([
      SyncService.syncPending(),
      AccountService.syncAccounts(),
      GroceryService.syncPending(),
      RoutineService.syncPending(),
    ]);
    await Future.wait([
      SyncService.syncAll(),
      GroceryService.fetchStores(),
      RoutineService.fetchCategories(),
      RoutineService.fetchEntries(),
    ]);
    return true;
  }

  /// Human-readable notice shown in Sign Out confirmation dialogs based on pending offline state.
  static String getSignOutSummaryText() {
    final pending = SyncService.pendingCountNotifier.value;
    if (pending > 0 && !ConnectivityService().isOnline.value) {
      return 'Warning: You have $pending unsynced offline entry(s) stored on this device. Connect to the internet before signing out so they upload to Supabase first, otherwise unsynced offline entries on this device will be lost.';
    }
    if (pending > 0) {
      return 'You have $pending pending offline entry(s). They will be synchronised to your cloud database automatically before signing out.';
    }
    return 'Your ledger entries, contacts, and balances will remain safe and synchronised in your isolated cloud database.';
  }

  /// Sign out & Master Data Purge (Guarantee 100% clean multi-user isolation)
  static Future<void> signOut() async {
    // 0. If currently online, attempt a quick pending queue flush BEFORE wiping local device cache
    // so offline changes are preserved in Supabase cloud.
    if (ConnectivityService().isOnline.value) {
      try {
        await ensureSessionRefreshed().timeout(const Duration(seconds: 3));
        await Future.wait([
          SyncService.syncPending(),
          GroceryService.syncPending(),
          RoutineService.syncPending(),
          AccountService.syncAccounts(),
        ]).timeout(const Duration(seconds: 5));
      } catch (e) {
        debugPrint('Pre-signout pending flush notice: $e');
      }
    }

    isPersistentLoggedIn = false;
    sessionExpiredNotifier.value = false;
    cachedUserId = null;
    cachedUserEmail = null;
    cachedDisplayName = null;
    cachedAvatarUrl = null;

    // 1. Clear SharedPreferences Auth keys & cached tokens
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kIsLoggedInKey);
      await prefs.remove(_kCachedUserIdKey);
      await prefs.remove(_kCachedUserEmailKey);
      await prefs.remove(_kCachedUserNameKey);
      await prefs.remove(_kCachedAvatarUrlKey);
      await clearGoogleAccessToken();
    } catch (_) {}

    // 2. Wipe Main Ledger Transactions, Stats, Persons & Pending Queues
    try {
      await SyncService.clearCache();
    } catch (e) {
      debugPrint('SyncService wipe error: $e');
    }

    // 3. Wipe Grocery Dukaan Khata Memory & Disk State
    try {
      await GroceryService.clearAllData();
    } catch (e) {
      debugPrint('GroceryService wipe error: $e');
    }

    // 4. Wipe Daily Routine Work Diary Memory & Disk State
    try {
      await RoutineService.clearAllData();
    } catch (e) {
      debugPrint('RoutineService wipe error: $e');
    }

    // 5. Reset Custom Account Books to Default Primary Book
    try {
      await AccountService.resetToDefault();
    } catch (e) {
      debugPrint('AccountService reset error: $e');
    }

    // 6. Supabase Session Termination
    try {
      await _client.auth.signOut();
    } catch (e) {
      debugPrint('Sign-Out Error: $e');
    }
  }

  /// Completely wipe local Supabase session, shared preferences, and cached tokens
  static Future<void> clearAllLocalDataAndSession() async {
    try {
      await _client.auth.signOut();
    } catch (e) {
      debugPrint('Sign out notice during clean purge: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      await SyncService.clearCache();
      debugPrint('Cleaned all local shared preferences and sync cache successfully.');
    } catch (e) {
      debugPrint('Error clearing local shared preferences: $e');
    }
  }
}
