import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/features/authentication/presentation/pages/login_page.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';
import 'package:saark_erp_mobile/features/tasks/presentation/pages/tasks_list_page.dart';

class _MobileFakeTasksRepository extends TasksRepository {
  _MobileFakeTasksRepository() : super(Dio());

  @override
  Future<Map<String, dynamic>> getFormOptions() async {
    return {
      'currentUser': {
        'id': 'staff-admin',
        'fullName': 'Saark Admin',
        'username': 'Saarkadmin',
        'employeeId': 'EMP000',
        'designation': 'Managing Director',
      },
      'staffList': [
        {
          'id': 'staff-1',
          'userId': 'user-1',
          'username': 'rahul.pm',
          'fullName': 'Rahul Patil',
          'employeeId': 'EMP001',
          'designation': 'Project Manager',
          'departmentId': 'dept-1',
          'department': {'id': 'dept-1', 'name': 'Engineering & R&D'},
          'verified': true,
        },
        {
          'id': 'staff-2',
          'userId': 'user-2',
          'username': 'sneha.eng',
          'fullName': 'Sneha More',
          'employeeId': 'EMP002',
          'designation': 'Automation Engineer',
          'departmentId': 'dept-2',
          'department': {'id': 'dept-2', 'name': 'Production Floor'},
          'verified': true,
        },
      ],
      'projects': [
        {
          'id': 'proj-1',
          'projectNumber': 'PRJ-2026-01',
          'name': 'VFD & PLC Automation Panel (Water Treatment Plant)',
          'milestones': [
            {'id': 'ms-1', 'title': 'FAT & Panel Wiring'},
          ],
        },
      ],
      'departments': [
        {'id': 'dept-1', 'name': 'Engineering & R&D'},
        {'id': 'dept-2', 'name': 'Production Floor'},
      ],
      'teams': [
        {'id': 'team-1', 'name': 'PLC Assembly Team'},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> getDailyWorkStatus() async {
    return {
      'todayDate': '2026-12-15',
      'yesterdayDate': '2026-12-14',
      'localHour': 10,
      'localMinute': 30,
      'isAlarmWindow': false,
      'isAfterSixPm': false,
      'minutesUntilCutoff': 450,
      'todaySubmitted': false,
      'yesterdaySubmitted': false,
      'needsReminder': false,
      'yesterdayNeedsBackfill': true,
      'todayLog': null,
      'yesterdayLog': null,
    };
  }

  @override
  Future<Map<String, dynamic>> getDailyWorkReport({
    String? from,
    String? to,
    String scope = 'mine',
    bool alertOnly = false,
    String? search,
    String? department,
    String? statusFilter,
  }) async {
    return {
      'from': '2026-12-09',
      'to': '2026-12-15',
      'scope': scope,
      'canViewAll': true,
      'departments': ['Engineering & R&D', 'Production Floor'],
      'summary': {
        'totalRows': 2,
        'totalSubmitted': 1,
        'onTimeCount': 1,
        'lateCount': 0,
        'missedCount': 1,
        'alertCount': 1,
        'totalHours': 8.0,
        'approvedCount': 0,
        'complianceRate': 50,
      },
      'rows': [
        {
          'id': 'log-1',
          'workDate': '2026-12-15',
          'userId': 'user-1',
          'employeeName': 'Rahul Patil',
          'employeeCode': 'EMP001',
          'departmentName': 'Engineering & R&D',
          'shiftName': 'Day Shift',
          'workCategory': 'Engineering',
          'hoursWorked': 8.0,
          'todayWork': 'Verified VFD & PLC safety interlocks on Panel #2.',
          'nextDayPlan': 'Complete FAT test checklist & issue dispatch note.',
          'blockers': null,
          'attachments': [],
          'attachmentCount': 0,
          'status': 'ON_TIME',
          'hasAlert': false,
          'alertMessage': null,
          'supervisorStatus': 'PENDING_REVIEW',
        },
        {
          'id': null,
          'workDate': '2026-12-14',
          'userId': 'user-2',
          'employeeName': 'Sneha More',
          'employeeCode': 'EMP002',
          'departmentName': 'Production Floor',
          'shiftName': '-',
          'workCategory': '-',
          'hoursWorked': 0,
          'todayWork': '',
          'nextDayPlan': '',
          'blockers': null,
          'attachments': [],
          'attachmentCount': 0,
          'status': 'MISSED',
          'hasAlert': true,
          'alertMessage': 'ALERT: Work update missed before 6:00 PM',
          'supervisorStatus': 'NONE',
        },
      ],
    };
  }
}

List<TaskItem> _sampleTasks() {
  final now = DateTime(2026, 12, 15);
  return [
    TaskItem(
      id: 't-1',
      taskNumber: 'TSK-2026-001',
      title: 'Validate I/O Wiring Schematic with Schneider PLC',
      description:
          'Review terminal block assignments, 24V DC auxiliary loops, and safety interlocks.',
      projectId: 'proj-1',
      projectName: 'VFD & PLC Automation Panel (Water Treatment Plant)',
      assigneeName: 'Rahul Patil',
      assigneeStaffId: 'staff-1',
      assignedByStaffId: 'staff-admin',
      assignerName: 'Saark Admin',
      priority: 'HIGH',
      status: 'IN_PROGRESS',
      dueDate: DateTime(2026, 8, 5),
      estimatedHours: 6.0,
      actualHours: 2.5,
      progress: 45,
      createdAt: now,
    ),
    TaskItem(
      id: 't-2',
      taskNumber: 'TSK-2026-002',
      title: 'Expedite 45kW ABB VFD Drive Inward & QC Check',
      description:
          'Follow up with authorized distributor for express dispatch and gate pass.',
      projectId: 'proj-1',
      projectName: 'VFD & PLC Automation Panel (Water Treatment Plant)',
      assigneeName: 'Sneha More',
      assigneeStaffId: 'staff-2',
      assignedByStaffId: 'staff-admin',
      assignerName: 'Saark Admin',
      priority: 'CRITICAL',
      status: 'REVIEW',
      dueDate: DateTime(2026, 12, 20),
      estimatedHours: 4.0,
      actualHours: 4.0,
      progress: 100,
      createdAt: now,
    ),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;

  const adminUser = AuthUser(
    id: 'user-admin',
    username: 'Saarkadmin',
    email: 'admin@saark.com',
    fullName: 'Saark Admin',
    designation: 'Managing Director',
    department: 'Executive / Leadership',
    staffId: 'staff-admin',
    employeeId: 'EMP000',
    roles: ['ROLE_ADMIN'],
    permissions: ['*'],
  );

  for (final size in const [Size(390, 844), Size(360, 780)]) {
    final label = '${size.width.toInt()}x${size.height.toInt()}';

    testWidgets('Mobile LoginPage renders without overflow on $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(home: LoginPage()),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));

      expect(tester.takeException(), isNull);
      expect(find.text('Sign in'), findsOneWidget);
      expect(find.text('ACCOUNT SECURITY LOCKOUT'), findsNothing);
    });

    testWidgets(
        'Mobile TasksListPage, New Task dialog, Kanban & MyDailyWork render without overflow on $label',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = _MobileFakeTasksRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(adminUser),
            tasksRepositoryProvider.overrideWithValue(repo),
            allTasksProvider.overrideWith((ref, _) async => _sampleTasks()),
          ],
          child: const MaterialApp(
            home: TasksListPage(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 250));

      // 1. Check Table & List View on mobile
      expect(find.text('Task Manager'), findsOneWidget);
      expect(find.textContaining('TSK-2026-001'), findsOneWidget);

      await tester.tap(find.text('List'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('TSK-2026-001'), findsOneWidget);

      // 2. Open + New Task industrial form on mobile
      final newTaskFinder = find.text('New Task');
      final newBtn = newTaskFinder.evaluate().isNotEmpty
          ? newTaskFinder
          : find.text('New');
      await tester.tap(newBtn.first);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Create Industrial Task'), findsOneWidget);
      expect(find.text('Save as Draft'), findsOneWidget);
      expect(find.text('Create Task'), findsOneWidget);
      await tester.ensureVisible(find.text('Assign To'));
      expect(find.text('Department'), findsOneWidget);
      expect(find.text('Project / Milestone'), findsNothing);
      expect(find.text('Project & Industrial Details'), findsNothing);
      expect(find.text('Work Location'), findsNothing);
      expect(find.text('Task Category'), findsOneWidget);
      expect(find.text('Task Owner'), findsNothing);
      expect(find.text('Supporting Team Members (Optional)'), findsNothing);

      const assigneePrompt = 'Select company employee or leave unassigned';
      await tester.ensureVisible(find.text(assigneePrompt));
      await tester.tap(find.text(assigneePrompt));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Select Company Employee'), findsOneWidget);
      expect(find.text('Rahul Patil'), findsOneWidget);
      expect(find.text('Sneha More'), findsOneWidget);
      await tester.tap(find.text('Rahul Patil'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.textContaining('Rahul Patil'), findsOneWidget);
      expect(find.text('Development'), findsOneWidget);

      await tester.ensureVisible(find.text('Create Task'));
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Cancel'));
      await tester.pump(const Duration(milliseconds: 300));

      // 3. Switch to Kanban View on mobile
      await tester.tap(find.text('Kanban'));
      await tester.pump(const Duration(milliseconds: 250));

      // 4. Switch to My Daily Work on mobile
      await tester.tap(find.text('My Daily Work'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Daily Work Update'), findsOneWidget);
      expect(find.text('Daily Work Report'), findsOneWidget);
      expect(find.text('All Employees'), findsOneWidget);

      await tester.tap(find.text('Previous Day'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.text('All Employees'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('All Employees'));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.ensureVisible(find.textContaining('Rahul Patil'));
      await tester.pump(const Duration(milliseconds: 200));
    });
  }
}
