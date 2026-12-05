import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saark_erp_mobile/features/customers/data/customers_repository.dart';
import 'package:saark_erp_mobile/features/production/data/panel_manufacturing_repository.dart';
import 'package:saark_erp_mobile/features/production/presentation/widgets/booster_pump_calculator_workspace_view.dart';

class FakeCalculatorCustomersRepository extends CustomersRepository {
  FakeCalculatorCustomersRepository() : super(Dio());

  @override
  Future<Map<String, dynamic>> getCustomers({
    String? search,
    String? type,
    String? status,
    String? member,
    int page = 1,
    int limit = 25,
    String? sortBy,
    Map<String, dynamic> filters = const {},
  }) async {
    return {
      'data': {
        'data': <Map<String, dynamic>>[],
        'meta': {'total': 0, 'systemTotal': 0, 'page': 1, 'totalPages': 1},
      },
    };
  }
}

class FakeCalculatorPanelRepository extends PanelManufacturingRepository {
  FakeCalculatorPanelRepository() : super(Dio());

  final List<Map<String, dynamic>> capturedPayloads = [];
  Map<double, int> delayMsByHp = {};

  @override
  Future<List<Map<String, dynamic>>> getBoosterPumpControllers() async => [
        {'sku': '1', 'name': 'AI-PCU01 WITH HMI DISPLAY', 'family': 'HMI', 'description': '<=3 HP SVFD', 'dp': 25000},
        {'sku': '2', 'name': 'AI-PCU02 WITH HMI DISPLAY', 'family': 'HMI', 'description': '>=4 HP SVFD', 'dp': 19500},
        {'sku': '6', 'name': 'HMI CONTROLLER STP', 'family': 'HMI', 'description': 'HMI CONTROLLER STP', 'dp': 35000},
        {'sku': '10', 'name': 'DLC02 DEWATERING', 'family': 'DLC', 'description': 'Dewatering', 'dp': 4025},
      ];

