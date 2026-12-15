import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/theme/theme_provider.dart';
import 'package:saark_erp_mobile/core/theme/theme_toggle_button.dart';
import 'package:saark_erp_mobile/core/widgets/back_to_dashboard_button.dart';
import 'package:saark_erp_mobile/core/widgets/saark_logo.dart';
import 'package:saark_erp_mobile/core/biometrics/session_presence_dialog.dart';
import 'package:saark_erp_mobile/core/network/dio_client.dart';
import 'package:saark_erp_mobile/core/session/user_activity_tracker.dart';
import 'package:saark_erp_mobile/core/utils/web_utils.dart';
import 'package:saark_erp_mobile/core/widgets/birthday_celebration_dialog.dart';
import 'package:saark_erp_mobile/core/notifications/notifications_provider.dart';
import 'package:saark_erp_mobile/core/notifications/notifications_dialog.dart';

/// Opens the Enterprise Database Record Dashboard.
Future<void> _openDatabasePortal(BuildContext context) async {
  context.go('/admin/database');
}

// ─── Responsive Shell ────────────────────────────────────────────────────────


final todayBirthdayCelebrationProvider = StateProvider<Map<String, dynamic>?>((ref) => null);

class AppShell extends ConsumerStatefulWidget {
  final Widget child;
  final String currentRoute;

  const AppShell({
    super.key,
    required this.child,
    required this.currentRoute,
  });

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  Timer? _presenceTimer;
  Timer? _officeHoursTimer;
  Timer? _notificationsTimer;
  bool _isPresenceDialogOpen = false;
  bool _isDailyWorkAlarmOpen = false;
  DateTime? _dailyWorkAlarmSnoozedUntil;
  DateTime? _lastDailyWorkStatusCheck;

  static bool _birthdayPromptShownThisSession = false;
  Map<String, dynamic>? _birthdayData;

