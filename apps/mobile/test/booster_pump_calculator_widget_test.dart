import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saark_erp_mobile/features/customers/data/customers_repository.dart';
import 'package:saark_erp_mobile/features/production/data/panel_manufacturing_repository.dart';
import 'package:saark_erp_mobile/features/production/presentation/widgets/booster_pump_calculator_workspace_view.dart';

class _FakeCustomersRepository extends CustomersRepository {
  _FakeCustomersRepository() : super(Dio());

  @override
  Future<Map<String, dynamic>> getCustomers({
    String? search,
    String? type,
    String? member,
    String? status,
    int page = 1,
    int limit = 100,
    String? sortBy,
    Map<String, dynamic> filters = const {},
  }) async {
    return {
      'data': {'data': [], 'meta': {'total': 0, 'systemTotal': 0, 'page': 1, 'totalPages': 1}},
    };
  }
}

class _FakeCalculatorRepository extends PanelManufacturingRepository {
  _FakeCalculatorRepository() : super(Dio());

  final List<Map<String, dynamic>> calls = [];

  @override
  Future<Map<String, dynamic>> calculateBoosterPump(Map<String, dynamic> input) async {
    calls.add(Map<String, dynamic>.from(input));
    final pumpModel = (input['pump_model'] ?? '').toString().toLowerCase();
    final isSub = pumpModel.contains('submersible');
    final numVfd = isSub ? 0 : (input['num_vfd'] ?? 0) as int;
    final ctrl = numVfd > 0 ? 'HMI' : 'DLC';
    final hp = (input['pump_hp'] as num?)?.toDouble() ?? 20.0;
    final numPumps = (input['num_pumps'] as num?)?.toInt() ?? 3;
    final indCur = (input['pump_current'] as num?)?.toDouble() ?? (hp * 2.0);
    final totalCur = numVfd > 0 ? indCur * numVfd : indCur * numPumps;

    return {
      'derived': {
        'kilowatt': double.parse((hp * 0.7457).toStringAsFixed(1)),
        'individualPumpCurrent': indCur,
        'totalCurrent': totalCur,
        'starterType': 'DOL',
        'controllerType': ctrl,
        'mainIncomerType': totalCur > 63 ? 'FOUR POLE MCCB' : 'NOT REQUIRED',
        'isBusbarRequired': totalCur > 100,
        'contactorCount': 3,
        'inputWireGaugeSqmm': 35.0,
        'outputWireGaugeSqmm': 2.5,
      },
      'incomerSummary': [
        'AUTO BREAKER SELECTION LOGIC:',
        'Total Current: $totalCur A',
      ],
      'bom': [
        {
          'sku': numVfd > 0 ? '3' : '9',
          'itemName': numVfd > 0 ? 'AIPCU HMI CONTROLLER' : 'DLC02',
          'category': 'Controller',
          'specification': ctrl,
          'make': 'SAARK',
          'quantity': 1,
          'unitPrice': numVfd > 0 ? 30000.0 : 5750.0,
          'totalPrice': numVfd > 0 ? 30000.0 : 5750.0,
        },
      ],
      'pricing': {
        'totalMaterialCost': numVfd > 0 ? 56064.31 : 54863.75,
        'laborCost': 2250.0,
        'basePanelCost': numVfd > 0 ? 58314.31 : 57113.75,
        'customerAdjustmentPercent': 0,
        'customerAdjustmentAmount': 0.0,
        'grandTotal': numVfd > 0 ? 58314.31 : 57113.75,
      },
    };
  }
}

Widget _wrapCalculator(_FakeCalculatorRepository calcRepo, _FakeCustomersRepository custRepo) {
  return ProviderScope(
    overrides: [
      panelRepositoryProvider.overrideWithValue(calcRepo),
      customersRepositoryProvider.overrideWithValue(custRepo),
    ],
    child: const MaterialApp(
      home: Scaffold(
        body: BoosterPumpCalculatorWorkspaceView(),
      ),
    ),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Web desktop view renders Submersible no-VFD lock and toggles to VFD pump types without overflow', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final calcRepo = _FakeCalculatorRepository();
    final custRepo = _FakeCustomersRepository();

    await tester.pumpWidget(_wrapCalculator(calcRepo, custRepo));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Material & Labor Calculator'), findsNWidgets(2));
    expect(find.text('0 (No VFD for Submersible)'), findsOneWidget);
    expect(find.text('N/A (No VFD)'), findsOneWidget);
    expect(calcRepo.calls, isNotEmpty);
    expect(calcRepo.calls.last['pump_model'], 'Submersible Pump');
    expect(calcRepo.calls.last['num_vfd'], 0);

    // Switch to Vertical Inline Pump -> VFD dropdowns become active
    await tester.tap(find.text('Submersible Pump'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vertical Inline Pump').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('0 (No VFD for Submersible)'), findsNothing);
    expect(find.text('Delta'), findsOneWidget);
    expect(calcRepo.calls.last['pump_model'], 'Vertical Inline Pump');
    expect(calcRepo.calls.last['pump_current'], 30.0);

    // Switch to Openwell Submersible Pump -> VFD locks back to 0
    await tester.tap(find.text('Vertical Inline Pump'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Openwell Submersible Pump').last);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('0 (No VFD for Submersible)'), findsOneWidget);
    expect(find.text('N/A (No VFD)'), findsOneWidget);
    expect(calcRepo.calls.last['num_vfd'], 0);
    expect(calcRepo.calls.last['pump_current'], 40.0);
  });

  testWidgets('Mobile viewport (390x844) renders calculator and BOM totals without RenderFlex overflow', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final calcRepo = _FakeCalculatorRepository();
    final custRepo = _FakeCustomersRepository();

    await tester.pumpWidget(_wrapCalculator(calcRepo, custRepo));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Material & Labor Calculator'), findsNWidgets(2));
    expect(find.text('0 (No VFD for Submersible)'), findsOneWidget);
    expect(find.text('Material Breakdown & BOM'), findsOneWidget);
    expect(find.textContaining('GRAND TOTAL ESTIMATED COST:'), findsOneWidget);
  });
}
