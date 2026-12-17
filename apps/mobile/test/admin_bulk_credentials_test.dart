import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saark_erp_mobile/features/admin/data/admin_repository.dart';
import 'package:saark_erp_mobile/features/admin/presentation/pages/admin_dashboard_page.dart';
import 'package:saark_erp_mobile/features/hr/models/hr_models.dart';

class _FakeAdminBulkRepo extends AdminRepository {
  _FakeAdminBulkRepo() : super(Dio());

  int sendAllCalls = 0;
  bool? lastResetPasswords;

  @override
  Future<List<DepartmentItem>> getDepartments() async => [
        DepartmentItem(id: 'd1', name: 'Production', code: 'PROD'),
      ];

  @override
  Future<List<RoleItem>> getRoles() async => [
        RoleItem(id: 'r1', name: 'Employee', code: 'ROLE_EMPLOYEE'),
      ];

  @override
  Future<List<Employee>> getEmployeeRequests({
    String? departmentId,
    String? status,
    String? search,
  }) async =>
      [];

  @override
  Future<List<AdminUserItem>> getUsers({
    String? search,
    String? departmentId,
  }) async =>
      [
        AdminUserItem(
          id: 'u1',
          username: 'rohit.prod',
          email: 'rohit@saark.in',
          fullName: 'Rohit Shinde',
          departmentName: 'Production',
          roles: ['Employee'],
          status: 'ACTIVE',
          faceVerificationEnabled: false,
          faceVerificationStatus: 'DISABLED',
          failedFaceAttempts: 0,
          createdAt: DateTime(2026, 12, 1),
        ),
      ];

  @override
  Future<List<AuditLogItem>> getAuditLogs({
    String? module,
    String? action,
    String? search,
    int limit = 50,
  }) async =>
      [];

  @override
  Future<Map<String, dynamic>> sendAllEmployeesCredentials({
    bool resetPasswords = false,
    List<String>? userIds,
  }) async {
    sendAllCalls++;
    lastResetPasswords = resetPasswords;
    return {
      'success': true,
      'isSmtpLive': false,
      'sentCount': 1,
      'failedCount': 0,
      'notice': 'Logged 1 credential email in Audit Mail Logger.',
      'results': [
        {
          'userId': 'u1',
          'username': 'rohit.prod',
          'fullName': 'Rohit Shinde',
          'email': 'rohit@saark.in',
          'status': 'SENT',
        },
      ],
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets(
      'AdminDashboardPage Send All Credentials dialog keeps existing passwords by default and dispatches',
      (tester) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = _FakeAdminBulkRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          adminRepositoryProvider.overrideWithValue(repo),
        ],
        child: const MaterialApp(
          home: AdminDashboardPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Switch to System Users & Roles tab
    final usersTab = find.textContaining('System Users');
    if (usersTab.evaluate().isNotEmpty) {
      await tester.tap(usersTab.first);
      await tester.pumpAndSettle();
    }

    expect(find.text('Send All Credentials'), findsOneWidget);
    await tester.tap(find.text('Send All Credentials'));
    await tester.pumpAndSettle();

    expect(find.text('Send Login Credentials to All Employees'), findsOneWidget);
    await tester.tap(find.text('Send Credentials Now'));
    await tester.pumpAndSettle();

    expect(repo.sendAllCalls, 1);
    expect(repo.lastResetPasswords, false);
    expect(find.text('Rohit Shinde (@rohit.prod) → rohit@saark.in'),
        findsOneWidget);
  });
}
