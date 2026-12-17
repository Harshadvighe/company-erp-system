import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saark_erp_mobile/features/production/data/panel_manufacturing_repository.dart';
import 'package:saark_erp_mobile/features/production/presentation/pages/production_management_page.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';

class FakePanelManufacturingRepository extends PanelManufacturingRepository {
  FakePanelManufacturingRepository() : super(Dio());

  final List<Map<String, dynamic>> batches = [];
  final List<Map<String, dynamic>> testingRecords = [];
  final List<Map<String, dynamic>> createdTestingRecords = [];
  final List<Map<String, dynamic>> dispatchLogs = [];
  final List<Map<String, dynamic>> createdDispatches = [];
  Map<String, dynamic>? createdBatchPayload;
  bool failDispatchLogLoad = false;

  @override
  Future<List<Map<String, dynamic>>> getBatches() async => batches;

  @override
  Future<List<Map<String, dynamic>>> getDispatchLogs() async {
    if (failDispatchLogLoad) {
      throw StateError('Dispatch history unavailable');
    }
    return dispatchLogs;
  }

  @override
  Future<List<Map<String, dynamic>>> getAssemblyJobs() async => [];

  @override
  Future<List<Map<String, dynamic>>> getTestingRecords(
          {String? batchId}) async =>
      testingRecords;

  @override
  Future<Map<String, dynamic>> createTestingRecord(
    Map<String, dynamic> testData,
  ) async {
    createdTestingRecords.add(Map<String, dynamic>.from(testData));
    const visualChecks = [
      'noScratches',
      'dimensionsFit',
      'secureComponents',
      'componentAlignment',
      'noSolderBridges',
      'polarityOrientation',
    ];
    final record = {
      'id': 'testing-record-1',
      'userName': 'Quality Inspector',
      ...testData,
      'visualInspection': visualChecks.every(
        (check) => testData[check] == true,
      )
          ? 'Passed'
          : 'Failed',
    };
    testingRecords.removeWhere(
      (record) => record['productId'] == testData['productId'],
    );
    testingRecords.insert(0, record);
    return record;
  }

  @override
  Future<List<Map<String, dynamic>>> getTestedOkProducts() async =>
      testingRecords.where((record) {
        const visualChecks = [
          'noScratches',
          'dimensionsFit',
          'secureComponents',
          'componentAlignment',
          'noSolderBridges',
          'polarityOrientation',
        ];
        return (record['testedOk'] == 'Yes' || record['testedOk'] == true) &&
            record['dispatched'] != true &&
            visualChecks.every((check) => record[check] == true) &&
            record['controllerProgramming'] == 'Complete' &&
            record['wifiProgramming'] == 'Complete';
      }).toList();

  @override
  Future<Map<String, dynamic>> createDispatch(
    Map<String, dynamic> dispatchData,
  ) async {
    createdDispatches.add(Map<String, dynamic>.from(dispatchData));
    final record = testingRecords.firstWhere(
      (record) => record['productId'] == dispatchData['productId'],
    );
    record['dispatched'] = true;
    record['dispatchedTo'] = dispatchData['department'];
    final dispatch = {
      'id': 'dispatch-test-1',
      'dispatchCode': 'DSP-2026-0001',
      'dispatchTime': '2026-12-17 10:15:00',
      'dispatchedBy': 'Quality Inspector',
      'productId': record['productId'],
      'batchNumber': record['batchNumber'],
      'productName': record['productName'],
      'status': 'DISPATCHED',
      'department': dispatchData['department'],
      ...dispatchData,
    };
    dispatchLogs.insert(0, dispatch);
    return dispatch;
  }

  @override
  Future<Map<String, dynamic>> createBatch(
    Map<String, dynamic> batchData,
  ) async {
    createdBatchPayload = Map<String, dynamic>.from(batchData);
    final batch = {
      'id': 'batch-test-1',
      ...batchData,
      'status': 'IN_PROGRESS',
      'materials': <Map<String, dynamic>>[],
      'completedQuantity': 0,
    };
    batches.insert(0, batch);
    return batch;
  }
}