  @override
  void initState() {
    super.initState();
    _startPresenceTimer();
    _startOfficeHoursTimer();
    _startNotificationsPolling();
    _checkBirthdays();
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) _checkDailyWorkInitial();
    });
  }

  void _startNotificationsPolling() {
    _notificationsTimer?.cancel();
    Future.microtask(() {
      if (mounted && ref.read(currentUserProvider) != null) {
        ref.read(notificationsProvider.notifier).fetchNotifications();
      }
    });
    _notificationsTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      if (mounted && ref.read(currentUserProvider) != null) {
        ref.read(notificationsProvider.notifier).fetchNotifications(silent: true);
      }
    });
  }

  void _showTaskNotificationBanner(AppNotificationItem alert) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    final isTask =
        alert.module.toUpperCase() == 'TASK' && (alert.entityId?.isNotEmpty ?? false);
    final isBlocker = alert.isBlockerAlert;
    final accent = isBlocker ? AppTheme.error : AppTheme.primary;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppTheme.surface(context),
        duration: const Duration(seconds: 6),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(color: accent),
        ),
        content: Row(
          children: [
            Icon(
              isBlocker
                  ? Icons.warning_amber_rounded
                  : Icons.notifications_active_rounded,
              color: accent,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isTask ? '${alert.title} • ${alert.roleLabel}' : alert.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: AppTheme.textPrimary(context),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  if (alert.message.isNotEmpty)
                    Text(
                      alert.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: AppTheme.textSecondary(context),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        action: isTask
            ? SnackBarAction(
                label: 'View Task',
                textColor: accent,
                onPressed: () {
                  ref.read(notificationsProvider.notifier).markAsRead(alert.id);
                  if (mounted) {
                    context.go('/tasks/${alert.entityId}');
                  }
                },
              )
            : SnackBarAction(
                label: 'Dismiss',
                textColor: AppTypography.darkTextSecondary,
                onPressed: () =>
                    ref.read(notificationsProvider.notifier).markAsRead(alert.id),
              ),
      ),
    );
  }

  Future<void> _checkBirthdays() async {
    try {
      final dio = ref.read(dioProvider);
      final res = await dio.get('/hr/birthdays/today');
      if (res.statusCode == 200 && res.data != null) {
        final d = res.data['data'] ?? res.data;
        if (d is Map<String, dynamic>) {
          if (mounted) {
            setState(() => _birthdayData = d);
            ref.read(todayBirthdayCelebrationProvider.notifier).state = d;
          }
          if (!_birthdayPromptShownThisSession && d['hasCelebrantsToday'] == true) {
            _birthdayPromptShownThisSession = true;
            Future.delayed(const Duration(milliseconds: 900), () {
              if (mounted) {
                BirthdayCelebrationDialog.show(context, d);
              }
            });
          }
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _presenceTimer?.cancel();
    _officeHoursTimer?.cancel();
    _notificationsTimer?.cancel();
    super.dispose();
  }

  bool _isBypassUser(AuthUser? user) {
    if (user == null) return false;
    final u = user.username.toLowerCase();
    final n = user.fullName.toLowerCase();
    return u == 'saarkexploration30' ||
        u == 'saarkadmin' ||
        n.contains('rahul') ||
        user.employeeId == 'EMP-2026-005';
  }

  void _startPresenceTimer() {
    _presenceTimer?.cancel();
    // Check face presence every 45 minutes
    _presenceTimer = Timer.periodic(const Duration(minutes: 45), (_) {
      _triggerPresenceCheck();
    });
  }

  void _startOfficeHoursTimer() {
    _officeHoursTimer?.cancel();
    // Check clock every 15 seconds for 5:45-6:00 PM Daily Work alarm & 6:00 PM auto-logout
    _officeHoursTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      _checkEveningAutoLogout();
      _checkDailyWorkAlarmWindow();
    });
  }

  Future<void> _checkDailyWorkInitial() async {
    if (!mounted) return;
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    try {
      final dio = ref.read(dioProvider);
      final now = DateTime.now();
      final res = await dio.get(
        '/tasks/daily-work/status',
        queryParameters: {'tzOffsetMinutes': now.timeZoneOffset.inMinutes},
      );
      final d = res.data is Map ? (res.data['data'] ?? res.data) : null;
      if (d is! Map || !mounted) return;

      final isAlarmWin = (now.hour == 17 && now.minute >= 45) || d['isAlarmWindow'] == true;
      final todaySubmitted = d['todaySubmitted'] == true;
      if (isAlarmWin && !todaySubmitted && !_isDailyWorkAlarmOpen) {
        _showDailyWorkAlarmDialog(60 - now.minute);
        return;
      }
    } catch (_) {}
  }

  Future<void> _checkDailyWorkAlarmWindow() async {
    if (!mounted || _isDailyWorkAlarmOpen) return;
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final now = DateTime.now();
    if (now.hour != 17 || now.minute < 45) return;

    if (_dailyWorkAlarmSnoozedUntil != null &&
        now.isBefore(_dailyWorkAlarmSnoozedUntil!)) {
      return;
    }
    if (_lastDailyWorkStatusCheck != null &&
        now.difference(_lastDailyWorkStatusCheck!).inSeconds < 45) {
      return;
    }
    _lastDailyWorkStatusCheck = now;

    try {
      final dio = ref.read(dioProvider);
      final res = await dio.get(
        '/tasks/daily-work/status',
        queryParameters: {'tzOffsetMinutes': now.timeZoneOffset.inMinutes},
      );
      final d = res.data is Map ? (res.data['data'] ?? res.data) : null;
      if (d is Map && d['todaySubmitted'] != true && mounted && !_isDailyWorkAlarmOpen) {
        _showDailyWorkAlarmDialog((60 - now.minute).clamp(1, 15));
      }
    } catch (_) {}
  }

  void _showDailyWorkAlarmDialog(int minutesLeft) {
    if (!mounted || _isDailyWorkAlarmOpen) return;
    _isDailyWorkAlarmOpen = true;
    playAlarmChime();

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.darkSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Colors.orangeAccent, width: 1.5),
        ),
        title: const Row(
          children: [
            Icon(Icons.alarm_on_rounded, color: Colors.orangeAccent, size: 26),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Daily Work Reminder (5:45 – 6:00 PM)',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Text(
          'Only $minutesLeft min left before 6:00 PM. Please fill My Daily Work (today\'s completed work and next day\'s plan) now.',
          style: const TextStyle(fontSize: 14.5, color: Colors.white70, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () {
              _dailyWorkAlarmSnoozedUntil =
                  DateTime.now().add(const Duration(minutes: 3));
              _isDailyWorkAlarmOpen = false;
              Navigator.of(ctx).pop();
            },
            child: const Text('Snooze 3 min', style: TextStyle(fontSize: 14)),
          ),
          ElevatedButton.icon(
            onPressed: () {
              _dailyWorkAlarmSnoozedUntil =
                  DateTime.now().add(const Duration(minutes: 3));
              _isDailyWorkAlarmOpen = false;
              Navigator.of(ctx).pop();
              context.go('/tasks?tab=daily');
            },
            icon: const Icon(Icons.today_rounded, size: 18),
            label: const Text('Fill My Daily Work', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  void _checkEveningAutoLogout() {
    final now = DateTime.now();
    // 6:00 PM is 18:00
    if (now.hour >= 18) {
      final user = ref.read(currentUserProvider);
      if (user != null) {
        _officeHoursTimer?.cancel();
        _presenceTimer?.cancel();

        ref.read(authProvider.notifier).logout();
        if (mounted) {
          context.go('/login');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(Icons.schedule_rounded, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '⏰ Office Hours Closed (6:00 PM Auto-Logout Active). The system has automatically logged you out for the day.',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              backgroundColor: Color(0xFFFF9800),
              duration: Duration(seconds: 8),
            ),
          );
        }
      }
    }
  }

  void _triggerPresenceCheck() {
    if (!mounted || _isPresenceDialogOpen) return;

    final user = ref.read(currentUserProvider);
    if (user == null) return;

    // Automatic bypass for Rahul Yeole / Saarkadmin
    if (_isBypassUser(user)) {
      return;
    }

    _isPresenceDialogOpen = true;

    SessionPresenceDialog.show(
      context,
      currentRoute: widget.currentRoute,
      onVerified: () {
        _isPresenceDialogOpen = false;
        _startPresenceTimer(); // Reset 45-minute timer for next check
        UserActivityTracker.recordActivity(); // Reset continuous inactivity limit
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(Icons.verified_rounded, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Text('Presence verified. Resuming your work without change.'),
                ],
              ),
              backgroundColor: Color(0xFF10B981),
              duration: Duration(seconds: 3),
            ),
          );
        }
      },
      onFailed: () {
        _isPresenceDialogOpen = false;
        ref.read(authProvider.notifier).logout();
        if (mounted) {
          context.go('/login');
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Row(
                children: [
                  Icon(Icons.no_accounts_rounded, color: Colors.white, size: 18),
                  SizedBox(width: 8),
                  Text('Automatic Logout: 45-minute face presence verification failed (user not detected).'),
                ],
              ),
              backgroundColor: Colors.redAccent,
              duration: Duration(seconds: 6),
            ),
          );
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<NotificationsState>(notificationsProvider, (previous, next) {
      final alert = next.pendingAlert;
      if (alert != null && alert.id != previous?.pendingAlert?.id && mounted) {
        ref.read(notificationsProvider.notifier).dismissPendingAlert();
        _showTaskNotificationBanner(alert);
      }
    });

    if (widget.currentRoute.startsWith('/hr') ||
        widget.currentRoute.startsWith('/sales-marketing') ||
        widget.currentRoute.startsWith('/crm/customer-vendor') ||
        widget.currentRoute.startsWith('/production') ||
        widget.currentRoute.startsWith('/admin/database') ||
        widget.currentRoute.startsWith('/database')) {
      return widget.child;
    }

    final size = MediaQuery.of(context).size;
    final isDesktop = size.width >= 1024;
    final isTablet = size.width >= 600 && size.width < 1024;

    if (isDesktop) return _DesktopShell(currentRoute: widget.currentRoute, child: widget.child);
    if (isTablet) return _TabletShell(currentRoute: widget.currentRoute, child: widget.child);
    return _MobileShell(currentRoute: widget.currentRoute, child: widget.child);
  }
}

