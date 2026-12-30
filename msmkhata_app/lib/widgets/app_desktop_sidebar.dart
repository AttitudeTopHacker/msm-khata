import 'package:flutter/material.dart';
import '../models/account.dart';
import '../screens/auth_screen.dart';
import '../screens/daily_routine_screen.dart';
import '../screens/grocery_dashboard_screen.dart';
import '../screens/admin_panel_screen.dart';
import '../services/account_service.dart';
import '../services/auth_service.dart';
import '../services/connectivity_service.dart';
import '../services/security_service.dart';
import '../services/theme_service.dart';
import 'account_switcher_modal.dart';
import 'app_side_drawer.dart';
import 'export_backup_modal.dart';
import 'msm_shimmer_text.dart';
import 'theme_studio_modal.dart';

/// Ultra-Modern Persistent Desktop Sidebar for MsmKhata.
///
/// Features:
/// 1. Designed specifically for Desktop (Linux, Windows, macOS, Wide Screens).
/// 2. Permanent docking on the left: eliminates intrusive mobile slide drawers and screen-dimming overlays.
/// 3. Collapsible / Expandable: Toggle between full 250px rich sidebar and sleek 68px icon-rail with smooth animation.
/// 4. 1-Click Fast Navigation to Grocery Khata, Routine Diary, Books, Theme Studio, MPIN, and Statement Backups.
class AppDesktopSidebar extends StatelessWidget {
  final bool isCollapsed;
  final VoidCallback onToggleCollapse;
  final VoidCallback? onRefresh;

