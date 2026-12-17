import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:saark_erp_mobile/core/constants/app_constants.dart';
import 'package:saark_erp_mobile/core/storage/app_storage.dart';

// ─── Auth State Model ───────────────────────────────────────────────────────

class AuthUser {
  final String id;
  final String username;
  final String email;
  final String fullName;
  final String? phone;
  final String? designation;
  final String? department;
  final String? staffId;
  final String? employeeId;
  final List<String> roles;
  final List<String> permissions;
  final List<String> assignedModules;
  final String? targetRoute;
  final String? targetModule;

  const AuthUser({
    required this.id,
    required this.username,
    required this.email,
    required this.fullName,
    this.phone,
    this.designation,
    this.department,
    this.staffId,
    this.employeeId,
    required this.roles,
    required this.permissions,
    this.assignedModules = const [],
    this.targetRoute,
    this.targetModule,
  });

  factory AuthUser.fromJson(Map<String, dynamic> json) {
    List<String> modules = [];
    final rawModules = json['assignedModules'] ?? json['user']?['assignedModules'];
    if (rawModules is List) {
      modules = rawModules.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    } else if (rawModules is String && rawModules.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawModules);
        if (decoded is List) {
          modules = decoded.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
        }
      } catch (_) {
        modules = rawModules.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      }
    }

    return AuthUser(
      id: json['id'] ?? '',
      username: json['username'] ?? '',
      email: json['email'] ?? '',
      fullName: json['fullName'] ?? '',
      phone: json['phone'],
      designation: json['designation'],
      department: json['department'],
      staffId: json['staffId'],
      employeeId: json['employeeId'],
      roles: List<String>.from(json['roles'] ?? []),
      permissions: List<String>.from(json['permissions'] ?? []),
      assignedModules: modules,
      targetRoute: json['targetRoute'],
      targetModule: json['targetModule'],
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'username': username,
        'email': email,
        'fullName': fullName,
        'phone': phone,
        'designation': designation,
        'department': department,
        'staffId': staffId,
        'employeeId': employeeId,
        'roles': roles,
        'permissions': permissions,
        'assignedModules': assignedModules,
        if (targetRoute != null) 'targetRoute': targetRoute,
        if (targetModule != null) 'targetModule': targetModule,
      };

  bool get isAdmin =>
      roles.contains('ADMIN') ||
      username.toLowerCase() == 'saarkadmin' ||
      username.toLowerCase() == 'admin' ||
      username.toLowerCase() == 'salessaark9' ||
      email.toLowerCase().contains('salessaark9') ||
      email.toLowerCase().contains('admin') ||
      roles.any((r) =>
          r.toUpperCase().contains('ADMIN') ||
          r.toUpperCase().contains('SUPER') ||
          r.toUpperCase().contains('DIRECTOR') ||
          r.toUpperCase().contains('OWNER') ||
          r.toUpperCase().contains('SALES_MGR')) ||
      department?.toUpperCase().contains('ADMIN') == true ||
      permissions.contains('ALL') ||
      permissions.contains('CUSTOMERS:VIEW_ALL') ||
      permissions.contains('CRM:ALL') ||
      roles.contains('SUPER_ADMIN') ||
      roles.contains('ROLE_ADMIN');

  bool get isProjectManager =>
      isAdmin || roles.contains('ROLE_PROJECT_MGR');

  bool canAccessModule(String moduleKey) {
    if (isAdmin) return true;
    // Task Manager is assigned by default to every user
    if (moduleKey == 'TASKS') return true;
    final nonDefaultModules = assignedModules.where((m) => m != 'TASKS').toList();
    if (nonDefaultModules.isNotEmpty) {
      return assignedModules.contains(moduleKey);
    }
    // Fallback to role-based permission checks if no explicit modules assigned
    switch (moduleKey) {
      case 'SALES_MARKETING':
        return canView('CRM') || canView('CUSTOMERS') || canView('SALES');
      case 'B2B_TRADING':
        return canView('CRM') || canView('SALES');
      case 'PRODUCTION':
      case 'PANEL_MANUFACTURING':
      case 'QUALITY_CONTROL':
      case 'RESEARCH_DEVELOPMENT':
      case 'PRODUCT_DEVELOPMENT':
      case 'BOOSTER_PUMP':
      case 'STP_PANEL':
      case 'HYPN_PANEL':
      case 'WTP_PANEL':
      case 'DEWATERING_PANEL':
      case 'FIRE_FIGHTING_PANEL':
      case 'VFD_PANEL':
      case 'MCC_PCC_PANEL':
      case 'WATER_METER':
      case 'BMS':
      case 'NPD':
        return canView('PRODUCTION');
      case 'PROJECTS':
        return canView('PROJECTS');
      case 'TASKS':
        return canView('TASKS');
      case 'ACCOUNTS':
        return canView('ACCOUNTS');
      case 'HR':
        return canView('HR') || canView('STAFF');
      case 'ATTENDANCE':
        return canView('ATTENDANCE') || canView('HR');
      case 'PURCHASE':
        return canView('PURCHASE');
      case 'INVENTORY':
      case 'ASSET_MANAGEMENT':
        return canView('INVENTORY');
      case 'MAINTENANCE':
        return canView('TASKS') || canView('PRODUCTION');
      case 'ADMINISTRATION':
        return isAdmin;
      default:
        return true;
    }
  }

  String getPrimaryModuleRoute() {
    if (!isAdmin &&
        assignedModules.where((m) => m != 'TASKS').isEmpty) {
      return '/tasks';
    }
    if (targetRoute != null && targetRoute!.isNotEmpty) return targetRoute!;
    if (assignedModules.isEmpty) return '/tasks';
    final primary = assignedModules.first;
    switch (primary) {
      case 'SALES_MARKETING':
        return '/sales-marketing';
      case 'B2B_TRADING':
        return '/crm/enquiries';
      case 'PRODUCTION':
        return '/production';
      case 'PANEL_MANUFACTURING':
        return '/production/new';
      case 'QUALITY_CONTROL':
        return '/production/management';
      case 'PROJECTS':
        return '/projects';
      case 'TASKS':
        return '/tasks';
      case 'ACCOUNTS':
        return '/accounts';
      case 'HR':
        return '/hr';
      case 'ATTENDANCE':
        return '/attendance';
      case 'PURCHASE':
        return '/purchase/orders';
      case 'INVENTORY':
        return '/inventory';
      case 'MAINTENANCE':
        return '/my-work';
      case 'BOOSTER_PUMP':
        return '/production/booster-pump-calculator';
      case 'STP_PANEL':
      case 'HYPN_PANEL':
      case 'WTP_PANEL':
      case 'DEWATERING_PANEL':
      case 'FIRE_FIGHTING_PANEL':
      case 'VFD_PANEL':
      case 'MCC_PCC_PANEL':
        return '/production/specs';
      case 'PRODUCT_DEVELOPMENT':
      case 'RESEARCH_DEVELOPMENT':
      case 'NPD':
      case 'WATER_METER':
      case 'BMS':
        return '/products';
      case 'ASSET_MANAGEMENT':
        return '/inventory?view=assets';
      case 'ADMINISTRATION':
        return '/admin';
      default:
        return '/dashboard';
    }
  }

  bool hasPermission(String module, String action) {
    if (isAdmin) return true;
    final act = action.toUpperCase();
    final mod = module.toUpperCase();
    // Task Manager is assigned by default to every user
    if ((mod == 'TASKS' || mod == 'MY_WORK') && act != 'DELETE') {
      return true;
    }
    final nonDefaultModules = assignedModules.where((m) => m != 'TASKS').toList();
    if (nonDefaultModules.isNotEmpty) {
      if (mod == 'CRM' || mod == 'CUSTOMERS' || mod == 'SALES' || mod == 'LEADS' || mod == 'QUOTATIONS') {
        if (assignedModules.contains('SALES_MARKETING') || assignedModules.contains('B2B_TRADING')) {
          if (act != 'DELETE' || permissions.contains('$module:$action')) return true;
        } else {
          return false;
        }
      } else if (mod == 'PRODUCTION' || mod == 'PANELS' || mod == 'QC' || mod == 'BOM') {
        if (assignedModules.contains('PRODUCTION') ||
            assignedModules.contains('PANEL_MANUFACTURING') ||
            assignedModules.contains('QUALITY_CONTROL') ||
            assignedModules.contains('RESEARCH_DEVELOPMENT')) {
          if (act != 'DELETE' || permissions.contains('$module:$action')) return true;
        } else {
          return false;
        }
      } else if (mod == 'HR' || mod == 'STAFF' || mod == 'PAYROLL') {
        if (assignedModules.contains('HR')) {
          if (act != 'DELETE' || permissions.contains('$module:$action')) return true;
        } else {
          return false;
        }
      } else if (mod == 'ATTENDANCE') {
        if (assignedModules.contains('ATTENDANCE') || assignedModules.contains('HR')) {
          if (act != 'DELETE' || permissions.contains('$module:$action')) return true;
        } else {
          return false;
        }
      } else if (mod == 'ACCOUNTS' || mod == 'FINANCE' || mod == 'INVOICES' || mod == 'PAYMENTS') {
        if (assignedModules.contains('ACCOUNTS')) {
          if (act != 'DELETE' || permissions.contains('$module:$action')) return true;
        } else {
          return false;
        }
      } else if (mod == 'PURCHASE') {
        if (assignedModules.contains('PURCHASE')) {
          if (act != 'DELETE' || permissions.contains('$module:$action')) return true;
        } else {
          return false;
        }
      } else if (mod == 'INVENTORY' || mod == 'STORES' || mod == 'WAREHOUSE') {
        if (assignedModules.contains('INVENTORY') || assignedModules.contains('ASSET_MANAGEMENT')) {
          if (act != 'DELETE' || permissions.contains('$module:$action')) return true;
        } else {
          return false;
        }
      } else if (mod == 'PROJECTS') {
        if (assignedModules.contains('PROJECTS')) {
          if (act != 'DELETE' || permissions.contains('$module:$action')) return true;
        } else {
          return false;
        }
      } else if (mod == 'TASKS' || mod == 'MY_WORK') {
        if (act != 'DELETE' || permissions.contains('$module:$action')) return true;
      } else if (mod == 'ADMIN' || mod == 'SETTINGS') {
        if (assignedModules.contains('ADMINISTRATION')) {
          return true;
        } else {
          return false;
        }
      }
    }
    return permissions.contains('$module:$action');
  }

  bool canView(String module) => hasPermission(module, 'VIEW');
  bool canCreate(String module) => hasPermission(module, 'CREATE');
  bool canEdit(String module) => hasPermission(module, 'EDIT');
  bool canDelete(String module) => hasPermission(module, 'DELETE');
  bool canApprove(String module) => hasPermission(module, 'APPROVE');
  bool canAssign(String module) => hasPermission(module, 'ASSIGN');
  bool canReview(String module) => hasPermission(module, 'REVIEW');
  bool canExport(String module) => hasPermission(module, 'EXPORT');
}

