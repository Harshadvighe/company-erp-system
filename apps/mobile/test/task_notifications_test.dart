import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/core/notifications/notifications_dialog.dart';
import 'package:saark_erp_mobile/core/notifications/notifications_provider.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';
import 'package:saark_erp_mobile/features/tasks/presentation/pages/tasks_list_page.dart';

class _DragDropFakeTasksRepository extends TasksRepository {
  _DragDropFakeTasksRepository() : super(Dio());

  final List<Map<String, dynamic>> updateCalls = <Map<String, dynamic>>[];

  @override
  Future<List<Map<String, dynamic>>> getAssignableStaff() async {
    return [
      {
        'id': 'staff-rahul',
        'fullName': 'Rahul Patil',
        'username': 'rahul.pm',
        'department': {'name': 'Projects'},
      },
      {
        'id': 'staff-sneha',
        'fullName': 'Sneha More',
        'username': 'sneha.eng',
        'department': {'name': 'Engineering'},
      },
    ];
  }

  @override
  Future<TaskItem> updateTask(String id, Map<String, dynamic> payload) async {
    updateCalls.add({'id': id, ...payload});
    return TaskItem(
      id: id,
      taskNumber: 'TSK-2026-010',
      title: 'Panel Wiring Assembly',
      priority: 'HIGH',
      status: 'ASSIGNED',
      estimatedHours: 4,
      actualHours: 0,
      progress: 0,
      createdAt: DateTime.now(),
    );
  }
}

class _MockNotificationsAdapter implements HttpClientAdapter {
  final List<Map<String, dynamic>> serverItems;
  final List<String> calls = <String>[];

  _MockNotificationsAdapter(this.serverItems);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add('${options.method} ${options.path}');

