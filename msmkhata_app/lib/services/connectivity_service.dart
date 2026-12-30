import 'dart:async';
import 'dart:io' show Socket;
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';

class ConnectivityService {
  static final ConnectivityService _instance = ConnectivityService._internal();
  factory ConnectivityService() => _instance;
  ConnectivityService._internal();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;

  /// ValueNotifier indicating whether the device has active internet (defaults to false for offline accuracy)
  final ValueNotifier<bool> isOnline = ValueNotifier<bool>(false);

  /// ValueNotifier indicating whether a connectivity check is currently in progress
  final ValueNotifier<bool> isChecking = ValueNotifier<bool>(false);

  /// Callback when status changes (e.g. for showing snackbars)
  Function(bool isConnected)? onStatusChanged;

  /// Optional override used exclusively by automated tests to stub network probes.
  @visibleForTesting
  Future<bool> Function()? probeOverride;

  bool _initialized = false;
  bool _fastInitCompleted = false;
  Future<bool>? _inFlightCheck;

  /// Fast initial verification on cold startup (<10ms if adapter is off; <=750ms worst-case probe)
  Future<bool> initializeFast() async {
    _fastInitCompleted = true;
    try {
      final results = await _connectivity.checkConnectivity();
      if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
        isOnline.value = false;
        return false;
      }
      return await checkActualInternet(timeout: const Duration(milliseconds: 650));
    } catch (_) {
      isOnline.value = false;
      return false;
    }
  }

  /// Static helper to trigger an immediate connectivity check (adapter + real internet probe)
  static Future<bool> checkNow() => _instance.checkConnectivity();

  void initialize({Function(bool isConnected)? onStatusChanged}) {
    this.onStatusChanged = onStatusChanged;
    if (_initialized) return;
    _initialized = true;

    // 1. Listen to OS-level connectivity events (Triggers immediately when WiFi/Data is turned off or on)
    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      _evaluateConnectivity(results);
    });

    // 2. If fast startup probe wasn't run yet (or timed out while adapter was up), verify cleanly in background
    if (!_fastInitCompleted) {
      checkConnectivity();
    } else if (!isOnline.value) {
      // Non-blocking longer follow-up only when adapter might be slow 2G/3G on launch
      _connectivity.checkConnectivity().then((results) {
        if (results.isNotEmpty && !results.every((r) => r == ConnectivityResult.none)) {
          checkActualInternet(timeout: const Duration(milliseconds: 1400));
        }
      }).catchError((_) {});
    }
  }

  Future<void> _evaluateConnectivity(List<ConnectivityResult> results) async {
    // If OS reports completely disconnected, update immediately in 0ms!
    if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
      _updateStatus(false);
      return;
    }

    // OS reports connected to a network adapter -> verify real internet access via TCP/HTTP
    await checkActualInternet();
  }

  Future<bool> _probeAnyTcpHost(List<String> hosts, int port, Duration timeout) {
    final completer = Completer<bool>();
    int remaining = hosts.length;
    if (remaining == 0) return Future.value(false);

    for (final host in hosts) {
      if (host.isEmpty) {
        remaining--;
        if (remaining == 0 && !completer.isCompleted) completer.complete(false);
        continue;
      }
      Socket.connect(host, port, timeout: timeout).then((socket) {
        socket.destroy();
        if (!completer.isCompleted) completer.complete(true);
      }).catchError((_) {
        remaining--;
        if (remaining == 0 && !completer.isCompleted) completer.complete(false);
      });
    }

    return completer.future.timeout(
      timeout + const Duration(milliseconds: 100),
      onTimeout: () => false,
    );
  }

  /// Probes real two-way internet connectivity (concurrency-safe, zero Render hits).
  Future<bool> checkActualInternet({Duration timeout = const Duration(milliseconds: 1200)}) {
    if (_inFlightCheck != null) return _inFlightCheck!;
    _inFlightCheck = _performCheckActualInternet(timeout: timeout).whenComplete(() {
      _inFlightCheck = null;
    });
    return _inFlightCheck!;
  }

  Future<bool> _performCheckActualInternet({required Duration timeout}) async {
    isChecking.value = true;
    bool connected = false;

    try {
      if (probeOverride != null) {
        connected = await probeOverride!();
      } else {
        // Short-circuit if OS adapters are all disabled
        try {
          final results = await _connectivity.checkConnectivity();
          if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
            isChecking.value = false;
            _updateStatus(false);
            return false;
          }
        } catch (_) {}

        if (!kIsWeb) {
          // Real TCP handshake probe to Cloudflare (1.1.1.1:443) & Supabase host (:443).
          // Unlike InternetAddress.lookup('1.1.1.1'), Socket.connect requires real internet packets.
          final supabaseHost = Uri.tryParse(ApiConfig.supabaseUrl)?.host ?? '';
          connected = await _probeAnyTcpHost(
            ['1.1.1.1', if (supabaseHost.isNotEmpty) supabaseHost],
            443,
            timeout,
          );
        } else {
          // Web platform: Fast HTTP HEAD to Supabase auth health endpoint
          final res = await http
              .head(Uri.parse('${ApiConfig.supabaseUrl}/auth/v1/health'))
              .timeout(timeout);
          connected = res.statusCode >= 200 && res.statusCode < 500;
        }
      }
    } catch (_) {
      connected = false;
    }

    isChecking.value = false;
    _updateStatus(connected);
    return connected;
  }

  Future<bool> checkConnectivity() async {
    try {
      if (probeOverride != null) {
        return await checkActualInternet();
      }
      final results = await _connectivity.checkConnectivity();
      if (results.isEmpty || results.every((r) => r == ConnectivityResult.none)) {
        _updateStatus(false);
        return false;
      }
      return await checkActualInternet();
    } catch (e) {
      debugPrint('Connectivity check error: $e');
      return isOnline.value;
    }
  }

  void _updateStatus(bool connected) {
    if (isOnline.value != connected) {
      isOnline.value = connected;
      if (onStatusChanged != null) {
        onStatusChanged!(connected);
      }
    }
  }

  void dispose() {
    _subscription?.cancel();
    _subscription = null;
    _initialized = false;
    _fastInitCompleted = false;
  }
}