// ─── Auth State ─────────────────────────────────────────────────────────────

class AuthState {
  final AuthUser? user;
  final bool isLoading;
  final String? error;

  const AuthState({this.user, this.isLoading = false, this.error});

  bool get isAuthenticated => user != null;

  AuthState copyWith({AuthUser? user, bool? isLoading, String? error}) {
    return AuthState(
      user: user ?? this.user,
      isLoading: isLoading ?? this.isLoading,
      error: error,
    );
  }
}

// ─── Auth Notifier ───────────────────────────────────────────────────────────

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(const AuthState()) {
    _restoreSession();
  }

  Future<void> _restoreSession() async {
    try {
      final token = await AppStorage.read(AppConstants.accessTokenKey);
      final profile = await AppStorage.read(AppConstants.userProfileKey);
      if (token != null && token.trim().isNotEmpty && profile != null && profile.trim().isNotEmpty) {
        try {
          final json = jsonDecode(profile) as Map<String, dynamic>;
          state = AuthState(user: AuthUser.fromJson(json));
        } catch (_) {
          await logout();
        }
      } else {
        await logout();
      }
    } catch (_) {
      state = const AuthState();
    }
  }

  Future<void> setUser(AuthUser user, String accessToken, String refreshToken) async {
    await AppStorage.write(AppConstants.accessTokenKey, accessToken);
    await AppStorage.write(AppConstants.refreshTokenKey, refreshToken);
    await AppStorage.write(
        AppConstants.userProfileKey, jsonEncode(user.toJson()));
    state = AuthState(user: user);
  }

  Future<void> logout([String? sessionId]) async {
    final token = await AppStorage.read(AppConstants.accessTokenKey);
    if (token != null) {
      try {
        final dio = Dio(BaseOptions(
          baseUrl: AppConstants.baseUrl,
          connectTimeout: const Duration(seconds: 4),
          receiveTimeout: const Duration(seconds: 4),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        ));
        await dio.post('/auth/logout', data: {
          if (sessionId != null) 'sessionId': sessionId,
        });
      } catch (_) {}
    }
    await AppStorage.deleteAll();
    state = const AuthState();
  }

  /// Records 30-minute user inactivity auto-logout with the backend.
  /// Enforces the 10-count limit and returns server response { idleLogoutCount, isIdleLocked, maxLimit, message }.
  Future<Map<String, dynamic>?> recordIdleLogout([String? sessionId]) async {
    final token = await AppStorage.read(AppConstants.accessTokenKey);
    Map<String, dynamic>? result;
    if (token != null) {
      try {
        final dio = Dio(BaseOptions(
          baseUrl: AppConstants.baseUrl,
          connectTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
        ));
        final resp = await dio.post('/auth/idle-logout', data: {
          if (sessionId != null) 'sessionId': sessionId,
        });
        if (resp.data is Map<String, dynamic>) {
          result = resp.data as Map<String, dynamic>;
        }
      } catch (e) {
        // Fallback if network issue
      }
    }
    await AppStorage.deleteAll();
    state = const AuthState();
    return result;
  }

  void setLoading(bool loading) {
    state = state.copyWith(isLoading: loading);
  }

  void setError(String? error) {
    state = state.copyWith(error: error, isLoading: false);
  }
}

// ─── Providers ───────────────────────────────────────────────────────────────

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier();
});

final currentUserProvider = Provider<AuthUser?>((ref) {
  return ref.watch(authProvider).user;
});