class FakeProductionTasksRepository extends TasksRepository {
  FakeProductionTasksRepository() : super(Dio());

  final List<Map<String, dynamic>> createdTaskPayloads = [];

  @override
  Future<List<Map<String, dynamic>>> getAssignableStaff() async => [
        {
          'id': 'staff-no-task-access',
          'fullName': 'HR Verified Employee',
          'employeeId': 'EMP-TEST-1',
          'hasTaskManagerAccess': false,
        },
      ];

  @override
  Future<TaskItem> createTask(Map<String, dynamic> payload) async {
    createdTaskPayloads.add(Map<String, dynamic>.from(payload));
    return TaskItem(
      id: 'task-test-1',
      taskNumber: 'TASK-TEST-1',
      title: payload['title'] as String,
      assigneeStaffId: payload['assigneeStaffId'] as String,
      assigneeHasTaskManagerAccess: false,
      priority: 'MEDIUM',
      status: 'ASSIGNED',
      estimatedHours: 0,
      actualHours: 0,
      progress: 0,
      createdAt: DateTime.now(),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('creates a batch from the simplified mobile-friendly form', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = FakePanelManufacturingRepository();
    final tasksRepository = FakeProductionTasksRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          panelRepositoryProvider.overrideWithValue(repository),
          tasksRepositoryProvider.overrideWithValue(tasksRepository),
        ],
        child: const MaterialApp(home: ProductionManagementPage()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Start a production batch'), findsOneWidget);
    expect(find.text('Existing Product Directory'), findsOneWidget);
    final menuSequence = [
      'Start a production batch',
      'Existing Product Directory',
      'Production progress',
      'Test products',
      'Ready to dispatch',
      'Dispatch history',
    ];
    final verticalPositions = menuSequence
        .map((label) => tester.getTopLeft(find.text(label)).dy)
        .toList();
    expect(
      verticalPositions,
      orderedEquals(verticalPositions.toList()..sort()),
    );

    await tester.tap(find.text('Start a production batch'));
    await tester.pumpAndSettle();

    expect(find.text('Batch details'), findsOneWidget);
    expect(find.text('Batch ID'), findsOneWidget);
    expect(find.text('Choose a product'), findsOneWidget);
    expect(find.text('Quantity to produce'), findsOneWidget);
    expect(find.text('Start date'), findsOneWidget);
    expect(find.text('Target completion date'), findsOneWidget);
    expect(find.text('People assigned (optional)'), findsOneWidget);
    expect(find.text('Notes (optional)'), findsOneWidget);
    expect(find.text('Kickoff / Meeting Date'), findsNothing);
    expect(find.textContaining('SOP-FAT-Panel'), findsNothing);
    expect(find.text('Initial Bill of Materials (BOM) Initialization Preview'),
        findsNothing);
    expect(find.textContaining('Rahul Verma'), findsNothing);
    expect(tester.takeException(), isNull);

    final startBatchButton = find.widgetWithText(ElevatedButton, 'Start batch');
    await tester.ensureVisible(startBatchButton);
    await tester.pumpAndSettle();
    await tester.tap(startBatchButton);
    await tester.pumpAndSettle();

    expect(repository.createdBatchPayload, isNotNull);
    expect(repository.createdBatchPayload!['productName'], isNotEmpty);
    expect(repository.createdBatchPayload!['targetQuantity'], greaterThan(0));
    expect(repository.createdBatchPayload!['assignedPersonnel'], isEmpty);
    expect(repository.createdBatchPayload!['notes'], isEmpty);
    expect(repository.createdBatchPayload!.containsKey('meetingDate'), isFalse);
    expect(find.textContaining('created & initialized successfully'),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('production workflow screens fit mobile and desktop widths', (
    tester,
  ) async {
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Future<void> pumpUi() async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    for (final size in [const Size(390, 844), const Size(1280, 900)]) {
      await tester.binding.setSurfaceSize(size);
      final repository = FakePanelManufacturingRepository()
        ..batches.add({
          'id': 'batch-responsive-1',
          'batchNumber': 'BATCH-RESPONSIVE-001',
          'productName': 'Responsive Control Panel',
          'materials': <Map<String, dynamic>>[],
        })
        ..testingRecords.add({
          'productId': 'PRD-RESPONSIVE-001',
          'batchId': 'batch-responsive-1',
          'batchNumber': 'BATCH-RESPONSIVE-001',
          'productName': 'Responsive Control Panel',
          'noScratches': true,
          'dimensionsFit': true,
          'secureComponents': true,
          'componentAlignment': true,
          'noSolderBridges': true,
          'polarityOrientation': true,
          'controllerProgramming': 'Complete',
          'wifiProgramming': 'Complete',
          'testedOk': 'Yes',
          'dispatched': false,
        })
        ..dispatchLogs.add({
          'productId': 'PRD-HISTORY-RESPONSIVE-001',
          'department': 'Panel Department',
          'dispatchTime': '2026-12-17 10:15:00',
          'description': 'Responsive history row',
        });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            panelRepositoryProvider.overrideWithValue(repository),
          ],
          child: MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(size: size),
              child: const ProductionManagementPage(),
            ),
          ),
        ),
      );
      await pumpUi();
      expect(
        MediaQuery.sizeOf(tester.element(find.byType(ProductionManagementPage)))
            .width,
        size.width,
      );

      for (final label in [
        'Start a production batch',
        'Existing Product Directory',
        'Production progress',
        'Test products',
        'Ready to dispatch',
        'Dispatch history',
      ]) {
        await tester.tap(find.text(label));
        await pumpUi();
        expect(
          tester.takeException(),
          isNull,
          reason: '$label should render at ${size.width}px wide',
        );

        if (label == 'Test products') {
          final batchDropdown = find.ancestor(
            of: find.text('Select a production batch'),
            matching: find.byType(DropdownButton<String>),
          );
          await tester.tap(batchDropdown);
          await pumpUi();
          await tester.tap(
              find.text('BATCH-RESPONSIVE-001 — Responsive Control Panel'));
          await pumpUi();
        }

        await tester.tap(find.byTooltip('Back').first);
        await pumpUi();
        expect(
          tester.takeException(),
          isNull,
          reason: 'Back from $label should render at ${size.width}px wide',
        );
      }

      await tester.pumpWidget(const SizedBox.shrink());
      await pumpUi();
    }
  });

  testWidgets('direct product testing requires and links a selected batch', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = FakePanelManufacturingRepository()
      ..batches.add({
        'id': 'batch-direct-1',
        'batchNumber': 'BATCH-DIRECT-001',
        'productName': 'Direct Test Panel',
        'materials': <Map<String, dynamic>>[],
      });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          panelRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: ProductionManagementPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Test products'));
    await tester.pumpAndSettle();
    expect(find.text('Select a production batch'), findsOneWidget);
    expect(find.text('Product Identification & Search'), findsNothing);

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('BATCH-DIRECT-001 — Direct Test Panel'));
    await tester.pumpAndSettle();

    expect(find.text('Product Identification & Search'), findsOneWidget);
    await tester.enterText(
      find.byType(TextField).first,
      'PRD-DIRECT-001',
    );
    final saveButton = find.text('Save / Update Inspection Record');
    await tester.ensureVisible(saveButton);
    await tester.pumpAndSettle();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();

    expect(repository.createdTestingRecords, hasLength(1));
    expect(
      repository.createdTestingRecords.single['batchId'],
      'batch-direct-1',
    );
    expect(
      repository.createdTestingRecords.single['batchNumber'],
      'BATCH-DIRECT-001',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'assigns a verified employee and reports missing Task Manager access', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final panelRepository = FakePanelManufacturingRepository();
    final tasksRepository = FakeProductionTasksRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          panelRepositoryProvider.overrideWithValue(panelRepository),
          tasksRepositoryProvider.overrideWithValue(tasksRepository),
        ],
        child: const MaterialApp(home: ProductionManagementPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start a production batch'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Select an employee'));
    await tester.pumpAndSettle();
    final employeeDropdown = find.ancestor(
      of: find.text('Select an employee'),
      matching: find.byType(DropdownButtonFormField<String>),
    );
    await tester.tap(employeeDropdown);
    await tester.pumpAndSettle();
    await tester.tap(
      find.text(
        'HR Verified Employee (EMP-TEST-1) — No active Task Manager account',
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('no active Task Manager account'),
      findsOneWidget,
    );

    final startBatchButton = find.widgetWithText(ElevatedButton, 'Start batch');
    await tester.ensureVisible(startBatchButton);
    await tester.pumpAndSettle();
    await tester.tap(startBatchButton);
    await tester.pumpAndSettle();

    expect(panelRepository.createdBatchPayload, isNotNull);
    expect(tasksRepository.createdTaskPayloads, hasLength(1));
    expect(
      tasksRepository.createdTaskPayloads.single['assigneeStaffId'],
      'staff-no-task-access',
    );
    expect(
      find.textContaining('no task notification was sent'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'inspection entry saves batch-linked statuses and shows them in production details',
      (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = FakePanelManufacturingRepository()
      ..batches.add({
        'id': 'batch-status-1',
        'batchNumber': 'BATCH-TEST-STATUS-001',
        'productName': 'Test Control Panel',
        'startDate': '2026-12-17',
        'expectedCompletionDate': '2026-12-24',
        'assignedPersonnel': 'Quality Inspector',
        'materials': <Map<String, dynamic>>[],
      });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          panelRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: ProductionManagementPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Existing Product Directory'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Batch actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open testing'));
    await tester.pumpAndSettle();

    expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        isEmpty);
    await tester.enterText(
      find.byType(TextField).first,
      'PRD-TEST-STATUS-001',
    );
    await tester.tap(find.text('Wifi Programming Complete'));
    await tester.tap(find.text('Tested OK'));
    final inspectionScrollView = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(SingleChildScrollView),
    );
    await tester.drag(inspectionScrollView, const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Repair Required / Repaired'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Repair Required / Repaired'));
    await tester.pumpAndSettle();

    final saveInspectionButton = find.text('Save / Update Inspection Record');
    await tester.ensureVisible(saveInspectionButton);
    await tester.pumpAndSettle();
    await tester.tap(saveInspectionButton);
    await tester.pumpAndSettle();

    expect(repository.createdTestingRecords, isEmpty);
    expect(
      find.textContaining(
        'All six visual inspection checks must pass before marking the product Tested OK',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Tested OK'));
    await tester.tap(saveInspectionButton);
    await tester.pumpAndSettle();

    expect(repository.createdTestingRecords, hasLength(1));
    expect(
      repository.createdTestingRecords.single['productId'],
      'PRD-TEST-STATUS-001',
    );
    expect(
      repository.createdTestingRecords.single['batchId'],
      'batch-status-1',
    );
    expect(
      repository.createdTestingRecords.single['batchNumber'],
      'BATCH-TEST-STATUS-001',
    );
    expect(repository.testingRecords.single['visualInspection'], 'Failed');
    expect(
      repository.testingRecords.single['controllerProgramming'],
      'Incomplete',
    );
    expect(repository.testingRecords.single['wifiProgramming'], 'Complete');
    expect(repository.testingRecords.single['testedOk'], 'No');
    expect(repository.testingRecords.single['repairStatus'], 'Yes');

    await tester.tap(find.byTooltip('Back to production'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Production progress'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButton<String>).first);
    await tester.pumpAndSettle();
    await tester
        .tap(find.text('BATCH-TEST-STATUS-001 (Test Control Panel)').last);
    await tester.pumpAndSettle();

    expect(find.text('PRD-TEST-STATUS-001'), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('Incomplete'), findsOneWidget);
    expect(find.text('Complete'), findsOneWidget);
    expect(find.text('No'), findsOneWidget);
    expect(find.text('Yes'), findsOneWidget);
    expect(find.text('sunny s. hapse'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a passing batch inspection flows through dispatch history', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = FakePanelManufacturingRepository()
      ..batches.add({
        'id': 'batch-flow-1',
        'batchNumber': 'BATCH-FLOW-001',
        'productName': 'Workflow Control Panel',
        'materials': <Map<String, dynamic>>[],
      });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          panelRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: ProductionManagementPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Existing Product Directory'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Batch actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open testing'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).first,
      'PRD-FLOW-001',
    );

    for (final check in [
      'No Scratches / Surface Defects',
      'Dimensions & Fit Verified',
      'Secure Components / Assembly',
      'Component Alignment Checked',
      'No Solder Bridges',
      'Polarity Orientation Correct',
      'Controller Programming Complete',
      'Wifi Programming Complete',
      'Tested OK',
    ]) {
      await tester.ensureVisible(find.text(check));
      await tester.tap(find.text(check));
    }

    final inspectionScrollView = find.descendant(
      of: find.byType(Dialog),
      matching: find.byType(SingleChildScrollView),
    );
    await tester.drag(inspectionScrollView, const Offset(0, -700));
    await tester.pumpAndSettle();
    final saveInspectionButton = find.text('Save / Update Inspection Record');
    await tester.ensureVisible(saveInspectionButton);
    await tester.pumpAndSettle();
    await tester.tap(saveInspectionButton);
    await tester.pumpAndSettle();

    expect(repository.testingRecords.single['visualInspection'], 'Passed');
    expect(repository.testingRecords.single['testedOk'], 'Yes');
    expect(
        repository.testingRecords.single['controllerProgramming'], 'Complete');
    expect(repository.testingRecords.single['wifiProgramming'], 'Complete');
    expect(repository.testingRecords.single['batchId'], 'batch-flow-1');

    await tester.tap(find.byTooltip('Back to production'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ready to dispatch'));
    await tester.pumpAndSettle();
    expect(find.text('PRD-FLOW-001'), findsOneWidget);

    final dispatchButton = find.widgetWithText(TextButton, 'Dispatch').last;
    await tester.ensureVisible(dispatchButton);
    await tester.pumpAndSettle();
    await tester.tap(dispatchButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm & Route Dispatch'));
    await tester.pumpAndSettle();
    expect(repository.testingRecords.single['dispatched'], true);

    await tester.tap(find.text('Back to Option'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dispatch history'));
    await tester.pumpAndSettle();
    expect(find.text('PRD-FLOW-001'), findsOneWidget);
    expect(find.text('Panel Department'), findsOneWidget);
    expect(repository.dispatchLogs.single['batchNumber'], 'BATCH-FLOW-001');
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'ready-to-dispatch routes a tested product and removes it from the ready queue',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(1920, 1080));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final repository = FakePanelManufacturingRepository()
      ..testingRecords.add({
        'productId': 'PRD-READY-001',
        'batchId': 'batch-ready-1',
        'batchNumber': 'BATCH-READY-001',
        'productName': 'Ready Control Panel',
        'userName': 'Quality Inspector',
        'timestamp': '2026-12-17 10:00:00',
        'noScratches': true,
        'dimensionsFit': true,
        'secureComponents': true,
        'componentAlignment': true,
        'noSolderBridges': true,
        'polarityOrientation': true,
        'controllerProgramming': 'Complete',
        'wifiProgramming': 'Complete',
        'testedOk': 'Yes',
        'repairStatus': 'No',
        'dispatched': false,
      })
      ..testingRecords.add({
        'productId': 'PRD-FAILED-001',
        'batchId': 'batch-ready-1',
        'batchNumber': 'BATCH-READY-001',
        'productName': 'Failed Control Panel',
        'noScratches': false,
        'dimensionsFit': true,
        'secureComponents': true,
        'componentAlignment': true,
        'noSolderBridges': true,
        'polarityOrientation': true,
        'controllerProgramming': 'Complete',
        'wifiProgramming': 'Complete',
        'testedOk': 'Yes',
        'dispatched': false,
      })
      ..testingRecords.add({
        'productId': 'PRD-PROGRAMMING-INCOMPLETE-001',
        'batchId': 'batch-ready-1',
        'batchNumber': 'BATCH-READY-001',
        'productName': 'Unprogrammed Control Panel',
        'noScratches': true,
        'dimensionsFit': true,
        'secureComponents': true,
        'componentAlignment': true,
        'noSolderBridges': true,
        'polarityOrientation': true,
        'controllerProgramming': 'Incomplete',
        'wifiProgramming': 'Complete',
        'testedOk': 'Yes',
        'dispatched': false,
      });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          panelRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: ProductionManagementPage()),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Ready to dispatch'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Refresh'), findsOneWidget);
    expect(find.textContaining('Ctrl'), findsNothing);

    expect(find.text('PRD-READY-001'), findsOneWidget);
    expect(find.text('PRD-FAILED-001'), findsNothing);
    expect(find.text('PRD-PROGRAMMING-INCOMPLETE-001'), findsNothing);
    expect(find.text('Passed'), findsOneWidget);
    expect(find.text('Complete'), findsNWidgets(2));
    expect(find.text('Ready to dispatch'), findsOneWidget);

    final dispatchButton = find.widgetWithText(TextButton, 'Dispatch').last;
    await tester.ensureVisible(dispatchButton);
    await tester.pumpAndSettle();
    await tester.tap(dispatchButton);
    await tester.pumpAndSettle();
    expect(find.text('Dispatch Tested OK Product'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Confirm & Route Dispatch'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    expect(repository.createdDispatches, hasLength(1));
    expect(
      repository.createdDispatches.single['productId'],
      'PRD-READY-001',
    );
    expect(
        repository.createdDispatches.single['batchNumber'], 'BATCH-READY-001');
    expect(
        repository.dispatchLogs.single['productName'], 'Ready Control Panel');
    final dispatchedRecord = repository.testingRecords.singleWhere(
      (record) => record['productId'] == 'PRD-READY-001',
    );
    expect(dispatchedRecord['dispatched'], true);
    expect(find.text('PRD-READY-001'), findsNothing);
    expect(
      find.text('No undispatched Tested OK products found.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Back to Option'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dispatch history'));
    await tester.pumpAndSettle();

    expect(find.text('Dispatched Product Log'), findsNWidgets(2));
    expect(find.text('PRD-READY-001'), findsOneWidget);
    expect(find.text('Panel Department'), findsOneWidget);
    expect(find.text('2026-12-17 10:15:00'), findsOneWidget);
    expect(find.text('Refresh'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dispatch history reports load failures and can retry', (
    tester,
  ) async {
    final repository = FakePanelManufacturingRepository()
      ..failDispatchLogLoad = true;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          panelRepositoryProvider.overrideWithValue(repository),
        ],
        child: const MaterialApp(home: ProductionManagementPage()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Dispatch history'));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('Failed to load dispatch history'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    repository.failDispatchLogLoad = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(
        find.textContaining('Failed to load dispatch history'), findsNothing);
    expect(
      find.text(
          'No dispatched products found for the selected department filter.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });
}
