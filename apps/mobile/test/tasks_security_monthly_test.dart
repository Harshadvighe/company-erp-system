import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';
import 'package:saark_erp_mobile/features/tasks/presentation/pages/tasks_list_page.dart';

class _SecurityMonthlyFakeRepo extends TasksRepository {
  _SecurityMonthlyFakeRepo() : super(Dio());

  int monthlyExportCount = 0;
  String? lastExportedMonth;

  @override
  Future<String> exportMonthlyTasksExcel({
    required String month,
    String? departmentName,
    String? status,
    String? priority,
    String? assigneeStaffId,
    String? search,
  }) async {
    monthlyExportCount++;
    lastExportedMonth = month;
    return '<html><body><table><tr><th>Task ID</th></tr><tr><td>TSK-2026-001</td></tr></table></body></html>';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  final sampleTasks = [
    TaskItem(
      id: 't-received',
      taskNumber: 'TSK-2026-101',
      title: 'Received Assembly Task',
      assigneeStaffId: 'staff-emp',
      assigneeName: 'Employee User',
      assignedByStaffId: 'staff-admin',
      assignerName: 'Saark Admin',
      priority: 'HIGH',
      status: 'IN_PROGRESS',
      estimatedHours: 4,
      actualHours: 1,
      progress: 25,
      createdAt: DateTime(2026, 12, 10),
    ),
    TaskItem(
      id: 't-sent',
      taskNumber: 'TSK-2026-102',
      title: 'Sent Wiring Inspection',
      assigneeStaffId: 'staff-other',
      assigneeName: 'Other User',
      assignedByStaffId: 'staff-emp',
      createdByStaffId: 'staff-emp',
      assignerName: 'Employee User',
      priority: 'MEDIUM',
      status: 'ASSIGNED',
      estimatedHours: 6,
      actualHours: 0,
      progress: 0,
      createdAt: DateTime(2026, 12, 11),
    ),
    TaskItem(
      id: 't-blocker',
      taskNumber: 'TSK-2026-103',
      title: 'Blocked PLC Relay Test',
      assigneeStaffId: 'staff-other',
      assigneeName: 'Other User',
      assignedByStaffId: 'staff-admin',
      assignerName: 'Saark Admin',
      blockerStaffIds: const ['staff-emp'],
      blockers: const [
        {'id': 'staff-emp', 'fullName': 'Employee User'},
      ],
      priority: 'CRITICAL',
      status: 'PENDING',
      estimatedHours: 8,
      actualHours: 2,
      progress: 40,
      createdAt: DateTime(2026, 12, 12),
    ),
  ];

  Widget buildPage({
    required _SecurityMonthlyFakeRepo repo,
    required AuthUser user,
  }) {
    return ProviderScope(
      overrides: [
        tasksRepositoryProvider.overrideWithValue(repo),
        currentUserProvider.overrideWithValue(user),
        allTasksProvider(null).overrideWith((ref) async => sampleTasks),
      ],
      child: const MaterialApp(
        home: TasksListPage(),
      ),
    );
  }

  testWidgets('Admin sees Monthly Excel export button and downloads report',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = _SecurityMonthlyFakeRepo();
    const adminUser = AuthUser(
      id: 'u-admin',
      username: 'Saarkadmin',
      email: 'saarkadmin@saark.in',
      fullName: 'Saark Admin',
      staffId: 'staff-admin',
      roles: ['ROLE_ADMIN'],
      permissions: ['TASKS:VIEW', 'TASKS:CREATE', 'TASKS:EDIT'],
    );

    await tester.pumpWidget(buildPage(repo: repo, user: adminUser));
    await tester.pumpAndSettle();

    expect(find.text('Monthly Excel'), findsOneWidget);
    expect(find.text('All Employees'), findsOneWidget);

    await tester.tap(find.text('More Filters'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Admin All-Employee View'), findsOneWidget);

    await tester.tap(find.text('Monthly Excel'));
    await tester.pumpAndSettle();

    expect(find.text('Export Monthly Task Report'), findsOneWidget);
    await tester.tap(find.text('Export Excel (.xls)'));
    await tester.pumpAndSettle();

    expect(repo.monthlyExportCount, 1);
    expect(repo.lastExportedMonth, isNotEmpty);
  });

  testWidgets(
      'Non-admin employee sees secured scope without Monthly Excel and can filter Blocker tasks',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = _SecurityMonthlyFakeRepo();
    const empUser = AuthUser(
      id: 'u-emp',
      username: 'employee.user',
      email: 'emp@saark.in',
      fullName: 'Employee User',
      staffId: 'staff-emp',
      roles: ['ROLE_EMPLOYEE'],
      permissions: ['TASKS:VIEW', 'TASKS:CREATE'],
    );

    await tester.pumpWidget(buildPage(repo: repo, user: empUser));
    await tester.pumpAndSettle();

    expect(find.text('Monthly Excel'), findsNothing);
    expect(find.text('All My Scope'), findsOneWidget);

    await tester.tap(find.text('More Filters'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Secured: Received, Sent & Blocker Only'),
      findsOneWidget,
    );

    await tester.tap(find.text('All My Scope').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Blocker (Locked on Me)'));
    await tester.pumpAndSettle();

    expect(find.text('Blocked PLC Relay Test'), findsOneWidget);
    expect(find.text('Received Assembly Task'), findsNothing);
  });
}
