import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/connectivity_service.dart';
import '../services/sync_service.dart';

class OfflineNoticeBar extends StatelessWidget {
  const OfflineNoticeBar({super.key});

  @override
  Widget build(BuildContext context) {
    final connectivity = ConnectivityService();

    return ValueListenableBuilder<bool>(
      valueListenable: connectivity.isOnline,
      builder: (context, isOnline, _) {
        if (isOnline) {
          return ValueListenableBuilder<bool>(
            valueListenable: AuthService.sessionExpiredNotifier,
            builder: (context, sessionExpired, _) {
              if (!sessionExpired) return const SizedBox.shrink();
              return const Material(
                color: Color(0xFFD97706),
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    child: Row(
                      children: [
                        Icon(Icons.lock_clock_rounded, color: Colors.white, size: 18),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Cloud session expired. Please sign out and sign in again from Profile to sync pending changes.',
                            style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        }

        return ValueListenableBuilder<int>(
          valueListenable: SyncService.pendingCountNotifier,
          builder: (context, pendingCount, _) {
            return Material(
              color: Colors.transparent,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Color(0xFFDC2626), Color(0xFFB91C1C), Color(0xFF991B1B)],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x66DC2626),
                      blurRadius: 10,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(7),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.wifi_off_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              pendingCount > 0
                                  ? '⚠️ Offline Mode ($pendingCount Pending Entries)'
                                  : '⚠️ Internet Connection Lost',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              pendingCount > 0
                                  ? '$pendingCount entries saved locally. They will automatically synchronise when reconnected.'
                                  : 'Please check your internet connection to keep your cloud ledger synchronised.',
                              style: const TextStyle(
                                color: Color(0xFFFEE2E2),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      ValueListenableBuilder<bool>(
                        valueListenable: connectivity.isChecking,
                        builder: (context, isChecking, _) {
                          return TextButton.icon(
                            style: TextButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF991B1B),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: isChecking
                                ? null
                                : () async {
                                    final isNowOnline = await connectivity.checkActualInternet();
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          behavior: SnackBarBehavior.floating,
                                          duration: const Duration(seconds: 3),
                                          backgroundColor: isNowOnline
                                              ? const Color(0xFF10B981)
                                              : const Color(0xFFEF4444),
                                          content: Row(
                                            children: [
                                              Icon(
                                                isNowOnline
                                                    ? Icons.wifi_rounded
                                                    : Icons.wifi_off_rounded,
                                                color: Colors.white,
                                                size: 18,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  isNowOnline
                                                      ? 'Internet reconnected. MsmKhata is online.'
                                                      : 'Still offline. Please check your Wi-Fi or mobile data.',
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                    fontSize: 12.5,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      );
                                    }
                                  },
                            icon: isChecking
                                ? const SizedBox(
                                    width: 12,
                                    height: 12,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Color(0xFF991B1B),
                                    ),
                                  )
                                : const Icon(Icons.refresh_rounded, size: 14),
                            label: Text(
                              isChecking ? 'Checking...' : 'Retry',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}