  const AppDesktopSidebar({
    super.key,
    required this.isCollapsed,
    required this.onToggleCollapse,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AppAccentTheme>(
      valueListenable: ThemeService.accentNotifier,
      builder: (context, accent, _) {
        final double width = isCollapsed ? 68.0 : 252.0;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOutCubic,
          width: width,
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A).withValues(alpha: 0.96),
            borderRadius: const BorderRadius.horizontal(right: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.35),
                blurRadius: 18,
                offset: const Offset(4, 0),
              ),
              BoxShadow(
                color: accent.glow.withValues(alpha: 0.08),
                blurRadius: 30,
                spreadRadius: 2,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: const BorderRadius.horizontal(right: Radius.circular(28)),
            child: CustomPaint(
              foregroundPainter: _SidebarRightBorderPainter(
                color: accent.light.withValues(alpha: 0.35),
                strokeWidth: 1.5,
                radius: 28.0,
              ),
              child: SafeArea(
                top: false,
                bottom: false,
                child: Column(
              children: [
                // 1. Sidebar Header (Brand / Book / Collapse Button)
                _buildSidebarHeader(context, accent),

                const Divider(color: Color(0xFF1E293B), height: 1, thickness: 1),

                // 2. Navigation Items List
                Expanded(
                  child: ListView(
                    physics: const BouncingScrollPhysics(),
                    padding: EdgeInsets.symmetric(
                      horizontal: isCollapsed ? 8 : 12,
                      vertical: 10,
                    ),
                    children: [
                      if (!isCollapsed)
                        _buildSectionLabel('BUSINESS & STORES', accent),

                      _buildSidebarItem(
                        context: context,
                        accent: accent,
                        icon: Icons.local_grocery_store_rounded,
                        iconColor: const Color(0xFF10B981),
                        title: 'Grocery Ledger',
                        subtitle: 'Store Credit & Payments',
                        tooltip: 'Grocery & Store Ledger',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const GroceryDashboardScreen()),
                          );
                        },
                      ),

                      _buildSidebarItem(
                        context: context,
                        accent: accent,
                        icon: Icons.event_note_rounded,
                        iconColor: const Color(0xFF38BDF8),
                        title: 'Work Diary',
                        subtitle: 'Daily Routine & Expenses',
                        tooltip: 'Daily Routine & Work Diary',
                        badge: 'NEW',
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const DailyRoutineScreen()),
                          );
                        },
                      ),

                      _buildSidebarItem(
                        context: context,
                        accent: accent,
                        icon: Icons.auto_stories_rounded,
                        iconColor: accent.light,
                        title: 'Switch Books',
                        subtitle: 'Personal & Business books',
                        tooltip: 'Multi-Account Books',
                        onTap: () {
                          AccountSwitcherModal.show(context, onAccountChanged: onRefresh);
                        },
                      ),

                      const SizedBox(height: 10),
                      if (!isCollapsed)
                        _buildSectionLabel('APPEARANCE & SECURITY', accent),

                      _buildSidebarItem(
                        context: context,
                        accent: accent,
                        icon: Icons.palette_rounded,
                        iconColor: accent.light,
                        title: 'Theme & Colors',
                        subtitle: accent.name,
                        tooltip: 'Theme & Accent Studio',
                        onTap: () {
                          ThemeStudioModal.show(context);
                        },
                      ),

                      _buildHideBalanceTile(accent),

                      _buildSidebarItem(
                        context: context,
                        accent: accent,
                        icon: Icons.pin_rounded,
                        iconColor: const Color(0xFF818CF8),
                        title: 'App MPIN Lock',
                        subtitle: SecurityService.hasPin ? 'PIN is active' : 'Set 4-digit PIN',
                        tooltip: 'Security & MPIN Lock',
                        onTap: () {
                          AppSideDrawer.showPinSetupDialog(context, accent);
                        },
                      ),

                      _buildAutoLockTimerTile(context, accent),

                      const SizedBox(height: 10),
                      if (!isCollapsed)
                        _buildSectionLabel('STATEMENTS & SYNC', accent),

                      _buildSidebarItem(
                        context: context,
                        accent: accent,
                        icon: Icons.picture_as_pdf_rounded,
                        iconColor: const Color(0xFFEF4444),
                        title: 'Export PDF',
                        subtitle: 'Print & share statement',
                        tooltip: 'Export Statement PDF',
                        badge: 'PDF',
                        onTap: () {
                          final nav = Navigator.of(context, rootNavigator: true);
                          AppSideDrawer.showAccountStatementPicker(
                            context: nav.context,
                            navigator: nav,
                            accent: accent,
                          );
                        },
                      ),

                      _buildSidebarItem(
                        context: context,
                        accent: accent,
                        icon: Icons.cloud_sync_rounded,
                        iconColor: const Color(0xFF38BDF8),
                        title: 'Google Drive',
                        subtitle: 'Auto cloud statement backup',
                        tooltip: 'Google Drive Cloud Backup',
                        onTap: () {
                          ExportBackupModal.show(context);
                        },
                      ),

                      _buildSidebarItem(
                        context: context,
                        accent: accent,
                        icon: Icons.sync_rounded,
                        iconColor: const Color(0xFF10B981),
                        title: 'Cloud Resync',
                        subtitle: 'Sync with Supabase',
                        tooltip: 'Sync Ledger Now',
                        onTap: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          messenger.showSnackBar(
                            const SnackBar(
                              content: Text('Checking connection & syncing with Supabase...'),
                              backgroundColor: Color(0xFF4F46E5),
                              behavior: SnackBarBehavior.floating,
                              duration: Duration(seconds: 2),
                            ),
                          );
                          final synced = await AuthService.syncAllModulesNow();
                          if (onRefresh != null) onRefresh!();
                          messenger.removeCurrentSnackBar();
                          messenger.showSnackBar(
                            SnackBar(
                              content: Text(
                                synced
                                    ? 'All ledgers synchronised with Supabase Cloud.'
                                    : 'Device is offline. Entries remain saved locally and will sync automatically.',
                              ),
                              backgroundColor:
                                  synced ? const Color(0xFF10B981) : const Color(0xFFF59E0B),
                              behavior: SnackBarBehavior.floating,
                              duration: const Duration(seconds: 3),
                            ),
                          );
                        },
                      ),

                      if (AuthService.isAdmin) ...[
                        const SizedBox(height: 10),
                        if (!isCollapsed)
                          _buildSectionLabel('ADMIN', accent),
                        _buildSidebarItem(
                          context: context,
                          accent: accent,
                          icon: Icons.admin_panel_settings_rounded,
                          iconColor: const Color(0xFFF59E0B),
                          title: 'Admin Panel',
                          subtitle: 'Super Admin Console',
                          tooltip: 'Super Admin Panel',
                          badge: 'ADMIN',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),

                // 3. Sidebar Footer (Profile / Collapse Toggle / Logout)
                const Divider(color: Color(0xFF1E293B), height: 1, thickness: 1),
                _buildSidebarFooter(context, accent),
              ],
            ),
          ),
        ),
      ),
    );
    },
  );
  }

  /// Top Sidebar Brand & Book Header
  Widget _buildSidebarHeader(BuildContext context, AppAccentTheme accent) {
    if (isCollapsed) {
      return Container(
        height: 64,
        alignment: Alignment.center,
        child: Tooltip(
          message: 'Expand Sidebar',
          child: InkWell(
            onTap: onToggleCollapse,
            borderRadius: BorderRadius.circular(10),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent.light.withValues(alpha: 0.4), width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color: accent.glow.withValues(alpha: 0.25),
                    blurRadius: 8,
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(9),
                child: Image.asset(
                  'assets/icon.png',
                  width: 36,
                  height: 36,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(color: accent.light.withValues(alpha: 0.5), width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: accent.glow.withValues(alpha: 0.25),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.asset(
                        'assets/icon.png',
                        width: 32,
                        height: 32,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'MsmKhata',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                      ),
                      MsmShimmerText(
                        text: 'ORG : msm.movin',
                        style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
              Tooltip(
                message: 'Collapse Sidebar',
                child: IconButton(
                  icon: const Icon(Icons.keyboard_double_arrow_left_rounded, color: Color(0xFF94A3B8), size: 20),
                  onPressed: onToggleCollapse,
                  splashRadius: 18,
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          // Active Book Pill
          ValueListenableBuilder<AccountBook>(
            valueListenable: AccountService.activeAccountNotifier,
            builder: (context, activeAccount, _) {
              return InkWell(
                onTap: () {
                  AccountSwitcherModal.show(context, onAccountChanged: onRefresh);
                },
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B).withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: accent.light.withValues(alpha: 0.3), width: 1),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.menu_book_rounded, color: accent.light, size: 14),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          activeAccount.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const Icon(Icons.unfold_more_rounded, color: Color(0xFF94A3B8), size: 14),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  /// Section Label (Uppercase Micro Heading)
  Widget _buildSectionLabel(String label, AppAccentTheme accent) {
    return Padding(
      padding: const EdgeInsets.only(left: 6, top: 8, bottom: 4),
      child: Text(
        label,
        style: TextStyle(
          color: accent.light.withValues(alpha: 0.85),
          fontSize: 9,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.1,
        ),
      ),
    );
  }

  /// Standard Desktop Sidebar Item (Adapts between Expanded & Collapsed)
  Widget _buildSidebarItem({
    required BuildContext context,
    required AppAccentTheme accent,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required String tooltip,
    required VoidCallback onTap,
    String? badge,
  }) {
    if (isCollapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Tooltip(
          message: tooltip,
          waitDuration: const Duration(milliseconds: 300),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(12),
              hoverColor: accent.primary.withValues(alpha: 0.15),
              child: Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  color: const Color(0xFF1E293B).withValues(alpha: 0.5),
                  border: Border.all(color: const Color(0xFF334155), width: 0.8),
                ),
                child: Center(
                  child: Icon(icon, color: iconColor, size: 20),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        hoverColor: accent.primary.withValues(alpha: 0.12),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 2.5),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: iconColor.withValues(alpha: 0.3), width: 1),
                ),
                child: Icon(icon, color: iconColor, size: 17),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (badge != null) ...[
                          const SizedBox(width: 5),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(color: const Color(0xFFF59E0B), width: 0.6),
                            ),
                            child: Text(
                              badge,
                              style: const TextStyle(
                                color: Color(0xFFFBBF24),
                                fontSize: 7.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 10,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Hide Balance Switch Tile
  Widget _buildHideBalanceTile(AppAccentTheme accent) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeService.hideBalanceNotifier,
      builder: (context, hideBalance, _) {
        if (isCollapsed) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Tooltip(
              message: hideBalance ? 'Show Balance Numbers' : 'Hide Balance Numbers',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () => ThemeService.toggleHideBalance(!hideBalance),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: hideBalance
                          ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                          : const Color(0xFF1E293B).withValues(alpha: 0.5),
                      border: Border.all(
                        color: hideBalance ? const Color(0xFFF59E0B) : const Color(0xFF334155),
                        width: 0.8,
                      ),
                    ),
                    child: Center(
                      child: Icon(
                        hideBalance ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                        color: hideBalance ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8),
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 2.5),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: const Color(0xFF1E293B).withValues(alpha: 0.4),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: (hideBalance ? const Color(0xFFF59E0B) : const Color(0xFF64748B)).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  hideBalance ? Icons.visibility_off_rounded : Icons.visibility_rounded,
                  color: hideBalance ? const Color(0xFFF59E0B) : const Color(0xFF94A3B8),
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Hide Balances', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                    Text(hideBalance ? 'Active (Hidden)' : 'Public mode', style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 9.5)),
                  ],
                ),
              ),
              Transform.scale(
                scale: 0.75,
                child: Switch(
                  value: hideBalance,
                  activeColor: accent.light,
                  onChanged: (val) => ThemeService.toggleHideBalance(val),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Auto-Lock Timer Dropdown Tile for Desktop
  Widget _buildAutoLockTimerTile(BuildContext context, AppAccentTheme accent) {
    return ValueListenableBuilder<int>(
      valueListenable: SecurityService.autoLockTimeoutNotifier,
      builder: (ctx, timeout, _) {
        String timeoutLabel(int t) {
          switch (t) {
            case 0:
              return 'Immediately';
            case 30:
              return 'After 30s';
            case 60:
              return 'After 1 min';
            case 120:
              return 'After 2 min';
            case 300:
              return 'After 5 min';
            default:
              return 'After ${t}s';
          }
        }

        if (isCollapsed) {
          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Tooltip(
              message: 'Auto-Lock: ${timeoutLabel(timeout)}',
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: () {
                    final RenderBox box = ctx.findRenderObject() as RenderBox;
                    final Offset offset = box.localToGlobal(Offset.zero);
                    showMenu<int>(
                      context: ctx,
                      position: RelativeRect.fromLTRB(
                        offset.dx + 52,
                        offset.dy,
                        offset.dx + 220,
                        offset.dy + 220,
                      ),
                      color: const Color(0xFF1E293B),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: const BorderSide(color: Color(0xFF334155), width: 1),
                      ),
                      items: const [
                        PopupMenuItem(value: 60, child: Text('After 1 min (Default)', style: TextStyle(color: Colors.white, fontSize: 12))),
                        PopupMenuItem(value: 120, child: Text('After 2 min', style: TextStyle(color: Colors.white, fontSize: 12))),
                        PopupMenuItem(value: 300, child: Text('After 5 min', style: TextStyle(color: Colors.white, fontSize: 12))),
                        PopupMenuItem(value: 30, child: Text('After 30s', style: TextStyle(color: Colors.white, fontSize: 12))),
                        PopupMenuItem(value: 0, child: Text('Immediately', style: TextStyle(color: Colors.white, fontSize: 12))),
                      ],
                    ).then((val) {
                      if (val != null) SecurityService.setAutoLockTimeout(val);
                    });
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                      border: Border.all(
                        color: const Color(0xFF38BDF8).withValues(alpha: 0.3),
                        width: 0.8,
                      ),
                    ),
                    child: const Center(
                      child: Icon(
                        Icons.timer_outlined,
                        color: Color(0xFF38BDF8),
                        size: 20,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 2.5),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: const Color(0xFF1E293B).withValues(alpha: 0.4),
          ),
          child: Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: const Color(0xFF38BDF8).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: const Icon(
                  Icons.timer_outlined,
                  color: Color(0xFF38BDF8),
                  size: 17,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Auto-Lock Timer', style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                    Text(timeoutLabel(timeout), style: const TextStyle(color: Color(0xFF38BDF8), fontSize: 9.5, fontWeight: FontWeight.w600)),
                  ],
                ),
              ),
              DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: [0, 30, 60, 120, 300].contains(timeout) ? timeout : 60,
                  dropdownColor: const Color(0xFF1E293B),
                  icon: const Icon(Icons.keyboard_arrow_down_rounded, color: Color(0xFF94A3B8), size: 16),
                  style: TextStyle(color: accent.light, fontSize: 10.5, fontWeight: FontWeight.bold),
                  items: const [
                    DropdownMenuItem(value: 60, child: Text('1 min')),
                    DropdownMenuItem(value: 120, child: Text('2 min')),
                    DropdownMenuItem(value: 300, child: Text('5 min')),
                    DropdownMenuItem(value: 30, child: Text('30s')),
                    DropdownMenuItem(value: 0, child: Text('Instant')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      SecurityService.setAutoLockTimeout(val);
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Footer: User Profile & Auth
  Widget _buildSidebarFooter(BuildContext context, AppAccentTheme accent) {
    if (isCollapsed) {
      return Container(
        height: 60,
        alignment: Alignment.center,
        child: Tooltip(
          message: AuthService.isAuthenticated ? 'Account / Logout' : 'Sign In',
          child: InkWell(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AuthScreen()),
              );
            },
            borderRadius: BorderRadius.circular(20),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: const Color(0xFF1E293B),
              backgroundImage: AuthService.avatarUrl != null ? NetworkImage(AuthService.avatarUrl!) : null,
              child: AuthService.avatarUrl == null
                  ? Icon(
                      AuthService.isAuthenticated ? Icons.person : Icons.account_circle_outlined,
                      size: 18,
                      color: AuthService.isAuthenticated ? const Color(0xFF10B981) : const Color(0xFF818CF8),
                    )
                  : null,
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: const Color(0xFF1E293B),
            backgroundImage: AuthService.avatarUrl != null ? NetworkImage(AuthService.avatarUrl!) : null,
            child: AuthService.avatarUrl == null
                ? Icon(
                    AuthService.isAuthenticated ? Icons.person : Icons.account_circle_outlined,
                    size: 18,
                    color: AuthService.isAuthenticated ? const Color(0xFF10B981) : const Color(0xFF818CF8),
                  )
                : null,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  AuthService.displayName,
                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.bold),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                ValueListenableBuilder<bool>(
                  valueListenable: ConnectivityService().isOnline,
                  builder: (context, isOnline, _) {
                    final String subtitle = !AuthService.isAuthenticated
                        ? 'Encrypted Local'
                        : (isOnline ? 'Online Cloud' : 'Offline Mode');
                    final Color subColor = !AuthService.isAuthenticated
                        ? const Color(0xFF94A3B8)
                        : (isOnline ? const Color(0xFF10B981) : const Color(0xFFF59E0B));
                    return Text(
                      subtitle,
                      style: TextStyle(
                        color: subColor,
                        fontSize: 9.5,
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          Tooltip(
            message: AuthService.isAuthenticated ? 'Sign Out' : 'Sign In',
            child: IconButton(
              icon: Icon(
                AuthService.isAuthenticated ? Icons.logout_rounded : Icons.login_rounded,
                color: AuthService.isAuthenticated ? const Color(0xFFEF4444) : accent.light,
                size: 18,
              ),
              onPressed: () {
                if (AuthService.isAuthenticated) {
                  _confirmSignOut(context);
                } else {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AuthScreen()),
                  );
                }
              },
              splashRadius: 18,
            ),
          ),
        ],
      ),
    );
  }

  void _confirmSignOut(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E293B),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: const BorderSide(color: Color(0xFF334155), width: 1),
        ),
        title: const Row(
          children: [
            Icon(Icons.logout_rounded, color: Color(0xFFEF4444), size: 22),
            SizedBox(width: 10),
            Text(
              'Confirm Sign Out',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        content: Text(
          'Are you sure you want to sign out from your MsmKhata account?\n\n${AuthService.getSignOutSummaryText()}',
          style: const TextStyle(color: Color(0xFF94A3B8), fontSize: 13, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Stay Signed In', style: TextStyle(color: Color(0xFF94A3B8))),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFEF4444),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              elevation: 0,
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await AuthService.signOut();
            },
            icon: const Icon(Icons.logout_rounded, size: 16),
            label: const Text('Sign Out', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }
}

/// Paints a sleek border strictly on the right edge, curving smoothly around
/// the top-right and bottom-right rounded corners.
/// Top, bottom, and left edges remain completely borderless.
class _SidebarRightBorderPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double radius;

  const _SidebarRightBorderPainter({
    required this.color,
    required this.strokeWidth,
    required this.radius,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final half = strokeWidth / 2;
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final path = Path();
    // Start at top edge where the top-right corner radius begins
    path.moveTo(size.width - radius, half);
    // Smooth arc around the top-right corner
    path.arcToPoint(
      Offset(size.width - half, radius),
      radius: Radius.circular(radius),
      clockwise: true,
    );
    // Vertical line along the right edge
    path.lineTo(size.width - half, size.height - radius);
    // Smooth arc around the bottom-right corner
    path.arcToPoint(
      Offset(size.width - radius, size.height - half),
      radius: Radius.circular(radius),
      clockwise: true,
    );

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SidebarRightBorderPainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.radius != radius;
  }
}