// ─── Navigation Items ────────────────────────────────────────────────────────

class _NavItem {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;

  const _NavItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.route,
  });
}

List<_NavItem> _getAuthorizedNavItems(AuthUser? user) {
  if (user == null) return [];

  final items = <_NavItem>[
    const _NavItem(
      label: 'Dashboard',
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard,
      route: '/dashboard',
    ),
  ];

  // 1. Sales & Marketing
  if (user.canAccessModule('SALES_MARKETING')) {
    items.add(const _NavItem(
      label: 'Sales & Marketing',
      icon: Icons.campaign_outlined,
      activeIcon: Icons.campaign,
      route: '/sales-marketing',
    ));
  }

  // Product & Development
  if (user.canAccessModule('PRODUCT_DEVELOPMENT')) {
    items.add(const _NavItem(
      label: 'Product & Development',
      icon: Icons.precision_manufacturing_outlined,
      activeIcon: Icons.precision_manufacturing_rounded,
      route: '/product-development',
    ));
  }

  // 2. B2B Trading
  if (user.canAccessModule('B2B_TRADING')) {
    items.add(const _NavItem(
      label: 'B2B Trading',
      icon: Icons.storefront_outlined,
      activeIcon: Icons.storefront,
      route: '/crm/enquiries',
    ));
  }

  // 3. Production Process
  if (user.canAccessModule('PRODUCTION')) {
    items.add(const _NavItem(
      label: 'Production Process',
      icon: Icons.precision_manufacturing_outlined,
      activeIcon: Icons.precision_manufacturing,
      route: '/production',
    ));
  }

  // 4. Project Management / Professional Services
  if (user.canAccessModule('PROJECTS')) {
    items.add(const _NavItem(
      label: 'Project Management / Professional Services',
      icon: Icons.folder_outlined,
      activeIcon: Icons.folder,
      route: '/projects',
    ));
  }

  // 5. Task Manager
  if (user.canAccessModule('TASKS')) {
    items.add(const _NavItem(
      label: 'Task Manager',
      icon: Icons.task_alt_outlined,
      activeIcon: Icons.task_alt,
      route: '/tasks',
    ));
  }

  // 6. Quality Control (QC) / Quality Assurance (QA)
  if (user.canAccessModule('QUALITY_CONTROL')) {
    items.add(const _NavItem(
      label: 'Quality Control (QC) / Quality Assurance (QA)',
      icon: Icons.verified_outlined,
      activeIcon: Icons.verified,
      route: '/production/management',
    ));
  }

  // 7. Panel Manufacturing
  if (user.canAccessModule('PANEL_MANUFACTURING')) {
    items.add(const _NavItem(
      label: 'Panel Manufacturing',
      icon: Icons.build_circle_outlined,
      activeIcon: Icons.build_circle,
      route: '/production/new',
    ));
  }

  // 8. Accounts & Finance
  if (user.canAccessModule('ACCOUNTS')) {
    items.add(const _NavItem(
      label: 'Accounts & Finance',
      icon: Icons.account_balance_outlined,
      activeIcon: Icons.account_balance,
      route: '/accounts',
    ));
  }

  // 9. HR (Human Resources)
  if (user.canAccessModule('HR')) {
    items.add(const _NavItem(
      label: 'HR (Human Resources)',
      icon: Icons.people_alt_outlined,
      activeIcon: Icons.people_alt,
      route: '/hr',
    ));
  }

  // 10. Attendance (Biometric Punching Device)
  if (user.canAccessModule('ATTENDANCE')) {
    items.add(const _NavItem(
      label: 'Attendance',
      icon: Icons.access_time_outlined,
      activeIcon: Icons.access_time,
      route: '/attendance',
    ));
  }

  // 11. Purchase / Procurement
  if (user.canAccessModule('PURCHASE')) {
    items.add(const _NavItem(
      label: 'Purchase / Procurement',
      icon: Icons.shopping_bag_outlined,
      activeIcon: Icons.shopping_bag,
      route: '/purchase/orders',
    ));
  }

  // 12. Stores / Warehouse
  if (user.canAccessModule('INVENTORY')) {
    items.add(const _NavItem(
      label: 'Stores / Warehouse',
      icon: Icons.warehouse_outlined,
      activeIcon: Icons.warehouse,
      route: '/inventory',
    ));
  }

  // 13. Maintenance
  if (user.canAccessModule('MAINTENANCE')) {
    items.add(const _NavItem(
      label: 'Maintenance',
      icon: Icons.home_repair_service_outlined,
      activeIcon: Icons.home_repair_service,
      route: '/my-work',
    ));
  }

  // 14. R&D / Engineering
  if (user.canAccessModule('RESEARCH_DEVELOPMENT')) {
    items.add(const _NavItem(
      label: 'R&D / Engineering',
      icon: Icons.science_outlined,
      activeIcon: Icons.science,
      route: '/production/specs',
    ));
  }

  // 15. Asset Management / Fixed Assets
  if (user.canAccessModule('ASSET_MANAGEMENT')) {
    items.add(const _NavItem(
      label: 'Asset Management / Fixed Assets',
      icon: Icons.domain_outlined,
      activeIcon: Icons.domain,
      route: '/inventory?view=assets',
    ));
  }

  // 16. EHS / Risk Management
  if (user.canAccessModule('PROJECTS')) {
    items.add(const _NavItem(
      label: 'EHS / Risk Management',
      icon: Icons.shield_outlined,
      activeIcon: Icons.shield,
      route: '/projects?tab=ehs',
    ));
  }

  // 17. Administration & IT (Admin Console)
  if (user.isAdmin || user.canAccessModule('ADMINISTRATION')) {
    items.add(const _NavItem(
      label: 'Administration & IT',
      icon: Icons.admin_panel_settings_outlined,
      activeIcon: Icons.admin_panel_settings,
      route: '/admin',
    ));
  }

  // 18. Customer Service
  if (user.isAdmin || user.canAccessModule('CUSTOMER_SERVICE') || user.canView('CRM')) {
    items.add(const _NavItem(
      label: 'Customer Service',
      icon: Icons.support_agent_outlined,
      activeIcon: Icons.support_agent,
      route: '/crm/follow-ups',
    ));
  }

  // 19. Point of Sale (POS) / Invoicing
  if (user.isAdmin || user.canAccessModule('POS') || user.canView('SALES')) {
    items.add(const _NavItem(
      label: 'Point of Sale (POS)',
      icon: Icons.point_of_sale_outlined,
      activeIcon: Icons.point_of_sale,
      route: '/crm/invoices',
    ));
  }

  // 20. Supply Chain & Vendors
  if (user.isAdmin || user.canAccessModule('SUPPLY_CHAIN') || user.canView('PURCHASE')) {
    items.add(const _NavItem(
      label: 'Supply Chain & Vendors',
      icon: Icons.local_shipping_outlined,
      activeIcon: Icons.local_shipping,
      route: '/vendors',
    ));
  }

  return items;
}

