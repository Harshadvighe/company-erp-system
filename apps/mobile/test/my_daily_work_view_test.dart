import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';
import 'package:saark_erp_mobile/features/tasks/presentation/widgets/my_daily_work_view.dart';

class _FakeTasksRepository extends TasksRepository {
  _FakeTasksRepository({this.canViewAll = true}) : super(Dio());

  final bool canViewAll;
  int submitCallCount = 0;
  int exportExcelCallCount = 0;
  String? lastSubmittedWorkDate;
  String? lastTodayWork;
  String? lastNextDayPlan;

  @override
  Future<String> exportDailyWorkExcel({
    String? from,
    String? to,
    String scope = 'mine',
    bool alertOnly = false,
    String? search,
    String? department,
    String? statusFilter,
  }) async {
    exportExcelCallCount++;
    return '<html><body><table><tr><th>Date</th><th>Day</th><th>Work Update</th></tr><tr><td>2026-12-13</td><td>Sunday (Official Holiday)</td><td>Official Holiday (Sunday)</td></tr></table></body></html>';
  }

  @override
  Future<Map<String, dynamic>> getDailyWorkStatus() async {
    return {
      'todayDate': '2026-12-14',
      'yesterdayDate': '2026-12-13',
      'localHour': 17,
      'localMinute': 56,
      'isAlarmWindow': true,
      'isAfterSixPm': false,
      'minutesUntilCutoff': 4,
      'todaySubmitted': false,
      'yesterdaySubmitted': false,
      'needsReminder': true,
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
      'from': '2026-12-08',
      'to': '2026-12-14',
      'scope': scope,
      'canViewAll': canViewAll,
      'departments': ['Executive / Leadership', 'R&D / Engineering'],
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
          'workDate': '2026-12-14',
          'dayName': 'Monday',
          'isSunday': false,
          'userId': 'user-other',
          'employeeName': 'Saark Admin',
          'employeeCode': 'EMP000',
          'departmentName': 'Executive / Leadership',
          'shiftName': 'Day Shift',
          'workCategory': 'Engineering',
          'hoursWorked': 8.0,
          'todayWork': 'Verified PLC panel wiring',
          'nextDayPlan': 'Dispatch gate pass',
          'blockers': 'Pending relay delivery',
          'attachments': [],
          'attachmentCount': 0,
          'status': 'ON_TIME',
          'hasAlert': false,
          'alertMessage': null,
          'supervisorStatus': 'PENDING_REVIEW',
        },
        {
          'id': null,
          'workDate': '2026-12-13',
          'dayName': 'Sunday',
          'isSunday': true,
          'isHoliday': true,
          'userId': 'user-1',
          'employeeName': 'Sneha More',
          'employeeCode': 'EMP004',
          'departmentName': 'R&D / Engineering',
          'shiftName': 'Official Holiday',
          'workCategory': 'Sunday Off',
          'hoursWorked': 0,
          'todayWork': 'Official Holiday (Sunday)',
          'nextDayPlan': 'Official Holiday',
          'blockers': null,
          'attachments': [],
          'attachmentCount': 0,
          'status': 'HOLIDAY',
          'hasAlert': false,
          'alertMessage': 'Official Holiday (Sunday)',
          'supervisorStatus': 'NONE',
        },
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> submitDailyWork({
    String? workDate,
    String shiftName = 'General',
    String workCategory = 'Operations',
    double hoursWorked = 8.0,
    required String todayWork,
    required String nextDayPlan,
    String? blockers,
    List<Map<String, dynamic>> attachments = const [],
  }) async {
    submitCallCount++;
    lastSubmittedWorkDate = workDate;
    lastTodayWork = todayWork;
    lastNextDayPlan = nextDayPlan;
    return {
      'id': 'log-new',
      'workDate': workDate ?? '2026-12-14',
      'shiftName': shiftName,
      'workCategory': workCategory,
      'hoursWorked': hoursWorked,
      'todayWork': todayWork,
      'nextDayPlan': nextDayPlan,
      'blockers': blockers,
      'status': 'ON_TIME',
      'hasAlert': false,
      'supervisorStatus': 'PENDING_REVIEW',
      'attachments': attachments,
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  Widget buildSubject({
    required _FakeTasksRepository repo,
    required DateTime Function() clock,
    AuthUser? user = const AuthUser(
      id: 'user-1',
      username: 'Saarkadmin',
      email: 'saarkadmin@saark.in',
      fullName: 'Saark Admin',
      roles: ['ROLE_ADMIN'],
      permissions: ['TASKS:VIEW', 'TASKS:APPROVE'],
    ),
  }) {
    return ProviderScope(
      overrides: [
        tasksRepositoryProvider.overrideWithValue(repo),
        currentUserProvider.overrideWithValue(user),
      ],
      child: MaterialApp(
        home: Scaffold(
          body: MyDailyWorkView(clock: clock),
        ),
      ),
    );
  }

  testWidgets(
      'MyDailyWorkView shows Marathi reels popup between 5:55 and 5:58 PM on submit',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = _FakeTasksRepository();
    await tester.pumpWidget(
      buildSubject(
        repo: repo,
        clock: () => DateTime(2026, 12, 14, 17, 56),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Today Status'), findsOneWidget);
    expect(find.text('Submitted'), findsOneWidget);
    expect(find.text('On Time (50%)'), findsOneWidget);
    expect(find.text('Hours Logged'), findsOneWidget);
    expect(find.text('ON TIME'), findsOneWidget);
    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('Import My Tasks'), findsOneWidget);
    expect(find.text('Daily Work Update'), findsOneWidget);
    expect(find.text('Daily Work Report'), findsOneWidget);

    // Fill work & next day plan
    await tester.enterText(
      find.byType(TextField).at(0),
      'Completed switchgear assembly inspection',
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      'Test panel load bank tomorrow',
    );

    // Tap Submit Daily Work at 17:56 -> should open Marathi popup
    await tester.tap(find.text('Submit Daily Work'));
    await tester.pumpAndSettle();

    expect(
      find.text('खरं सांगा, आज किती रील्स पाहिल्या? 😄'),
      findsOneWidget,
    );
    expect(repo.submitCallCount, 0);

    expect(find.text('Previous Day (2026-12-13) log pending'), findsNothing);
    expect(find.text('Fill 13 Dec'), findsNothing);
    expect(find.text('Previous Day'), findsOneWidget);

    // Confirm submit inside dialog -> invokes submitDailyWork
    await tester.tap(find.text('Submit Daily Work').last);
    await tester.pumpAndSettle();

    expect(repo.submitCallCount, 1);
    expect(repo.lastSubmittedWorkDate, '2026-12-14');
    expect(repo.lastTodayWork, 'Completed switchgear assembly inspection');
    expect(repo.lastNextDayPlan, 'Test panel load bank tomorrow');
  });

  testWidgets(
      'MyDailyWorkView submits directly without Marathi popup outside 5:55-5:58 PM',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = _FakeTasksRepository();
    await tester.pumpWidget(
      buildSubject(
        repo: repo,
        clock: () => DateTime(2026, 12, 14, 17, 50),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).at(0),
      'Wired control relays',
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      'Complete QC checklist',
    );

    await tester.tap(find.text('Submit Daily Work'));
    await tester.pumpAndSettle();

    expect(
      find.text('खरं सांगा, आज किती रील्स पाहिल्या? 😄'),
      findsNothing,
    );
    expect(repo.submitCallCount, 1);
    expect(repo.lastTodayWork, 'Wired control relays');

    await tester.tap(find.text('Export Excel'));
    await tester.pumpAndSettle();
    expect(repo.exportExcelCallCount, 1);
  });

  testWidgets(
      'MyDailyWorkView enforces RBAC & unauthenticated UI states cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final repo = _FakeTasksRepository(canViewAll: false);
    await tester.pumpWidget(
      buildSubject(
        repo: repo,
        clock: () => DateTime(2026, 12, 14, 17, 50),
        user: const AuthUser(
          id: 'user-1',
          username: 'sneha.eng',
          email: 'sneha@saark.in',
          fullName: 'Sneha More',
          roles: ['ROLE_EMPLOYEE'],
          permissions: ['TASKS:VIEW', 'TASKS:CREATE'],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('SUNDAY HOLIDAY'), findsOneWidget);
    expect(find.text('Official Holiday (Sunday)'), findsOneWidget);
    expect(find.text('Export Excel'), findsOneWidget);
    // Standard employee must NOT see All Employees toggle, Delete, or Admin review buttons
    expect(find.text('All Employees'), findsNothing);
    expect(find.byIcon(Icons.delete_outline_rounded), findsNothing);
    expect(find.byTooltip('Approve entry'), findsNothing);
    expect(find.byTooltip('Flag entry with remarks'), findsNothing);

    // Non-admin manager (e.g. Project Manager with TASKS:APPROVE) must ALSO be restricted to own work only
    await tester.pumpWidget(
      buildSubject(
        repo: _FakeTasksRepository(canViewAll: false),
        clock: () => DateTime(2026, 12, 14, 17, 50),
        user: const AuthUser(
          id: 'user-pm',
          username: 'rahul.pm',
          email: 'pm@saark.in',
          fullName: 'Rahul Patil',
          roles: ['ROLE_PROJECT_MGR'],
          permissions: ['TASKS:VIEW', 'TASKS:CREATE', 'TASKS:APPROVE'],
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('All Employees'), findsNothing);
    expect(find.byTooltip('Approve entry'), findsNothing);
    expect(find.byTooltip('Flag entry with remarks'), findsNothing);

    // Unauthenticated user sees explicit auth gate message
    await tester.pumpWidget(
      buildSubject(
        repo: repo,
        clock: () => DateTime(2026, 12, 14, 17, 50),
        user: null,
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Sign in required'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Sign in to your SAARK ERP account'),
      findsOneWidget,
    );
  });

  testWidgets(
      'MyDailyWorkView renders with zero overflow across tablet and mobile sizes',
      (tester) async {
    for (final size in [const Size(820, 900), const Size(390, 844)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final repo = _FakeTasksRepository(canViewAll: true);
      await tester.pumpWidget(
        buildSubject(
          repo: repo,
          clock: () => DateTime(2026, 12, 14, 17, 50),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'Overflow detected at viewport $size');
    }
  });
}
