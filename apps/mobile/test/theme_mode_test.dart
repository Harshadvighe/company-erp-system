import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:saark_erp_mobile/core/auth/auth_provider.dart';
import 'package:saark_erp_mobile/core/notifications/notifications_dialog.dart';
import 'package:saark_erp_mobile/core/notifications/notifications_provider.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/theme/theme_provider.dart';
import 'package:saark_erp_mobile/core/theme/theme_toggle_button.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';
import 'package:saark_erp_mobile/features/tasks/presentation/pages/tasks_list_page.dart';

class _FakeThemeTasksRepo extends TasksRepository {
  _FakeThemeTasksRepo() : super(Dio());
}

class _FakeNotifNotifier extends NotificationsNotifier {
  _FakeNotifNotifier()
    : super(
        Dio(),
        () => 'u-1',
        initialState: NotificationsState(
          hasLoadedOnce: true,
          items: [
            AppNotificationItem(
              id: 'n-1',
              title: 'Marked as Task Blocker',
              message: 'Task TSK-2026-011: Light Mode Check',
              module: 'TASK',
              entityId: 't-11',
              isRead: false,
              createdAt: DateTime.now(),
            ),
          ],
        ),
      );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('ThemeModeNotifier persists dark/light preference to SharedPreferences', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    expect(container.read(themeModeProvider), ThemeMode.dark);
    await container.read(themeModeProvider.notifier).toggleTheme();
    expect(container.read(themeModeProvider), ThemeMode.light);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('saark_theme_mode'), 'light');

    await container.read(themeModeProvider.notifier).toggleTheme();
    expect(container.read(themeModeProvider), ThemeMode.dark);
    expect(prefs.getString('saark_theme_mode'), 'dark');
  });

  testWidgets('ThemeModeToggleButton switches MaterialApp between Dark and White View', (tester) async {
    Brightness? observedBrightness;
    Color? observedBg;
    Color? observedSurface;

    await tester.pumpWidget(
      ProviderScope(
        child: Consumer(
          builder: (context, ref, _) {
            final mode = ref.watch(themeModeProvider);
            return MaterialApp(
              theme: AppTheme.lightTheme,
              darkTheme: AppTheme.darkTheme,
              themeMode: mode,
              home: Builder(
                builder: (ctx) {
                  observedBrightness = Theme.of(ctx).brightness;
                  observedBg = AppTheme.bg(ctx);
                  observedSurface = AppTheme.surface(ctx);
                  return Scaffold(
                    backgroundColor: AppTheme.bg(ctx),
                    body: const Center(child: ThemeModeToggleButton()),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(observedBrightness, Brightness.dark);
    expect(observedBg, AppTheme.darkBackground);
    expect(observedSurface, AppTheme.darkSurface);
    expect(find.text('White View'), findsOneWidget);

    await tester.tap(find.text('White View'));
    await tester.pumpAndSettle();

    expect(observedBrightness, Brightness.light);
    expect(observedBg, AppTheme.lightBackground);
    expect(observedSurface, AppTheme.lightSurface);
    expect(find.text('Dark View'), findsOneWidget);
  });

  for (final mode in const [ThemeMode.light, ThemeMode.dark]) {
    testWidgets('TasksListPage & NotificationsDialog render cleanly in $mode', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      const adminUser = AuthUser(
        id: 'u-1',
        username: 'Saarkadmin',
        email: 'admin@saark.com',
        fullName: 'Saark Admin',
        staffId: 's-1',
        roles: ['ROLE_ADMIN'],
        permissions: ['*'],
      );

      final task = TaskItem(
        id: 't-11',
        taskNumber: 'TSK-2026-011',
        title: 'Inspect Switchgear Panel',
        priority: 'HIGH',
        status: 'ASSIGNED',
        assigneeName: 'Rahul Patil',
        estimatedHours: 4,
        actualHours: 0,
        progress: 25,
        createdAt: DateTime.now(),
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            themeModeProvider.overrideWith(
              (_) => ThemeModeNotifier(initialMode: mode),
            ),
            currentUserProvider.overrideWithValue(adminUser),
            tasksRepositoryProvider.overrideWithValue(_FakeThemeTasksRepo()),
            allTasksProvider.overrideWith((ref, _) async => [task]),
            notificationsProvider.overrideWith((_) => _FakeNotifNotifier()),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: mode,
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    ElevatedButton(
                      onPressed: () => NotificationsDialog.show(context),
                      child: const Text('Bell'),
                    ),
                    const Expanded(child: TasksListPage()),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Task Manager'), findsOneWidget);
      expect(find.text('Inspect Switchgear Panel'), findsOneWidget);

      await tester.tap(find.text('Bell'));
      await tester.pumpAndSettle();

      expect(find.text('YOU ARE BLOCKER'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