    if (options.method == 'GET' && options.path == '/notifications') {
      return ResponseBody.fromString(
        jsonEncode({'data': serverItems}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }

    if (options.method == 'PUT' && options.path == '/notifications/read-all') {
      for (final item in serverItems) {
        item['isRead'] = true;
      }
      return ResponseBody.fromString(
        jsonEncode({'data': {'count': serverItems.length}}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }

    if (options.method == 'PUT' && options.path.endsWith('/read')) {
      final parts = options.path.split('/');
      final id = parts.length >= 3 ? parts[parts.length - 2] : '';
      for (final item in serverItems) {
        if (item['id'] == id) item['isRead'] = true;
      }
      return ResponseBody.fromString(
        jsonEncode({'data': {'count': 1}}),
        200,
        headers: {
          Headers.contentTypeHeader: ['application/json'],
        },
      );
    }

    return ResponseBody.fromString('{}', 404);
  }

  @override
  void close({bool force = false}) {}
}

class _FakeNotificationsNotifier extends NotificationsNotifier {
  _FakeNotificationsNotifier(List<AppNotificationItem> initialItems)
    : super(
        Dio(),
        () => 'user-sneha',
        initialState: NotificationsState(
          items: initialItems,
          hasLoadedOnce: true,
        ),
      );

  @override
  Future<void> fetchNotifications({bool silent = false}) async {}

  @override
  Future<void> markAsRead(String notificationId) async {
    state = state.copyWith(
      items: [
        for (final item in state.items)
          if (item.id == notificationId) item.copyWith(isRead: true) else item,
      ],
      clearPendingAlert: state.pendingAlert?.id == notificationId,
    );
  }

  @override
  Future<void> markAllAsRead() async {
    state = state.copyWith(
      items: [for (final item in state.items) item.copyWith(isRead: true)],
      clearPendingAlert: true,
    );
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  test('NotificationsNotifier fetches, detects new unread task alert, and marks read', () async {
    final adapter = _MockNotificationsAdapter([
      {
        'id': 'notif-1',
        'title': 'New Task Assigned',
        'message': 'Saark Admin assigned task TSK-2026-099: Panel Testing',
        'module': 'TASK',
        'entityId': 'task-99',
        'isRead': false,
        'createdAt': DateTime.now().toIso8601String(),
      },
      {
        'id': 'notif-2',
        'title': 'Team Task Assigned',
        'message': 'Your team has been assigned task TSK-2026-098: PLC Check',
        'module': 'TASK',
        'entityId': 'task-98',
        'isRead': true,
        'createdAt': DateTime.now().subtract(const Duration(hours: 2)).toIso8601String(),
      },
    ]);

    final dio = Dio()..httpClientAdapter = adapter;
    final notifier = NotificationsNotifier(dio, () => 'user-sneha');

    await notifier.fetchNotifications();

    expect(notifier.state.items.length, 2);
    expect(notifier.state.unreadCount, 1);
    expect(notifier.state.pendingAlert?.id, 'notif-1');
    expect(notifier.state.pendingAlert?.entityId, 'task-99');

    notifier.dismissPendingAlert();
    expect(notifier.state.pendingAlert, isNull);

    await notifier.markAsRead('notif-1');
    expect(notifier.state.unreadCount, 0);
    expect(adapter.calls, contains('PUT /notifications/notif-1/read'));

    adapter.serverItems.insert(0, {
      'id': 'notif-3',
      'title': 'Task Reassigned to You',
      'message': 'Rahul Patil assigned task TSK-2026-100: Drive Wiring',
      'module': 'TASK',
      'entityId': 'task-100',
      'isRead': false,
      'createdAt': DateTime.now().toIso8601String(),
    });

    await notifier.fetchNotifications(silent: true);
    expect(notifier.state.unreadCount, 1);
    expect(notifier.state.pendingAlert?.id, 'notif-3');

    await notifier.markAllAsRead();
    expect(notifier.state.unreadCount, 0);
    expect(adapter.calls, contains('PUT /notifications/read-all'));
  });

  for (final viewport in [
    const Size(1280, 800),
    const Size(390, 844),
    const Size(360, 780),
  ]) {
    testWidgets(
      'NotificationsDialog displays unread task assignment & navigates on tap at ${viewport.width.toInt()}x${viewport.height.toInt()}',
      (tester) async {
        tester.view.physicalSize = viewport;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final notifier = _FakeNotificationsNotifier([
          AppNotificationItem(
            id: 'notif-tap-1',
            title: 'New Task Assigned',
            message: 'Saark Admin assigned task TSK-2026-201: BMS Wiring Audit',
            module: 'TASK',
            entityId: 'task-201',
            isRead: false,
            createdAt: DateTime.now(),
          ),
        ]);

        final router = GoRouter(
          initialLocation: '/home',
          routes: [
            GoRoute(
              path: '/home',
              builder: (context, _) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () => NotificationsDialog.show(context),
                    child: const Text('Open Bell'),
                  ),
                ),
              ),
            ),
            GoRoute(
              path: '/tasks/:id',
              builder: (context, state) => Scaffold(
                body: Text('Task Detail: ${state.pathParameters['id']}'),
              ),
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              notificationsProvider.overrideWith((_) => notifier),
            ],
            child: MaterialApp.router(
              theme: AppTheme.darkTheme,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Open Bell'));
        await tester.pumpAndSettle();

        expect(find.text('Notifications'), findsOneWidget);
        expect(find.text('1 Unread'), findsOneWidget);
        expect(find.text('New Task Assigned'), findsOneWidget);
        expect(
          find.text('Saark Admin assigned task TSK-2026-201: BMS Wiring Audit'),
          findsOneWidget,
        );
        expect(find.text('Open Task →'), findsOneWidget);

        await tester.tap(find.text('New Task Assigned'));
        await tester.pumpAndSettle();

        expect(find.text('Task Detail: task-201'), findsOneWidget);
        expect(notifier.state.unreadCount, 0);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'NotificationsDialog clearly shows YOU ARE BLOCKER role + task title and navigates to task detail',
    (tester) async {
      final notifier = _FakeNotificationsNotifier([
        AppNotificationItem(
          id: 'notif-blk-1',
          title: 'Marked as Task Blocker',
          message:
              'Task TSK-2026-305: VFD Panel Clearance — You are marked as Blocker by Saark Admin',
          module: 'TASK',
          entityId: 'task-305',
          isRead: false,
          createdAt: DateTime.now(),
        ),
      ]);

      final router = GoRouter(
        initialLocation: '/home',
        routes: [
          GoRoute(
            path: '/home',
            builder: (context, _) => Scaffold(
              body: Center(
                child: ElevatedButton(
                  onPressed: () => NotificationsDialog.show(context),
                  child: const Text('Open Bell'),
                ),
              ),
            ),
          ),
          GoRoute(
            path: '/tasks/:id',
            builder: (context, state) => Scaffold(
              body: Text('Blocker Task Detail: ${state.pathParameters['id']}'),
            ),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            notificationsProvider.overrideWith((_) => notifier),
          ],
          child: MaterialApp.router(
            theme: AppTheme.darkTheme,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Open Bell'));
      await tester.pumpAndSettle();

      expect(find.text('YOU ARE BLOCKER'), findsOneWidget);
      expect(find.text('Marked as Task Blocker'), findsOneWidget);
      expect(find.textContaining('TSK-2026-305: VFD Panel Clearance'), findsOneWidget);

      await tester.tap(find.text('Marked as Task Blocker'));
      await tester.pumpAndSettle();

      expect(find.text('Blocker Task Detail: task-305'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'Sent by Me shows the no-access warning only for tasks sent by the current user',
    (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const adminUser = AuthUser(
        id: 'user-admin',
        username: 'Saarkadmin',
        email: 'admin@saark.com',
        fullName: 'Saark Admin',
        designation: 'Managing Director',
        staffId: 'staff-admin',
        roles: ['ROLE_ADMIN'],
        permissions: ['*'],
      );
      final task = TaskItem(
        id: 'task-no-access',
        taskNumber: 'TSK-2026-099',
        title: 'Production batch assignment',
        assigneeName: 'HR Verified Employee',
        assigneeStaffId: 'staff-assignee',
        assigneeHasTaskManagerAccess: false,
        assignedByStaffId: 'staff-admin',
        createdByStaffId: 'staff-admin',
        priority: 'MEDIUM',
        status: 'ASSIGNED',
        estimatedHours: 0,
        actualHours: 0,
        progress: 0,
        createdAt: DateTime.now(),
      );
      final fakeRepo = _DragDropFakeTasksRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(adminUser),
            tasksRepositoryProvider.overrideWithValue(fakeRepo),
            allTasksProvider.overrideWith((ref, _) async => [task]),
            assignableStaffProvider
                .overrideWith((ref) => fakeRepo.getAssignableStaff()),
            notificationsProvider.overrideWith(
              (_) => _FakeNotificationsNotifier(const []),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const TasksListPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Assignee has no active Task Manager account; no notification was sent.',
        ),
        findsNothing,
      );

      await tester.tap(find.byTooltip('Task Visibility Scope').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sent by Me').last);
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Assignee has no active Task Manager account; no notification was sent.',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'TasksListPage Drag & Drop Roster assigns employee or marks Blocker on drop',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const adminUser = AuthUser(
        id: 'user-admin',
        username: 'Saarkadmin',
        email: 'admin@saark.com',
        fullName: 'Saark Admin',
        designation: 'Managing Director',
        staffId: 'staff-admin',
        roles: ['ROLE_ADMIN'],
        permissions: ['*'],
      );

      final fakeRepo = _DragDropFakeTasksRepository();
      final sampleTask = TaskItem(
        id: 'task-drag-1',
        taskNumber: 'TSK-2026-010',
        title: 'Panel Wiring Assembly',
        priority: 'HIGH',
        status: 'CREATED',
        estimatedHours: 4,
        actualHours: 0,
        progress: 0,
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(adminUser),
            tasksRepositoryProvider.overrideWithValue(fakeRepo),
            allTasksProvider.overrideWith((ref, _) async => [sampleTask]),
            assignableStaffProvider
                .overrideWith((ref) => fakeRepo.getAssignableStaff()),
            notificationsProvider.overrideWith(
              (_) => _FakeNotificationsNotifier(const []),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const TasksListPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Drag Assign / Blocker'));
      await tester.pumpAndSettle();

      expect(find.text('Drag & Drop User Roster'), findsOneWidget);
      expect(find.text('Rahul Patil'), findsOneWidget);
      expect(find.text('Sneha More'), findsOneWidget);

      // Drag Rahul Patil onto Panel Wiring Assembly in Assign Task mode
      await tester.drag(
        find.text('Rahul Patil'),
        tester.getCenter(find.text('Panel Wiring Assembly')) -
            tester.getCenter(find.text('Rahul Patil')),
      );
      await tester.pumpAndSettle();

      expect(
        fakeRepo.updateCalls.any(
          (c) => c['id'] == 'task-drag-1' && c['assigneeStaffId'] == 'staff-rahul',
        ),
        isTrue,
      );

      // Switch to Mark as Blocker mode and drag Sneha More onto task
      await tester.tap(find.text('Mark as Blocker'));
      await tester.pumpAndSettle();

      await tester.drag(
        find.text('Sneha More'),
        tester.getCenter(find.text('Panel Wiring Assembly')) -
            tester.getCenter(find.text('Sneha More')),
      );
      await tester.pumpAndSettle();

      expect(
        fakeRepo.updateCalls.any(
          (c) => c['id'] == 'task-drag-1' && c['addBlockerStaffId'] == 'staff-sneha',
        ),
        isTrue,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