int _getNavIndex(List<_NavItem> items, String route) {
  for (int i = 0; i < items.length; i++) {
    if (items[i].route == route) return i;
  }
  if (route.startsWith('/admin/database') || route.startsWith('/database')) {
    final idx = items.indexWhere((it) => it.route == '/admin/database');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/sales-marketing')) {
    final idx = items.indexWhere((it) => it.route == '/sales-marketing');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/crm/enquiries')) {
    final idx = items.indexWhere((it) => it.route == '/crm/enquiries');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/crm/follow-ups') || route.startsWith('/customers')) {
    final idx = items.indexWhere((it) => it.route == '/crm/follow-ups');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/crm/invoices')) {
    final idx = items.indexWhere((it) => it.route == '/crm/invoices');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/crm') || route.startsWith('/sales')) {
    final idx = items.indexWhere((it) => it.route == '/sales-marketing');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/production/management')) {
    final idx = items.indexWhere((it) => it.route == '/production/management');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/production/new')) {
    final idx = items.indexWhere((it) => it.route == '/production/new');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/production/specs')) {
    final idx = items.indexWhere((it) => it.route == '/production/specs');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/production')) {
    final idx = items.indexWhere((it) => it.route == '/production');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/inventory')) {
    final idx = items.indexWhere((it) => it.route == '/inventory');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/purchase')) {
    final idx = items.indexWhere((it) => it.route.startsWith('/purchase'));
    if (idx != -1) return idx;
  }
  if (route.startsWith('/projects')) {
    final idx = items.indexWhere((it) => it.route.startsWith('/projects'));
    if (idx != -1) return idx;
  }
  if (route.startsWith('/tasks')) {
    final idx = items.indexWhere((it) => it.route == '/tasks');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/my-work')) {
    final idx = items.indexWhere((it) => it.route == '/my-work');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/accounts')) {
    final idx = items.indexWhere((it) => it.route == '/accounts');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/hr') || route.startsWith('/staff')) {
    final idx = items.indexWhere((it) => it.route == '/hr');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/reports')) {
    final idx = items.indexWhere((it) => it.route.startsWith('/reports'));
    if (idx != -1) return idx;
  }
  if (route.startsWith('/admin')) {
    final idx = items.indexWhere((it) => it.route == '/admin');
    if (idx != -1) return idx;
  }
  if (route.startsWith('/vendors')) {
    final idx = items.indexWhere((it) => it.route == '/vendors');
    if (idx != -1) return idx;
  }
  if (route == '/dashboard' || route == '/') {
    return 0;
  }
  return 0;
}

// ─── Desktop Shell ───────────────────────────────────────────────────────────

class _DesktopShell extends ConsumerWidget {
  final Widget child;
  final String currentRoute;

  const _DesktopShell({required this.child, required this.currentRoute});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final navItems = _getAuthorizedNavItems(user);
    final selectedIdx = _getNavIndex(navItems, currentRoute);
    final isDashboard = currentRoute == '/dashboard' || currentRoute == '/';