  @override
  Future<Map<String, dynamic>> calculateBoosterPump(Map<String, dynamic> input) async {
    capturedPayloads.add(Map<String, dynamic>.from(input));
    final hp = (input['pump_hp'] as num?)?.toDouble() ?? 20.0;
    final delay = delayMsByHp[hp];
    if (delay != null && delay > 0) {
      await Future.delayed(Duration(milliseconds: delay));
    }
    final vfds = (input['num_vfd'] as num?)?.toInt() ?? 1;
    final sku = vfds <= 1 ? (hp <= 3 ? '1' : '2') : (hp < 15 ? '3' : (hp < 25 ? '4' : '5'));
    final name = sku == '2' ? 'AI-PCU02 WITH HMI DISPLAY' : 'AIPCU HMI CONTROLLER MULTIVFD';
    final mat = hp <= 5 ? 45564.31 : (hp == 7.5 ? 70477.76 : 161793.24);
    const lab = 2000.0;
    final base = mat + lab;
    final marginPct = (input['customer_margin_percent'] as num?)?.toDouble() ?? 0.0;
    final adj = double.parse(((base * marginPct) / 100.0).toStringAsFixed(2));
    return {
      'derived': {
        'kilowatt': double.parse((hp * 0.7457).toStringAsFixed(1)),
        'individualPumpCurrent': input['pump_current'] ?? (hp * 2.0),
        'totalCurrent': ((input['pump_current'] as num?)?.toDouble() ?? (hp * 2.0)) * ((input['num_vfd'] as num?)?.toDouble() ?? 1.0),
        'starterType': 'DOL',
        'controllerType': 'HMI',
        'controllerSku': sku,
        'controllerName': name,
        'powerSupply': 'HMI POWER SUPPLY',
        'mainIncomerType': 'THREE POLE MCCB',
        'mccbRating': 120,
        'isBusbarRequired': true,
        'contactorCount': 0,
        'olrCount': 0,
        'sppCount': 0,
        'timerCount': 0,
        'inputWireGaugeSqmm': 35,
        'outputWireGaugeSqmm': 2.5,
        'laborCost': lab,
      },
      'incomerSummary': ['[✔ Auto-Calculated] 100% Sheet-Reconciled Engine'],
      'bom': [
        {
          'sku': sku,
          'itemName': name,
          'category': 'Controller',
          'specification': 'Controller',
          'make': 'SAARK',
          'quantity': 1,
          'unitPrice': 19500.0,
          'totalPrice': 19500.0,
        },
      ],
      'pricing': {
        'totalMaterialCost': mat,
        'laborCost': lab,
        'basePanelCost': base,
        'customerAdjustmentPercent': marginPct,
        'customerAdjustmentAmount': adj,
        'grandTotal': double.parse((base + adj).toStringAsFixed(2)),
      },
    };
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('BoosterPumpCalculatorWorkspaceView syncs FLC with HP without controller override inputs', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final panelRepo = FakeCalculatorPanelRepository();
    final custRepo = FakeCalculatorCustomersRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          panelRepositoryProvider.overrideWithValue(panelRepo),
          customersRepositoryProvider.overrideWithValue(custRepo),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: BoosterPumpCalculatorWorkspaceView(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Controller Selection:'), findsNothing);
    expect(find.text('Active Controller:'), findsNothing);
    expect(find.text('Auto (Sheet Rule)'), findsNothing);
    expect(panelRepo.capturedPayloads.isNotEmpty, isTrue);
    expect(panelRepo.capturedPayloads.last.containsKey('controller_sku'), isFalse);

    // Edit Pump HP (text field currently holding '20') -> '5' and verify Pump Current syncs to '10.0'
    final hpField = find.widgetWithText(TextField, '20');
    expect(hpField, findsOneWidget);
    await tester.enterText(hpField, '5');
    await tester.pumpAndSettle();

    expect(panelRepo.capturedPayloads.last['pump_hp'], 5.0);
    expect(panelRepo.capturedPayloads.last['pump_current'], 10.0);
    expect(panelRepo.capturedPayloads.last.containsKey('controller_sku'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Rapid input changes preserve latest calculation, search filters BOM, and Price List modal reflects Rs.400 formula', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final panelRepo = FakeCalculatorPanelRepository();
    final custRepo = FakeCalculatorCustomersRepository();

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          panelRepositoryProvider.overrideWithValue(panelRepo),
          customersRepositoryProvider.overrideWithValue(custRepo),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: BoosterPumpCalculatorWorkspaceView(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Simulate out-of-order responses: 50 HP resolves slower (80ms) than subsequent 7.5 HP (10ms)
    panelRepo.delayMsByHp = {50.0: 80, 7.5: 10};
    final hpField = find.widgetWithText(TextField, '20');
    await tester.enterText(hpField, '50');
    await tester.pump(const Duration(milliseconds: 5));
    await tester.enterText(find.widgetWithText(TextField, '50'), '7.5');
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    // Even after 50 HP slow response completes, latest 7.5 HP grand total (72,477.76) must remain displayed
    expect(find.textContaining('72,477.76'), findsWidgets);

    // Search filter narrows BOM table cleanly
    expect(find.text('AIPCU HMI CONTROLLER MULTIVFD'), findsOneWidget);
    final searchField = find.widgetWithText(TextField, 'Filter SKU, component...');
    await tester.enterText(searchField, 'NONEXISTENT_ITEM_XYZ');
    await tester.pumpAndSettle();
    expect(find.text('AIPCU HMI CONTROLLER MULTIVFD'), findsNothing);
    await tester.enterText(find.widgetWithText(TextField, 'NONEXISTENT_ITEM_XYZ'), '');
    await tester.pumpAndSettle();
    expect(find.text('AIPCU HMI CONTROLLER MULTIVFD'), findsOneWidget);

    // Open Price List modal and verify updated Rs.400 formula text
    await tester.tap(find.text('Price List'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rs.400'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });
}