    return Scaffold(
      body: Row(
        children: [
          // Sidebar
          Container(
            width: 220,
            decoration: BoxDecoration(
              color: AppTheme.surface(context),
              border: Border(right: BorderSide(color: AppTheme.border(context))),
            ),
            child: Column(
              children: [
                // Logo
                Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SaarkBrandHeader(
                      badgeSize: 34,
                      fontSize: 13,
                      isCompact: false,
                      onTap: () {
                        if (currentRoute != '/dashboard' && currentRoute != '/') {
                          context.go('/dashboard');
                        }
                      },
                      onDoubleTap: isDashboard
                          ? () => _openDatabasePortal(context)
                          : null,
                    ),
                  ),
                ),
                // Navigation items
                Expanded(
                  child: isDashboard
                      ? ListView(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: navItems.map((item) {
                            final isActive = navItems.indexOf(item) == selectedIdx;
                            return _SidebarItem(
                              item: item,
                              isActive: isActive,
                              onTap: () => context.go(item.route),
                            );
                          }).toList(),
                        )
                      : ListView(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base, vertical: AppSpacing.xs),
                              child: Text(
                                'ACTIVE MODULE',
                                style: TextStyle(
                                  fontSize: AppTypography.scaleMicro,
                                  fontWeight: AppTypography.bold,
                                  letterSpacing: 1.2,
                                  color: AppTheme.textMuted(context),
                                ),
                              ),
                            ),
                            if (selectedIdx >= 0 && selectedIdx < navItems.length)
                              _SidebarItem(
                                item: navItems[selectedIdx],
                                isActive: true,
                                onTap: () {},
                              ),
                            // Notice: Other modules locked until return to Dashboard
                            Container(
                              margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.md),
                              padding: AppSpacing.pMd,
                              decoration: BoxDecoration(
                                color: AppTheme.card(context),
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: AppTheme.border(context)),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.lock_outline, size: 14, color: AppTheme.warning),
                                      AppSpacing.gapW6,
                                      Text(
                                        'Modules Locked',
                                        style: TextStyle(
                                          fontSize: AppTypography.scaleLabelMedium,
                                          fontWeight: AppTypography.semiBold,
                                          color: AppTheme.textPrimary(context),
                                        ),
                                      ),
                                    ],
                                  ),
                                  AppSpacing.gapH6,
                                  Text(
                                    'Other modules (HR, Admin, etc.) are disabled while inside this module.\n\nClick "Back to Dashboard" above to switch modules.',
                                    style: TextStyle(
                                      fontSize: AppTypography.scaleLabelSmall,
                                      color: AppTheme.textSecondary(context),
                                      height: AppTypography.leadingBody,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
                // User profile at bottom
                Container(
                  padding: AppSpacing.pMd,
                  decoration: BoxDecoration(
                    color: AppTheme.bg(context),
                    border: Border(top: BorderSide(color: AppTheme.border(context))),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor: AppTheme.primary,
                        child: Text(
                          (user?.fullName.isNotEmpty == true)
                              ? user!.fullName[0].toUpperCase()
                              : 'A',
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: AppTypography.bold),
                        ),
                      ),
                      AppSpacing.gapW8,
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.fullName ?? 'User',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: AppTypography.semiBold,
                                color: AppTheme.textPrimary(context),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              user?.designation ?? user?.roles.firstOrNull ?? '',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppTheme.textSecondary(context),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.logout, size: 16, color: AppTheme.textSecondary(context)),
                        onPressed: () async {
                          await ref.read(authProvider.notifier).logout();
                          if (context.mounted) context.go('/login');
                        },
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Main Content
          Expanded(
            child: Column(
              children: [
                _TopHeader(currentRoute: currentRoute, user: user, ref: ref),
                Expanded(child: child),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Tablet Shell (Navigation Rail) ─────────────────────────────────────────

class _TabletShell extends ConsumerWidget {
  final Widget child;
  final String currentRoute;

  const _TabletShell({required this.child, required this.currentRoute});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final navItems = _getAuthorizedNavItems(user);
    final selectedIndex = _getNavIndex(navItems, currentRoute);
    final isDashboard = currentRoute == '/dashboard' || currentRoute == '/';

    if (!isDashboard) {
      final activeItem = (selectedIndex >= 0 && selectedIndex < navItems.length)
          ? navItems[selectedIndex]
          : null;

      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              backgroundColor: AppTheme.darkSurface,
              selectedIndex: 1,
              onDestinationSelected: (i) {
                if (i == 0) {
                  context.go('/dashboard');
                }
              },
              labelType: NavigationRailLabelType.all,
              selectedIconTheme: const IconThemeData(color: AppTheme.primary),
              selectedLabelTextStyle: const TextStyle(color: AppTheme.primary, fontSize: 10),
              unselectedIconTheme: const IconThemeData(color: Colors.grey, size: 22),
              unselectedLabelTextStyle: const TextStyle(color: Colors.grey, fontSize: 10),
              destinations: [
                const NavigationRailDestination(
                  icon: Icon(Icons.arrow_back),
                  selectedIcon: Icon(Icons.arrow_back),
                  label: Text('Dashboard'),
                ),
                NavigationRailDestination(
                  icon: Icon(activeItem?.activeIcon ?? Icons.folder),
                  selectedIcon: Icon(activeItem?.activeIcon ?? Icons.folder),
                  label: Text(activeItem?.label.split(' ').first ?? 'Module'),
                ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }

    return Scaffold(
      body: Row(
        children: [
          NavigationRail(
            backgroundColor: AppTheme.surface(context),
            selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
            onDestinationSelected: (i) => context.go(navItems[i].route),
            labelType: NavigationRailLabelType.all,
            selectedIconTheme: const IconThemeData(color: AppTheme.primary),
            selectedLabelTextStyle: const TextStyle(color: AppTheme.primary, fontSize: 10),
            unselectedIconTheme: const IconThemeData(color: Colors.grey, size: 22),
            unselectedLabelTextStyle: const TextStyle(color: Colors.grey, fontSize: 10),
            destinations: navItems.take(7).map((item) => NavigationRailDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.activeIcon),
              label: Text(item.label),
            )).toList(),
          ),
          const VerticalDivider(width: 1),
          Expanded(child: child),
        ],
      ),
    );
  }
}

// ─── Mobile Shell (Bottom Nav + Drawer) ──────────────────────────────────────

class _MobileBottomTab {
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String route;
  final bool isMore;

  const _MobileBottomTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
    this.route = '',
    this.isMore = false,
  });
}

class _MobileShell extends ConsumerStatefulWidget {
  final Widget child;
  final String currentRoute;

  const _MobileShell({required this.child, required this.currentRoute});

  @override
  ConsumerState<_MobileShell> createState() => _MobileShellState();
}

class _MobileShellState extends ConsumerState<_MobileShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final birthdayData = ref.watch(todayBirthdayCelebrationProvider);
    final navItems = _getAuthorizedNavItems(user);
    final isDashboard = widget.currentRoute == '/dashboard' || widget.currentRoute == '/';

    // Build responsive mobile bottom destinations
    final mobileTabs = <_MobileBottomTab>[
      const _MobileBottomTab(
        label: 'Dashboard',
        icon: Icons.dashboard_outlined,
        activeIcon: Icons.dashboard,
        route: '/dashboard',
      ),
    ];

    if (user?.canView('CRM') == true || user?.canView('CUSTOMERS') == true) {
      mobileTabs.add(const _MobileBottomTab(
        label: 'Sales & Mktg',
        icon: Icons.campaign_outlined,
        activeIcon: Icons.campaign,
        route: '/sales-marketing',
      ));
    }

    if (user?.canView('TASKS') == true) {
      mobileTabs.add(const _MobileBottomTab(
        label: 'Tasks',
        icon: Icons.task_alt_outlined,
        activeIcon: Icons.task_alt,
        route: '/tasks',
      ));
    } else if (user?.canView('PROJECTS') == true) {
      mobileTabs.add(const _MobileBottomTab(
        label: 'Projects',
        icon: Icons.folder_outlined,
        activeIcon: Icons.folder,
        route: '/projects',
      ));
    }

    mobileTabs.add(const _MobileBottomTab(
      label: 'My Work',
      icon: Icons.home_repair_service_outlined,
      activeIcon: Icons.home_repair_service,
      route: '/my-work',
    ));

    mobileTabs.add(const _MobileBottomTab(
      label: 'More',
      icon: Icons.grid_view_outlined,
      activeIcon: Icons.grid_view_rounded,
      isMore: true,
    ));

    // Determine active index for mobile bottom navigation
    int selectedIndex = -1;
    for (int i = 0; i < mobileTabs.length; i++) {
      if (mobileTabs[i].isMore) continue;
      final r = mobileTabs[i].route;
      if (r == '/dashboard' && isDashboard) {
        selectedIndex = i;
        break;
      }
      if (r != '/dashboard' && widget.currentRoute.startsWith(r)) {
        selectedIndex = i;
        break;
      }
    }

    // Check if on sub-CRM routes like /crm/pipeline, /crm/follow-ups, /crm/leads, /crm/enquiries, /sales-marketing, /sales
    if (selectedIndex == -1 && (widget.currentRoute.startsWith('/crm') || widget.currentRoute.startsWith('/sales-marketing') || widget.currentRoute.startsWith('/customers') || widget.currentRoute.startsWith('/sales'))) {
      final crmIdx = mobileTabs.indexWhere((t) => t.route == '/sales-marketing' || t.route == '/crm/dashboard');
      if (crmIdx != -1) selectedIndex = crmIdx;
    }

    // Default to the "More" tab if current page is from the drawer (e.g. /vendors, /inventory, etc.)
    if (selectedIndex == -1) {
      final moreIdx = mobileTabs.indexWhere((t) => t.isMore);
      selectedIndex = moreIdx != -1 ? moreIdx : 0;
    }

    return Scaffold(
      key: _scaffoldKey,
      appBar: isDashboard
          ? AppBar(
              leading: IconButton(
                icon: const Icon(Icons.menu),
                onPressed: () => _scaffoldKey.currentState?.openDrawer(),
              ),
              title: SaarkBrandHeader(
                badgeSize: 28,
                fontSize: 13,
                isCompact: true,
                onTap: () {
                  if (widget.currentRoute != '/dashboard' && widget.currentRoute != '/') {
                    context.go('/dashboard');
                  }
                },
                onDoubleTap: isDashboard
                    ? () => _openDatabasePortal(context)
                    : null,
              ),
              actions: [
                if (birthdayData != null && birthdayData['hasCelebrantsToday'] == true) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: InkWell(
                      onTap: () {
                        BirthdayCelebrationDialog.show(context, birthdayData);
                      },
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFF26522), Color(0xFFFF8A00)],
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFF26522).withOpacity(0.35),
                              blurRadius: 8,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.cake, color: Colors.white, size: 14),
                            if (MediaQuery.of(context).size.width >= 390) ...[
                              const SizedBox(width: 4),
                              Text(
                                birthdayData['isMyBirthday'] == true
                                    ? 'Birthday! 🎉'
                                    : "Birthday! 🎂",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                ],
                const ThemeModeToggleButton(compact: true),
                _NotificationBellButton(
                  birthdayData: birthdayData,
                  iconColor: AppTheme.textSecondary(context),
                  iconSize: 21,
                ),
                PopupMenuButton(
                  icon: CircleAvatar(
                    radius: 13,
                    backgroundColor: AppTheme.primary,
                    child: Text(
                      (user?.fullName.isNotEmpty == true) ? user!.fullName[0].toUpperCase() : 'A',
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      child: const Row(children: [Icon(Icons.logout, size: 16), SizedBox(width: 8), Text('Logout')]),
                      onTap: () async {
                        await ref.read(authProvider.notifier).logout();
                        if (context.mounted) context.go('/login');
                      },
                    ),
                  ],
                ),
                const SizedBox(width: 6),
              ],
            )
          : null,
      drawer: _buildDrawer(context, user, navItems),
      body: SafeArea(
        top: !isDashboard,
        bottom: false,
        child: widget.child,
      ),
      bottomNavigationBar: mobileTabs.isNotEmpty
          ? NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: (i) {
                if (mobileTabs[i].isMore) {
                  _scaffoldKey.currentState?.openDrawer();
                } else {
                  context.go(mobileTabs[i].route);
                }
              },
              backgroundColor: AppTheme.surface(context),
              indicatorColor: AppTheme.primary.withValues(alpha: 0.2),
              destinations: mobileTabs.map((item) => NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.activeIcon, color: AppTheme.primary),
                label: item.label,
              )).toList(),
            )
          : null,
    );
  }

  Widget _buildDrawer(BuildContext context, AuthUser? user, List<_NavItem> navItems) {
    final isDashboard = widget.currentRoute == '/dashboard' || widget.currentRoute == '/';
    final selectedIdx = _getNavIndex(navItems, widget.currentRoute);

    return Drawer(
      backgroundColor: AppTheme.surface(context),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              color: AppTheme.bg(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SaarkFullLogoCard(width: double.infinity, height: 60, padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: AppTheme.primary,
                        child: Text(
                          (user?.fullName.isNotEmpty == true) ? user!.fullName[0] : 'A',
                          style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.fullName ?? 'User',
                              style: TextStyle(
                                fontWeight: AppTypography.bold,
                                fontSize: AppTypography.scaleTitleMedium,
                                color: AppTheme.textPrimary(context),
                              ),
                            ),
                            Text(
                              user?.designation ?? '',
                              style: TextStyle(
                                color: AppTheme.textSecondary(context),
                                fontSize: AppTypography.scaleLabelMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: isDashboard
                  ? ListView(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      children: navItems.map((item) {
                        final isActive = navItems.indexOf(item) == selectedIdx;
                        return ListTile(
                          leading: Icon(
                            isActive ? item.activeIcon : item.icon,
                            color: isActive ? AppTheme.primary : AppTheme.textMuted(context),
                            size: 20,
                          ),
                          title: Text(
                            item.label,
                            style: TextStyle(
                              color: isActive ? AppTheme.primary : AppTheme.textPrimary(context),
                              fontWeight: isActive ? AppTypography.semiBold : AppTypography.regular,
                              fontSize: AppTypography.scaleTitleSmall,
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            context.go(item.route);
                          },
                        );
                      }).toList(),
                    )
                  : ListView(
                      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                      children: [
                        ListTile(
                          leading: const Icon(Icons.arrow_back, color: Color(0xFFF15A24), size: 22),
                          title: const Text(
                            'Back to Dashboard',
                            style: TextStyle(
                              color: Color(0xFFF15A24),
                              fontWeight: AppTypography.bold,
                              fontSize: AppTypography.scaleTitleSmall,
                            ),
                          ),
                          onTap: () {
                            Navigator.pop(context);
                            context.go('/dashboard');
                          },
                        ),
                        Divider(color: AppTheme.border(context)),
                        if (selectedIdx >= 0 && selectedIdx < navItems.length)
                          ListTile(
                            leading: Icon(
                              navItems[selectedIdx].activeIcon,
                              color: AppTheme.primary,
                              size: 20,
                            ),
                            title: Text(
                              navItems[selectedIdx].label,
                              style: const TextStyle(
                                color: AppTheme.primary,
                                fontWeight: AppTypography.bold,
                                fontSize: AppTypography.scaleTitleSmall,
                              ),
                            ),
                            subtitle: Text(
                              'Active Module',
                              style: TextStyle(color: AppTheme.textSecondary(context), fontSize: 11),
                            ),
                            onTap: () => Navigator.pop(context),
                          ),
                        Container(
                          margin: AppSpacing.allMd,
                          padding: AppSpacing.allMd,
                          decoration: BoxDecoration(
                            color: AppTheme.card(context),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: AppTheme.border(context)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.lock_outline, size: 16, color: AppTheme.warning),
                              AppSpacing.gapW8,
                              Expanded(
                                child: Text(
                                  'Other modules (HR, Admin, etc.) are locked. Return to Dashboard to switch modules.',
                                  style: TextStyle(
                                    fontSize: AppTypography.scaleLabelSmall,
                                    color: AppTheme.textSecondary(context),
                                    height: AppTypography.leadingBody,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            Divider(height: 1, color: AppTheme.border(context)),
            SwitchListTile.adaptive(
              secondary: Icon(
                AppTheme.isDark(context) ? Icons.dark_mode : Icons.light_mode,
                size: 20,
                color: AppTheme.primary,
              ),
              title: Text(
                AppTheme.isDark(context) ? 'White Screen Mode' : 'Dark Screen Mode',
                style: TextStyle(
                  color: AppTheme.textPrimary(context),
                  fontSize: AppTypography.scaleTitleSmall,
                  fontWeight: FontWeight.w600,
                ),
              ),
              value: !AppTheme.isDark(context),
              activeTrackColor: AppTheme.primary,
              onChanged: (isLight) {
                ref
                    .read(themeModeProvider.notifier)
                    .setThemeMode(isLight ? ThemeMode.light : ThemeMode.dark);
              },
            ),
            ListTile(
              leading: Icon(Icons.logout, size: 20, color: AppTheme.textSecondary(context)),
              title: Text(
                'Logout',
                style: TextStyle(color: AppTheme.textSecondary(context), fontSize: AppTypography.scaleTitleSmall),
              ),
              onTap: () async {
                await ref.read(authProvider.notifier).logout();
                if (context.mounted) context.go('/login');
              },
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Sidebar Item ─────────────────────────────────────────────────────────────

class _SidebarItem extends StatelessWidget {
  final _NavItem item;
  final bool isActive;
  final VoidCallback onTap;

  const _SidebarItem({required this.item, required this.isActive, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xxs),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm),
        decoration: BoxDecoration(
          color: isActive ? AppTheme.primary.withValues(alpha: 0.15) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: isActive ? Border.all(color: AppTheme.primary.withValues(alpha: 0.35)) : null,
        ),
        child: Row(
          children: [
            Icon(
              isActive ? item.activeIcon : item.icon,
              size: 18,
              color: isActive ? AppTheme.primary : AppTheme.textMuted(context),
            ),
            AppSpacing.gapW10,
            Expanded(
              child: Text(
                item.label,
                style: TextStyle(
                  fontSize: AppTypography.scaleBodySmall,
                  height: AppTypography.leadingLabel,
                  fontWeight: isActive ? AppTypography.semiBold : AppTypography.regular,
                  color: isActive ? AppTheme.primary : AppTheme.textSecondary(context),
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NotificationBellButton extends ConsumerWidget {
  final Map<String, dynamic>? birthdayData;
  final Color? iconColor;
  final double iconSize;

  const _NotificationBellButton({
    required this.birthdayData,
    this.iconColor,
    this.iconSize = 24,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unreadCount = ref.watch(
      notificationsProvider.select((s) => s.unreadCount),
    );
    final hasBirthday =
        birthdayData != null && birthdayData!['hasCelebrantsToday'] == true;

    return IconButton(
      tooltip: unreadCount > 0
          ? 'Notifications ($unreadCount unread)'
          : 'Notifications & Celebrations',
      onPressed: () {
        ref.read(notificationsProvider.notifier).fetchNotifications(silent: true);
        NotificationsDialog.show(context, birthdayData: birthdayData);
      },
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          Icon(
            Icons.notifications_outlined,
            size: iconSize,
            color: iconColor,
          ),
          if (unreadCount > 0)
            Positioned(
              right: -5,
              top: -4,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF26522),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: AppTheme.surface(context), width: 1.5),
                ),
                alignment: Alignment.center,
                child: Text(
                  unreadCount > 9 ? '9+' : '$unreadCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    height: 1.1,
                  ),
                ),
              ),
            )
          else if (hasBirthday)
            Positioned(
              right: 0,
              top: 0,
              child: Container(
                width: 8,
                height: 8,
                decoration: const BoxDecoration(
                  color: Color(0xFFF26522),
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Top Header ───────────────────────────────────────────────────────────────

class _TopHeader extends StatelessWidget {
  final String currentRoute;
  final AuthUser? user;
  final WidgetRef ref;

  const _TopHeader({required this.currentRoute, this.user, required this.ref});

  @override
  Widget build(BuildContext context) {
    final birthdayData = ref.watch(todayBirthdayCelebrationProvider);
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
      decoration: BoxDecoration(
        color: AppTheme.surface(context),
        border: Border(bottom: BorderSide(color: AppTheme.border(context))),
      ),
      child: Row(
        children: [
          if (currentRoute != '/dashboard' && currentRoute != '/') ...[
            const BackToDashboardButton(),
            AppSpacing.gapW12,
            Container(width: 1, height: 24, color: AppTheme.border(context)),
            AppSpacing.gapW12,
          ],
          // Breadcrumb
          Icon(Icons.chevron_right, size: 16, color: AppTheme.textMuted(context)),
          AppSpacing.gapW4,
          Text(
            _getPageTitle(currentRoute),
            style: TextStyle(
              fontWeight: AppTypography.semiBold,
              fontSize: AppTypography.scaleTitleMedium,
              height: AppTypography.leadingTitle,
              color: AppTheme.textPrimary(context),
            ),
          ),
          const Spacer(),
          // Global Search
          Container(
            width: 240,
            height: 38,
            decoration: BoxDecoration(
              color: AppTheme.bg(context),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: AppTheme.border(context)),
            ),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search modules & records...',
                prefixIcon: Icon(Icons.search, size: 16, color: AppTheme.textMuted(context)),
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
                hintStyle: TextStyle(
                  fontSize: AppTypography.scaleBodySmall,
                  color: AppTheme.textMuted(context),
                ),
              ),
              style: TextStyle(
                fontSize: AppTypography.scaleBodySmall,
                color: AppTheme.textPrimary(context),
              ),
            ),
          ),
          AppSpacing.gapW12,
          const ThemeModeToggleButton(),
          AppSpacing.gapW12,
          // Today's Birthday Celebration Pill
          if (birthdayData != null && birthdayData['hasCelebrantsToday'] == true) ...[
            InkWell(
              onTap: () {
                BirthdayCelebrationDialog.show(context, birthdayData);
              },
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF26522), Color(0xFFFF8A00)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF26522).withOpacity(0.35),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cake, color: Colors.white, size: 16),
                    const SizedBox(width: 6),
                    Text(
                      birthdayData['isMyBirthday'] == true
                          ? 'Happy Birthday to You! 🎉'
                          : "Today's Birthday! 🎂",
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AppSpacing.gapW16,
          ],
          // Notifications
          _NotificationBellButton(
            birthdayData: birthdayData,
            iconColor: AppTheme.textSecondary(context),
          ),
          const SizedBox(width: 8),
          // User Avatar + dropdown
          PopupMenuButton(
            child: Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  backgroundColor: AppTheme.primary,
                  child: Text(
                    (user?.fullName.isNotEmpty == true) ? user!.fullName[0] : 'A',
                    style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(user?.fullName ?? 'User',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    Text(user?.designation ?? '', style: const TextStyle(fontSize: 10, color: Colors.grey)),
                  ],
                ),
                const SizedBox(width: 4),
                const Icon(Icons.keyboard_arrow_down, size: 16, color: Colors.grey),
              ],
            ),
            itemBuilder: (_) => <PopupMenuEntry>[
              PopupMenuItem(
                child: const Row(children: [Icon(Icons.person_outline, size: 16), SizedBox(width: 8), Text('My Profile')]),
                onTap: () {},
              ),
              PopupMenuItem(
                child: const Row(children: [Icon(Icons.settings_outlined, size: 16), SizedBox(width: 8), Text('Settings')]),
                onTap: () {},
              ),
              const PopupMenuDivider(),
              PopupMenuItem(
                child: const Row(children: [Icon(Icons.logout, size: 16, color: Colors.red), SizedBox(width: 8), Text('Logout', style: TextStyle(color: Colors.red))]),
                onTap: () async {
                  await ref.read(authProvider.notifier).logout();
                  if (context.mounted) context.go('/login');
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _getPageTitle(String route) {
    if (route.startsWith('/dashboard')) return 'Dashboard';
    if (route.startsWith('/sales-marketing')) return 'Sales & Marketing';
    if (route.startsWith('/product-development')) return 'Product & Development';
    if (route.startsWith('/crm/enquiries')) return 'B2B Trading';
    if (route.startsWith('/crm/follow-ups') || route.startsWith('/customers')) return 'Customer Service';
    if (route.startsWith('/crm/invoices') || route.startsWith('/sales/invoices')) return 'Point of Sale (POS) / E-Commerce';
    if (route.startsWith('/crm') || route.startsWith('/sales')) return 'Sales & Marketing';
    if (route.startsWith('/production/management')) return 'Quality Control (QC) / QA';
    if (route.startsWith('/production/new')) return 'Panel Manufacturing';
    if (route.startsWith('/production/specs')) return 'R&D / Engineering';
    if (route.startsWith('/production')) return 'Production Process';
    if (route.startsWith('/projects')) return 'Project Management / Professional Services';
    if (route.startsWith('/tasks')) return 'Task Manager';
    if (route.startsWith('/my-work')) return 'Maintenance';
    if (route.startsWith('/accounts')) return 'Accounts & Finance';
    if (route.startsWith('/hr') || route.startsWith('/staff')) return 'HR (Human Resources)';
    if (route.startsWith('/purchase')) return 'Purchase / Procurement';
    if (route.startsWith('/inventory')) return 'Stores / Warehouse';
    if (route.startsWith('/vendors')) return 'Supply Chain / Logistics';
    if (route.startsWith('/reports')) return 'Legal & Compliance';
    if (route.startsWith('/admin')) return 'Administration & IT';
    return 'ERP';
  }
}
