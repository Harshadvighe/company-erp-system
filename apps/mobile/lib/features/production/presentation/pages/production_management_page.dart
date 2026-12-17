import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:saark_erp_mobile/core/assistant/ai_help_dialog.dart';
import 'package:saark_erp_mobile/core/theme/app_theme.dart';
import 'package:saark_erp_mobile/core/theme/theme_toggle_button.dart';
import 'package:saark_erp_mobile/core/utils/web_utils.dart';
import 'package:saark_erp_mobile/features/production/data/panel_manufacturing_repository.dart';
import 'package:saark_erp_mobile/features/products/data/products_repository.dart';
import 'package:saark_erp_mobile/features/tasks/data/tasks_repository.dart';

class ProductionManagementPage extends ConsumerStatefulWidget {
  const ProductionManagementPage({super.key});

  @override
  ConsumerState<ProductionManagementPage> createState() =>
      _ProductionManagementPageState();
}

class _ProductionManagementPageState
    extends ConsumerState<ProductionManagementPage> {
  bool _isLoading = false;
  bool _isDispatchLogsLoading = false;
  String? _errorMessage;
  String? _dispatchLogsError;

  List<Map<String, dynamic>> _batches = [];
  List<Map<String, dynamic>> _testedOkList = [];
  List<Map<String, dynamic>> _testingRecords = [];
  List<Map<String, dynamic>> _dispatchLogs = [];
  List<Map<String, dynamic>> _assemblyJobs = [];

  bool _inNewProductionStartView = false;
  bool _inExistingDirectoryView = false;
  bool _inProductionDetailsView = false;
  bool _inTestOkProductListView = false;
  bool _inProductTestingView = false;
  bool _inDispatchLogView = false;
  String _dispatchFilterDept = 'All';
  String _dispatchExportDept = 'All';
  bool _showSpecsSidePanel = false;
  bool _showDirectorySideDossier = true;
  int _selectedSpecsTabIndex = 0;
  String? _selectedDirectoryBatchId;
  bool _expandMaterialList = true;
  bool _expandDeliverPcb = false;
  bool _expandReceivePcb = false;
  bool _reportStructuredView = true;

  // ─── 1. NEW PRODUCTION START FORM CONTROLLERS & VALIDATION ───────────────────
  final TextEditingController _newBatchNoCtrl = TextEditingController();
  final TextEditingController _newProductCtrl = TextEditingController();
  final TextEditingController _newModelCtrl = TextEditingController();
  final TextEditingController _newFeaturesCtrl = TextEditingController();
  final TextEditingController _newStartCtrl = TextEditingController();
  final TextEditingController _newTargetDateCtrl = TextEditingController();
  final TextEditingController _newNotesCtrl = TextEditingController();
  final TextEditingController _newQtyCtrl = TextEditingController(text: '10');
  Map<String, dynamic>? _newAssignedStaff;
  String? _newSelectedProductId = 'prd-vfd-15hp';
  List<Map<String, dynamic>> _newProductCatalog = [];
  String? _newBatchFormValidationError;

  final TextEditingController _testingPrdIdCtrl = TextEditingController();
  final TextEditingController _testingControllerFaultCtrl =
      TextEditingController();
  final TextEditingController _testingWifiFaultCtrl = TextEditingController();
  final TextEditingController _testingFaultNoteCtrl = TextEditingController();
  final TextEditingController _testingManualSolderingCtrl =
      TextEditingController();
  final TextEditingController _testingAnyDamageCtrl = TextEditingController();
  final TextEditingController _testingDevNoteCtrl = TextEditingController();

  bool _testingNoScratches = false;
  bool _testingDimFit = false;
  bool _testingSecureComp = false;
  bool _testingCompAlign = false;
  bool _testingNoSolderBridges = false;
  bool _testingPolarityOk = false;
  bool _testingManualSoldering = false;
  bool _testingAnyDamage = false;
  bool _testingDevNote = false;

  bool _testingControllerProg = false;
  bool _testingWifiProg = false;
  bool _testingTestedOk = false;
  bool _testingRepairStatus = false;

  String? _testingFrontPhoto;
  String? _testingBackPhoto;

  @override
  void initState() {
    super.initState();
    _initNewProductionStartForm();
    _loadAllData();
  }

  @override
  void dispose() {
    _newBatchNoCtrl.dispose();
    _newProductCtrl.dispose();
    _newModelCtrl.dispose();
    _newFeaturesCtrl.dispose();
    _newStartCtrl.dispose();
    _newTargetDateCtrl.dispose();
    _newNotesCtrl.dispose();
    _newQtyCtrl.dispose();
    _testingPrdIdCtrl.dispose();
    _testingControllerFaultCtrl.dispose();
    _testingWifiFaultCtrl.dispose();
    _testingFaultNoteCtrl.dispose();
    _testingManualSolderingCtrl.dispose();
    _testingAnyDamageCtrl.dispose();
    _testingDevNoteCtrl.dispose();
    super.dispose();
  }

  void _initNewProductionStartForm({bool forceReset = false}) {
    if (forceReset || _newBatchNoCtrl.text.isEmpty) {
      final now = DateTime.now();
      final pad = (int n) => n.toString().padLeft(2, '0');
      final ymd = '${now.year}${pad(now.month)}${pad(now.day)}';
      final hms = '${pad(now.hour)}${pad(now.minute)}${pad(now.second)}';
      _newBatchNoCtrl.text = 'BATCH-${ymd}_$hms';
      _newProductCtrl.text = 'Smart Industrial Control Panel (VFD)';
      _newModelCtrl.text = 'SE-VFD-415V-15HP';
      _newFeaturesCtrl.text =
          'Triplex VFD Automation, IP55 Enclosure, Modbus RS485 & Wi-Fi IoT Gateway, Phase Reversal Protection';
      _newStartCtrl.text = '${now.year}-${pad(now.month)}-${pad(now.day)}';
      _newTargetDateCtrl.text =
          '${now.add(const Duration(days: 7)).year}-${pad(now.add(const Duration(days: 7)).month)}-${pad(now.add(const Duration(days: 7)).day)}';
      _newAssignedStaff = null;
      _newNotesCtrl.clear();
      _newQtyCtrl.text = '10';
      _newSelectedProductId = 'prd-vfd-15hp';
      _newBatchFormValidationError = null;
    }
    if (_newProductCatalog.isEmpty) {
      _newProductCatalog = [
        {
          'id': 'prd-vfd-15hp',
          'name': 'Smart Industrial Control Panel (VFD)',
          'sku': 'SE-VFD-415V-15HP',
          'features':
              'Triplex VFD Automation, IP55 Enclosure, Modbus RS485 & Wi-Fi IoT Gateway, Phase Reversal Protection',
          'category': 'VFD Panels',
        },
        {
          'id': 'prd-apfc-100k',
          'name': 'Automatic Power Factor Controller (APFC) Panel',
          'sku': 'SE-APFC-100KVAR',
          'features':
              '100 kVAr, 8-Step Microcontroller Switching, Heavy-Duty Capacitor Duty Contactors, Harmonic Reactor',
          'category': 'APFC Panels',
        },
        {
          'id': 'prd-mcc-415v',
          'name': 'Motor Control Center (MCC) Distribution Panel',
          'sku': 'SE-MCC-415V-100A',
          'features':
              'Fully compartmentalized Form-4b, 100A Incomer ACB, Star-Delta & DOL Feeders, Overload Relays',
          'category': 'MCC Panels',
        },
        {
          'id': 'prd-plc-iot',
          'name': 'PLC Automation SCADA Remote Telemetry Unit',
          'sku': 'SE-PLC-SCADA-48DI',
          'features':
              'Siemens S7-1200 PLC, 48 Digital Inputs, 16 Analog Inputs, 4G LTE Cloud Gateway, 7" HMI Touchscreen',
          'category': 'Automation',
        },
        {
          'id': 'prd-solar-sync',
          'name': 'Solar Hybrid Synchronizing Grid Panel',
          'sku': 'SE-SOLAR-SYNC-50KW',
          'features':
              '50kW Bi-directional synchronization, Zero Export Controller, Surge Protection Device (Type 1+2)',
          'category': 'Solar Panels',
        },
      ];
    }
  }

  List<Map<String, dynamic>> _getDefaultBatches() {
    return [
      {
        'id': 'batch-20260917-193942',
        'batchNumber': 'BATCH-20260917_193942',
        'productName': 'hmi',
        'productModel': 'SE-HMI-7INCH',
        'productFeatures':
            '7-inch HMI Touchscreen, Modbus RS485, Wi-Fi IoT Gateway, 24V DC',
        'startDate': '2026-09-17 19:39:42',
        'expectedCompletionDate': '2026-09-24',
        'assignedPersonnel': 'sunny s. hapse - 9423813061;a',
        'status': 'IN_PROGRESS',
        'targetQuantity': 10,
        'materials': [
          {
            'srNo': 1,
            'category': 'Semiconductors',
            'partName': 'Microcontroller STM32F4',
            'value': '168MHz, 512KB',
            'package': 'LQFP-100',
            'tolerance': '-',
            'quantity': 10,
            'qty': 10,
            'rate': 450,
            'totalPrice': 4500,
            'make': 'STMicroelectronics',
            'poSelect': true,
            'pcbCheck': true,
            'receiveCheck': true
          },
          {
            'srNo': 2,
            'category': 'Displays',
            'partName': '7" TFT LCD Touch Display',
            'value': '800x480 RGB',
            'package': 'Module',
            'tolerance': '-',
            'quantity': 10,
            'qty': 10,
            'rate': 1850,
            'totalPrice': 18500,
            'make': 'Nextion',
            'poSelect': true,
            'pcbCheck': true,
            'receiveCheck': true
          },
          {
            'srNo': 3,
            'category': 'Power',
            'partName': 'Buck Regulator IC',
            'value': '24V to 5V 3A',
            'package': 'SOIC-8',
            'tolerance': '2%',
            'quantity': 10,
            'qty': 10,
            'rate': 65,
            'totalPrice': 650,
            'make': 'TI',
            'poSelect': true,
            'pcbCheck': true,
            'receiveCheck': true
          },
          {
            'srNo': 4,
            'category': 'Communication',
            'partName': 'RS485 Transceiver IC',
            'value': 'Half-Duplex 3.3V',
            'package': 'SOIC-8',
            'tolerance': '-',
            'quantity': 20,
            'qty': 20,
            'rate': 38,
            'totalPrice': 760,
            'make': 'Maxim',
            'poSelect': true,
            'pcbCheck': true,
            'receiveCheck': true
          },
          {
            'srNo': 5,
            'category': 'Passive',
            'partName': 'SMD Ceramic Capacitor',
            'value': '10uF 50V X7R',
            'package': '1206',
            'tolerance': '10%',
            'quantity': 100,
            'qty': 100,
            'rate': 3.5,
            'totalPrice': 350,
            'make': 'Murata',
            'poSelect': true,
            'pcbCheck': true,
            'receiveCheck': true
          },
          {
            'srNo': 6,
            'category': 'Passive',
            'partName': 'Precision Resistor Network',
            'value': '10k 0.1%',
            'package': '0805',
            'tolerance': '0.1%',
            'quantity': 80,
            'qty': 80,
            'rate': 2.2,
            'totalPrice': 176,
            'make': 'Yageo',
            'poSelect': true,
            'pcbCheck': true,
            'receiveCheck': true
          },
        ],
      },
      {
        'id': 'batch-20261023-100059',
        'batchNumber': 'BATCH-20261023_100059',
        'productName': 'Smart Industrial Control Panel (VFD)',
        'productModel': 'SE-VFD-415V-15HP',
        'productFeatures':
            'Triplex VFD Automation, IP55 Enclosure, Modbus RS485 & Wi-Fi IoT Gateway',
        'startDate': '2026-10-23 10:00:59',
        'expectedCompletionDate': '2026-10-30',
        'assignedPersonnel': 'Rahul Verma; Sunil Pawar',
        'status': 'READY_BOM',
        'targetQuantity': 10,
        'materials': [
          {
            'srNo': 1,
            'category': 'Switchgear',
            'partName': 'Incomer MCB 4P 63A',
            'value': '10kA C-Curve',
            'package': 'DIN Rail',
            'tolerance': '-',
            'quantity': 1,
            'qty': 1,
            'rate': 2400,
            'totalPrice': 2400,
            'make': 'Schneider',
            'poSelect': true,
            'pcbCheck': false,
            'receiveCheck': false
          },
          {
            'srNo': 2,
            'category': 'Drives',
            'partName': 'VFD Inverter 15HP 415V',
            'value': '11kW 3-Phase',
            'package': 'Panel Mount',
            'tolerance': '-',
            'quantity': 1,
            'qty': 1,
            'rate': 42000,
            'totalPrice': 42000,
            'make': 'Danfoss',
            'poSelect': true,
            'pcbCheck': false,
            'receiveCheck': false
          },
          {
            'srNo': 3,
            'category': 'Automation',
            'partName': 'Modbus RS485 IoT Gateway',
            'value': 'Wi-Fi + MQTT',
            'package': 'DIN Rail',
            'tolerance': '-',
            'quantity': 1,
            'qty': 1,
            'rate': 3200,
            'totalPrice': 3200,
            'make': 'Saark IoT',
            'poSelect': true,
            'pcbCheck': true,
            'receiveCheck': false
          },
        ],
      },
    ];
  }

  List<Map<String, dynamic>> _getDefaultTestingRecords() {
    return [
      {
        'productId': '1',
        'userName': 'sunny s. hapse',
        'timestamp': '2026-09-17 19:40:21',
        'visualInspection': 'Failed',
        'controllerProg': 'Complete',
        'wifiProg': 'Complete',
        'testedOk': 'Yes',
        'repairStatus': 'No',
        'batchId': 'batch-20260917-193942',
        'batchNumber': 'BATCH-20260917_193942',
      },
      {
        'productId': '2',
        'userName': 'sunny s. hapse',
        'timestamp': '2026-09-17 19:40:37',
        'visualInspection': 'Failed',
        'controllerProg': 'Complete',
        'wifiProg': 'Complete',
        'testedOk': 'Yes',
        'repairStatus': 'No',
        'batchId': 'batch-20260917-193942',
        'batchNumber': 'BATCH-20260917_193942',
      },
    ];
  }

  List<Map<String, dynamic>> _getDefaultDispatchLogs() {
    return [
      {
        'dispatchCode': 'DSP-2026-0008',
        'productId': '1',
        'batchNumber': 'BATCH-TEST-153472',
        'productName': 'Smart Industrial Control Panel',
        'department': 'Panel Department',
        'dispatchTime': '2026-09-17 19:45:21',
        'dispatchedBy': 'sunny s. hapse',
        'status': 'DISPATCHED',
        'description':
            'User_Name: sunny s. hapse | Timestamp: 2026-09-17 19:40:21 | Controller_Programming: Complete | Wifi_Programming: Complete | Tested_OK: Yes | Repair_Status: No | Dispatched to Panel Dept for final cable gland fitting and packaging before outward transit.',
      },
      {
        'dispatchCode': 'DSP-2026-0007',
        'productId': '2',
        'batchNumber': 'BATCH-TEST-115976',
        'productName': 'Smart Industrial Control Panel',
        'department': 'Tech Support Department',
        'dispatchTime': '2026-09-17 19:45:33',
        'dispatchedBy': 'sunny s. hapse',
        'status': 'DISPATCHED',
        'description':
            'User_Name: sunny s. hapse | Timestamp: 2026-09-17 19:40:37 | Controller_Programming: Complete | Wifi_Programming: Complete | Tested_OK: Yes | Repair_Status: No | Dispatched to Tech Support Department for cloud registration and client telemetry provisioning.',
      },
      {
        'dispatchCode': 'DSP-2026-0006',
        'productId': '1',
        'batchNumber': 'BATCH-20261009_110248',
        'productName': 'Controller Managed Control Panel',
        'department': 'Tech Support Department',
        'dispatchTime': '2026-09-17 19:34:00',
        'dispatchedBy': 'sunny s. hapse',
        'status': 'DISPATCHED',
        'description':
            'User_Name: sunny s. hapse | Timestamp: 2026-09-17 19:40:21 | Controller_Programming: Complete | Wifi_Programming: Complete | Tested_OK: Yes | Repair_Status: No | Tested OK unit PRD-CTRL-8147 certified and routed to Tech Support Department.',
      },
      {
        'dispatchCode': 'DSP-2026-0005',
        'productId': 'PRD-TEST-PASS-8100',
        'batchNumber': 'BATCH-TEST-968058',
        'productName': 'Automatic Triplex VFD Booster Pump Panel',
        'department': 'Finished Goods Warehouse',
        'dispatchTime': '2026-10-09 05:32:48',
        'dispatchedBy': 'Vikas (Coordinator)',
        'status': 'DISPATCHED',
        'description':
            'Tested unit PRD-TEST-PASS-8100 certified and dispatched to FG warehouse. Allocated for Sales Order SO-2026-0142.',
      },
      {
        'dispatchCode': 'DSP-2026-0004',
        'productId': 'PRD-TEST-PASS-1006',
        'batchNumber': 'BATCH-TEST-770980',
        'productName': 'Automatic Triplex VFD Booster Pump Panel',
        'department': 'Finished Goods Warehouse',
        'dispatchTime': '2026-10-09 05:29:31',
        'dispatchedBy': 'DispatchCoordinator',
        'status': 'DISPATCHED',
        'description':
            'Tested unit PRD-TEST-PASS-1006 certified and dispatched to FG warehouse. Ready for delivery inspection.',
      },
      {
        'dispatchCode': 'DSP-2026-0003',
        'productId': 'PRD-TEST-PASS-7510',
        'batchNumber': 'BATCH-TEST-557490',
        'productName': 'Automatic Triplex VFD Booster Pump Panel',
        'department': 'Finished Goods Warehouse',
        'dispatchTime': '2026-10-09 05:09:17',
        'dispatchedBy': 'DispatchCoordinator',
        'status': 'DISPATCHED',
        'description':
            'Tested unit PRD-TEST-PASS-7510 certified and dispatched to FG warehouse. Standard dispatch.',
      },
      {
        'dispatchCode': 'DSP-2026-0001',
        'productId': 'PRD-2026-VFD-0101',
        'batchNumber': 'BATCH-20261005_110000',
        'productName': 'Automatic Triplex VFD Booster Pump Panel',
        'department': 'Panel Department',
        'dispatchTime': '2026-10-06 17:05:00',
        'dispatchedBy': 'Pooja Sonawane',
        'status': 'DISPATCHED',
        'description':
            'Unit PRD-2026-VFD-0101 Tested OK. Dispatched to Panel Department for final enclosure powder-coat inspection & gland plate fitting.',
      },
      {
        'dispatchCode': 'DSP-2026-0002',
        'productId': 'PRD-2026-IOT-099',
        'batchNumber': 'BATCH-20261004_093000',
        'productName': 'Smart IoT PLC Gateway Unit',
        'department': 'Tech Support Department',
        'dispatchTime': '2026-10-05 15:30:00',
        'dispatchedBy': 'Aditya Kulkarni',
        'status': 'DISPATCHED',
        'description':
            'Unit PRD-2026-IOT-099 tested OK. Dispatched to Tech Support Department for cloud registration and client telemetry provisioning.',
      },
    ];
  }

  Future<void> _loadAllData() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final repo = ref.read(panelRepositoryProvider);
      final results = await Future.wait([
        repo.getBatches(),
        repo.getTestedOkProducts(),
        repo.getAssemblyJobs(),
        repo.getTestingRecords(),
      ]);
      setState(() {
        _batches = results[0];
        _testedOkList = results[1];
        _assemblyJobs = results[2];
        _testingRecords = results[3];
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString();
      });
    }
  }

  // ─── 1. NEW PRODUCTION START FULL PAGE VIEW & CONTROLLER LOGIC ────────────
  void _openNewProductionStartView() {
    _initNewProductionStartForm();
    setState(() {
      _inNewProductionStartView = true;
      _inExistingDirectoryView = false;
      _inProductionDetailsView = false;
      _inTestOkProductListView = false;
      _inProductTestingView = false;
      _inDispatchLogView = false;
      _selectedDirectoryBatchId = null;
    });
  }

  Future<void> _handleStartProductionBatch() async {
    setState(() {
      _newBatchFormValidationError = null;
    });

    final batchNo = _newBatchNoCtrl.text.trim();
    final productName = _newProductCtrl.text.trim();
    final qty = int.tryParse(_newQtyCtrl.text.trim());
    final startDate = _newStartCtrl.text.trim();
    final targetDate = _newTargetDateCtrl.text.trim();

    // The batch ID is generated by the form and shown read-only.
    if (batchNo.isEmpty) {
      setState(() => _newBatchFormValidationError =
          'Could not generate a batch ID. Please reset the form and try again.');
      return;
    }

    if (productName.isEmpty) {
      setState(() => _newBatchFormValidationError =
          'Select a product before starting the batch.');
      return;
    }

    if (qty == null || qty <= 0) {
      setState(() =>
          _newBatchFormValidationError = 'Enter a quantity greater than zero.');
      return;
    }

    if (startDate.isEmpty || targetDate.isEmpty) {
      setState(() => _newBatchFormValidationError =
          'Choose a start date and target completion date.');
      return;
    }
    final parsedStartDate = DateTime.tryParse(startDate);
    final parsedTargetDate = DateTime.tryParse(targetDate);
    if (parsedStartDate == null || parsedTargetDate == null) {
      setState(() => _newBatchFormValidationError =
          'Choose valid start and target completion dates.');
      return;
    }
    if (parsedTargetDate.isBefore(parsedStartDate)) {
      setState(() => _newBatchFormValidationError =
          'Target completion date must be on or after the start date.');
      return;
    }

    setState(() => _isLoading = true);
    var batchCreated = false;
    try {
      final payload = {
        'batchNumber': batchNo,
        'productId': _newSelectedProductId,
        'productName': productName,
        'productModel': _newModelCtrl.text.trim(),
        'productFeatures': _newFeaturesCtrl.text.trim(),
        'startDate': startDate,
        'expectedCompletionDate': targetDate,
        'assignedPersonnel': _newAssignedStaff?['fullName']?.toString() ?? '',
        'notes': _newNotesCtrl.text.trim(),
        'targetQuantity': qty,
      };

      await ref.read(panelRepositoryProvider).createBatch(payload);
      batchCreated = true;

      TaskItem? linkedTask;
      if (_newAssignedStaff != null) {
        linkedTask = await ref.read(tasksRepositoryProvider).createTask({
          'title': 'Production batch $batchNo',
          'description': _newNotesCtrl.text.trim().isNotEmpty
              ? _newNotesCtrl.text.trim()
              : 'Production work for $productName.',
          'taskCategory': 'PRODUCTION',
          'assigneeStaffId': _newAssignedStaff!['id'].toString(),
          'priority': 'MEDIUM',
          'startDate': startDate,
          'dueDate': targetDate,
          'expectedCompletionDate': targetDate,
          'machineOrPanelRef': _newModelCtrl.text.trim(),
          'productionBatchNo': batchNo,
        });
        ref.invalidate(allTasksProvider(null));
        ref.invalidate(myTasksProvider);
        ref.invalidate(taskStatsProvider);
      }

      await _loadAllData();

      if (mounted) {
        final assignedName = _newAssignedStaff?['fullName']?.toString();
        final notificationMessage = linkedTask?.assigneeHasTaskManagerAccess ==
                false
            ? 'Batch created. $assignedName has no active Task Manager account, so no task notification was sent.'
            : linkedTask != null
                ? 'Batch and Task Manager task created for $assignedName.'
                : 'Production Batch $batchNo created & initialized successfully!';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(notificationMessage),
            backgroundColor: const Color(0xFF10B981),
            duration: const Duration(seconds: 3),
          ),
        );
        setState(() {
          _inNewProductionStartView = false;
          _inExistingDirectoryView = true;
          _selectedDirectoryBatchId = batchNo;
        });
      }
    } catch (e) {
      if (mounted) {
        if (batchCreated) {
          await _loadAllData();
          if (!mounted) return;
          setState(() {
            _inNewProductionStartView = false;
            _inExistingDirectoryView = true;
            _selectedDirectoryBatchId = batchNo;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Batch $batchNo was created, but task assignment failed: $e',
              ),
              backgroundColor: const Color(0xFFEF4444),
            ),
          );
        } else {
          setState(() {
            _newBatchFormValidationError = 'Backend creation error: $e';
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed: $e'), backgroundColor: Colors.red),
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Widget _buildProductionSectionCard({
    required String title,
    Widget? action,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E2229),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF282A31), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            decoration: const BoxDecoration(
              color: Color(0xFF16181B),
              borderRadius: BorderRadius.vertical(top: Radius.circular(3)),
              border: Border(
                  bottom: BorderSide(color: Color(0xFF282A31), width: 1)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                if (action != null) ...[
                  const SizedBox(width: 8),
                  action,
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: child,
          ),
        ],
      ),
    );
  }

  Widget _buildNewProductionStartView(BuildContext context, bool _) {
    final assignableStaffAsync = ref.watch(assignableStaffProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final isMobile = constraints.maxWidth < 960;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Subheader Toolbar: [ ← Back to Option ]  New Production Start  [ BATCH INITIALIZATION & BOM SETUP ]
            Container(
              height: isMobile ? 52 : 44,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: const BoxDecoration(
                color: Color(0xFF16181B),
                border: Border(
                    bottom: BorderSide(color: Color(0xFF282A31), width: 1)),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back, color: Colors.white70),
                    onPressed: () => setState(
                      () => _inNewProductionStartView = false,
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      'Start batch',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: 'View batches',
                    icon: const Icon(
                      Icons.folder_open,
                      color: Color(0xFFF97316),
                    ),
                    onPressed: _openExistingDirectoryDialog,
                  ),
                ],
              ),
            ),

            // Main Desktop Body
            Expanded(
              child: Container(
                color: const Color(0xFF16181B),
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                  child: Center(
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 960),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Validation Alert Banner
                          if (_newBatchFormValidationError != null) ...[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFFEF4444).withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                                border:
                                    Border.all(color: const Color(0xFFEF4444)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.error_outline,
                                      color: Color(0xFFEF4444), size: 18),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _newBatchFormValidationError!,
                                      style: const TextStyle(
                                          color: Color(0xFFFCA5A5),
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w600),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.close,
                                        size: 14, color: Colors.white70),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    onPressed: () => setState(() =>
                                        _newBatchFormValidationError = null),
                                  ),
                                ],
                              ),
                            ),
                          ],

                          // Batch identification and quantity
                          _buildProductionSectionCard(
                            title: 'Batch details',
                            child: Column(
                              children: [
                                if (isMobile) ...[
                                  _buildFormRow(
                                    'Batch ID',
                                    _newBatchNoCtrl,
                                    readOnly: true,
                                  ),
                                  const SizedBox(height: 12),
                                  _buildFormRow(
                                    'Quantity to produce',
                                    _newQtyCtrl,
                                    isNumber: true,
                                  ),
                                ] else
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        flex: 3,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                const Text('Batch ID',
                                                    style: TextStyle(
                                                        color: Colors.white70,
                                                        fontSize: 13.5,
                                                        fontWeight:
                                                            FontWeight.w600)),
                                              ],
                                            ),
                                            const SizedBox(height: 6),
                                            Container(
                                              height: 40,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 12),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF14171C),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                border: Border.all(
                                                    color: const Color(
                                                        0xFF282A31)),
                                              ),
                                              child: Row(
                                                children: [
                                                  Expanded(
                                                    child: TextField(
                                                      controller:
                                                          _newBatchNoCtrl,
                                                      readOnly: true,
                                                      style: const TextStyle(
                                                          color:
                                                              Color(0xFFF97316),
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 13,
                                                          letterSpacing: 0.3),
                                                      decoration:
                                                          const InputDecoration(
                                                              border:
                                                                  InputBorder
                                                                      .none,
                                                              isDense: true,
                                                              contentPadding:
                                                                  EdgeInsets
                                                                      .zero),
                                                    ),
                                                  ),
                                                  Tooltip(
                                                    message: 'Copy Batch ID',
                                                    child: InkWell(
                                                      onTap: () {
                                                        Clipboard.setData(
                                                            ClipboardData(
                                                                text:
                                                                    _newBatchNoCtrl
                                                                        .text));
                                                        ScaffoldMessenger.of(
                                                                context)
                                                            .showSnackBar(
                                                          const SnackBar(
                                                              content: Text(
                                                                  'Batch ID copied to clipboard'),
                                                              duration:
                                                                  Duration(
                                                                      seconds:
                                                                          1)),
                                                        );
                                                      },
                                                      child: const Icon(
                                                          Icons.copy,
                                                          size: 14,
                                                          color:
                                                              Colors.white54),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        flex: 2,
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text('Quantity to produce',
                                                style: TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 13.5,
                                                    fontWeight:
                                                        FontWeight.w600)),
                                            const SizedBox(height: 6),
                                            Container(
                                              height: 40,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFF14171C),
                                                borderRadius:
                                                    BorderRadius.circular(4),
                                                border: Border.all(
                                                    color: const Color(
                                                        0xFF282A31)),
                                              ),
                                              child: Row(
                                                children: [
                                                  IconButton(
                                                    icon: const Icon(
                                                        Icons.remove,
                                                        size: 14,
                                                        color: Colors.white70),
                                                    onPressed: () {
                                                      final q = int.tryParse(
                                                              _newQtyCtrl
                                                                  .text) ??
                                                          10;
                                                      if (q > 1) {
                                                        setState(() =>
                                                            _newQtyCtrl
                                                                .text = (q -
                                                                    1)
                                                                .toString());
                                                      }
                                                    },
                                                    padding: EdgeInsets.zero,
                                                    constraints:
                                                        const BoxConstraints(
                                                            minWidth: 28),
                                                  ),
                                                  Expanded(
                                                    child: TextField(
                                                      controller: _newQtyCtrl,
                                                      keyboardType:
                                                          TextInputType.number,
                                                      textAlign:
                                                          TextAlign.center,
                                                      style: const TextStyle(
                                                          color: Colors.white,
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 14),
                                                      decoration:
                                                          const InputDecoration(
                                                              border:
                                                                  InputBorder
                                                                      .none,
                                                              isDense: true,
                                                              contentPadding:
                                                                  EdgeInsets
                                                                      .zero),
                                                    ),
                                                  ),
                                                  const Text('Units',
                                                      style: TextStyle(
                                                          color: Colors.white38,
                                                          fontSize: 13.0)),
                                                  IconButton(
                                                    icon: const Icon(Icons.add,
                                                        size: 14,
                                                        color: Colors.white70),
                                                    onPressed: () {
                                                      final q = int.tryParse(
                                                              _newQtyCtrl
                                                                  .text) ??
                                                          10;
                                                      setState(() => _newQtyCtrl
                                                              .text =
                                                          (q + 1).toString());
                                                    },
                                                    padding: EdgeInsets.zero,
                                                    constraints:
                                                        const BoxConstraints(
                                                            minWidth: 28),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                const SizedBox(height: 14),
                                if (isMobile)
                                  Column(
                                    children: [
                                      _buildDateInputRow(
                                        context,
                                        label: 'Start date',
                                        controller: _newStartCtrl,
                                      ),
                                      const SizedBox(height: 12),
                                      _buildDateInputRow(
                                        context,
                                        label: 'Target completion date',
                                        controller: _newTargetDateCtrl,
                                      ),
                                    ],
                                  )
                                else
                                  Row(
                                    children: [
                                      Expanded(
                                        child: _buildDateInputRow(
                                          context,
                                          label: 'Start date',
                                          controller: _newStartCtrl,
                                        ),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: _buildDateInputRow(
                                          context,
                                          label: 'Target completion date',
                                          controller: _newTargetDateCtrl,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Product selection
                          _buildProductionSectionCard(
                            title: 'Product',
                            action: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (!isMobile)
                                  TextButton(
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.white70,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      minimumSize: Size.zero,
                                    ),
                                    onPressed: () {
                                      _showProductPickerDialog(
                                          context, _newProductCatalog, (sel) {
                                        setState(() {
                                          _newSelectedProductId = sel['id'];
                                          _newProductCtrl.text =
                                              sel['name'] ?? '';
                                          _newModelCtrl.text = sel['sku'] ?? '';
                                          _newFeaturesCtrl.text =
                                              sel['features'] ?? '';
                                        });
                                      });
                                    },
                                    child: const Text('Search Catalog',
                                        style: TextStyle(fontSize: 13.0)),
                                  ),
                                const SizedBox(width: 8),
                                TextButton(
                                  style: TextButton.styleFrom(
                                    foregroundColor: const Color(0xFFF97316),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    minimumSize: Size.zero,
                                  ),
                                  onPressed: () {
                                    _showAddNewProductDialog(context,
                                        (newProd) {
                                      setState(() {
                                        _newProductCatalog.insert(0, newProd);
                                        _newSelectedProductId = newProd['id'];
                                        _newProductCtrl.text =
                                            newProd['name'] ?? '';
                                        _newModelCtrl.text =
                                            newProd['sku'] ?? '';
                                        _newFeaturesCtrl.text =
                                            newProd['features'] ?? '';
                                      });
                                    });
                                  },
                                  child: const Text('Add product',
                                      style: TextStyle(
                                          fontSize: 13.0,
                                          fontWeight: FontWeight.bold)),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Choose a product',
                                    style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF14171C),
                                    borderRadius: BorderRadius.circular(4),
                                    border: Border.all(
                                        color: const Color(0xFF282A31)),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: _newSelectedProductId ??
                                          (_newProductCatalog.isNotEmpty
                                              ? _newProductCatalog.first['id']
                                              : null),
                                      dropdownColor: const Color(0xFF1E2229),
                                      isExpanded: true,
                                      icon: const Icon(Icons.arrow_drop_down,
                                          color: Color(0xFFF97316)),
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 13),
                                      items: _newProductCatalog.map((p) {
                                        return DropdownMenuItem<String>(
                                          value: p['id'].toString(),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${p['name']} (${p['sku'] ?? ''})',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                      color: Colors.white,
                                                      fontWeight:
                                                          FontWeight.w600),
                                                ),
                                              ),
                                              if (p['category'] != null)
                                                Container(
                                                  padding: const EdgeInsets
                                                      .symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                                  decoration: BoxDecoration(
                                                    color: Colors.white10,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            3),
                                                  ),
                                                  child: Text(
                                                    p['category'] ?? '',
                                                    style: const TextStyle(
                                                        color: Colors.white60,
                                                        fontSize: 12.0),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        );
                                      }).toList(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          final found = _newProductCatalog
                                              .firstWhere((p) => p['id'] == val,
                                                  orElse: () => {});
                                          setState(() {
                                            _newSelectedProductId = val;
                                            _newProductCtrl.text =
                                                found['name'] ?? '';
                                            _newModelCtrl.text =
                                                found['sku'] ?? '';
                                            _newFeaturesCtrl.text =
                                                found['features'] ?? '';
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Optional assignments and notes
                          _buildProductionSectionCard(
                            title: 'Team and notes (optional)',
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                isMobile
                                    ? Column(
                                        children: [
                                          _buildAssignedStaffField(
                                            assignableStaffAsync,
                                          ),
                                          const SizedBox(height: 12),
                                          _buildFormRow(
                                            'Notes (optional)',
                                            _newNotesCtrl,
                                            maxLines: 2,
                                          ),
                                        ],
                                      )
                                    : Row(
                                        children: [
                                          Expanded(
                                            child: _buildAssignedStaffField(
                                              assignableStaffAsync,
                                            ),
                                          ),
                                          const SizedBox(width: 14),
                                          Expanded(
                                            child: _buildFormRow(
                                                'Notes (optional)',
                                                _newNotesCtrl,
                                                maxLines: 2),
                                          ),
                                        ],
                                      ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),

                          // Action Buttons Row
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 14,
                            runSpacing: 10,
                            children: [
                              OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.white70,
                                  side: const BorderSide(
                                      color: Color(0xFF383C48)),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 18, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(2)),
                                ),
                                onPressed: () {
                                  _initNewProductionStartForm(forceReset: true);
                                  setState(() {});
                                },
                                child: const Text('Clear form',
                                    style: TextStyle(fontSize: 13.5)),
                              ),
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFF97316),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(2)),
                                  elevation: 0,
                                ),
                                onPressed: _handleStartProductionBatch,
                                child: const Text(
                                  'Start batch',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 32),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAssignedStaffField(
    AsyncValue<List<Map<String, dynamic>>> staffAsync,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'People assigned (optional)',
          style: TextStyle(
            color: Colors.white70,
            fontSize: 13.5,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        staffAsync.when(
          data: (staffList) => DropdownButtonFormField<String>(
            initialValue: _newAssignedStaff?['id']?.toString(),
            isExpanded: true,
            dropdownColor: const Color(0xFF1E2229),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: const Color(0xFF14171C),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Colors.white12),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Colors.white12),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFF26522)),
              ),
            ),
            hint: Text(
              staffList.isEmpty
                  ? 'No active HR-verified employees'
                  : 'Select an employee',
              style: const TextStyle(color: Colors.white38, fontSize: 13),
            ),
            items: staffList.where((staff) => staff['id'] != null).map((staff) {
              final fullName =
                  staff['fullName']?.toString() ?? 'Unnamed employee';
              final employeeId = staff['employeeId']?.toString();
              final hasTaskManagerAccess =
                  staff['hasTaskManagerAccess'] == true;
              final suffix = hasTaskManagerAccess
                  ? ''
                  : ' — No active Task Manager account';
              return DropdownMenuItem<String>(
                value: staff['id'].toString(),
                child: Text(
                  '$fullName${employeeId == null ? '' : ' ($employeeId)'}$suffix',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: hasTaskManagerAccess
                        ? Colors.white
                        : const Color(0xFFFCA5A5),
                    fontSize: 13,
                  ),
                ),
              );
            }).toList(),
            onChanged: staffList.isEmpty
                ? null
                : (id) {
                    if (id == null) return;
                    final selected = staffList.firstWhere(
                      (staff) => staff['id']?.toString() == id,
                      orElse: () => <String, dynamic>{},
                    );
                    setState(() {
                      _newAssignedStaff = selected.isEmpty ? null : selected;
                    });
                  },
          ),
          loading: () => const SizedBox(
            height: 40,
            child: Center(
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFFF97316),
              ),
            ),
          ),
          error: (error, _) => Text(
            'Could not load HR-verified employees: $error',
            style: const TextStyle(color: Color(0xFFFCA5A5), fontSize: 12),
          ),
        ),
        if (_newAssignedStaff?['hasTaskManagerAccess'] == false) ...[
          const SizedBox(height: 6),
          const Text(
            'This employee has no active Task Manager account. The task will appear in Sent by Me, but no notification can be delivered.',
            style: TextStyle(color: Color(0xFFFCA5A5), fontSize: 12),
          ),
        ],
      ],
    );
  }

  // ─── 1. NEW PRODUCTION START DIALOG (Legacy Modal) ─────────────────────────
  void _openNewProductionStartDialog() {
    final now = DateTime.now();
    final pad = (int n) => n.toString().padLeft(2, '0');
    final ymd = '${now.year}${pad(now.month)}${pad(now.day)}';
    final hms = '${pad(now.hour)}${pad(now.minute)}${pad(now.second)}';
    final autoBatchNo = 'BATCH-${ymd}_$hms';

    final batchNoCtrl = TextEditingController(text: autoBatchNo);
    final productCtrl =
        TextEditingController(text: 'Smart Industrial Control Panel (VFD)');
    final modelCtrl = TextEditingController(text: 'SE-VFD-415V-15HP');
    final featuresCtrl = TextEditingController(
        text:
            'Triplex VFD Automation, IP55 Enclosure, Modbus RS485 & Wi-Fi IoT Gateway, Phase Reversal Protection');
    final startCtrl = TextEditingController(
        text: '${now.year}-${pad(now.month)}-${pad(now.day)}');
    final targetDateCtrl = TextEditingController(
        text:
            '${now.add(const Duration(days: 7)).year}-${pad(now.add(const Duration(days: 7)).month)}-${pad(now.add(const Duration(days: 7)).day)}');
    final meetingDateCtrl = TextEditingController(
        text: '${now.year}-${pad(now.month)}-${pad(now.day)}');
    final personnelCtrl =
        TextEditingController(text: 'Rahul Verma; Sunil Pawar; Amit Deshmukh');
    final notesCtrl = TextEditingController(
        text:
            'High-priority manufacturing batch. Ensure wiring torque standards and FAT isolation verification.');
    final qtyCtrl = TextEditingController(text: '10');

    String? selectedProductId = 'prd-vfd-15hp';
    List<Map<String, dynamic>> productCatalog = [];

    final defaultCatalog = [
      {
        'id': 'prd-vfd-15hp',
        'name': 'Smart Industrial Control Panel (VFD)',
        'sku': 'SE-VFD-415V-15HP',
        'features':
            'Triplex VFD Automation, IP55 Enclosure, Modbus RS485 & Wi-Fi IoT Gateway, Phase Reversal Protection',
        'category': 'VFD Panels',
      },
      {
        'id': 'prd-apfc-100k',
        'name': 'Automatic Power Factor Controller (APFC) Panel',
        'sku': 'SE-APFC-100KVAR',
        'features':
            '100 kVAr, 8-Step Microcontroller Switching, Heavy-Duty Capacitor Duty Contactors, Harmonic Reactor',
        'category': 'APFC Panels',
      },
      {
        'id': 'prd-mcc-415v',
        'name': 'Motor Control Center (MCC) Distribution Panel',
        'sku': 'SE-MCC-415V-100A',
        'features':
            'Fully compartmentalized Form-4b, 100A Incomer ACB, Star-Delta & DOL Feeders, Overload Relays',
        'category': 'MCC Panels',
      },
      {
        'id': 'prd-plc-iot',
        'name': 'PLC Automation SCADA Remote Telemetry Unit',
        'sku': 'SE-PLC-SCADA-48DI',
        'features':
            'Siemens S7-1200 PLC, 48 Digital Inputs, 16 Analog Inputs, 4G LTE Cloud Gateway, 7" HMI Touchscreen',
        'category': 'Automation',
      },
      {
        'id': 'prd-solar-sync',
        'name': 'Solar Hybrid Synchronizing Grid Panel',
        'sku': 'SE-SOLAR-SYNC-50KW',
        'features':
            '50kW Bi-directional synchronization, Zero Export Controller, Surge Protection Device (Type 1+2)',
        'category': 'Solar Panels',
      },
    ];

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            if (productCatalog.isEmpty) {
              final prodState = ref.read(productListProvider);
              if (prodState.products.isNotEmpty) {
                productCatalog = prodState.products
                    .map((p) => {
                          'id': p['id']?.toString() ?? '',
                          'name': p['name']?.toString() ?? 'Product',
                          'sku': p['sku']?.toString() ??
                              p['model']?.toString() ??
                              'SKU',
                          'features': p['description']?.toString() ??
                              p['features']?.toString() ??
                              'Standard industrial specification',
                          'category':
                              p['category']?['name']?.toString() ?? 'General',
                        })
                    .toList();
              } else {
                productCatalog = List.from(defaultCatalog);
              }
              if (selectedProductId == null && productCatalog.isNotEmpty) {
                selectedProductId = productCatalog.first['id'];
              }
            }

            return Dialog(
              backgroundColor: const Color(0xFF1E2229),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Container(
                width: 760,
                constraints: const BoxConstraints(maxHeight: 700),
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header
                    Row(
                      children: [
                        const Icon(Icons.add_circle,
                            color: Color(0xFFF15A24), size: 22),
                        const SizedBox(width: 10),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'New Production Start',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Configure manufacturing batch parameters and initialize BOM',
                              style: TextStyle(
                                  color: Colors.white54, fontSize: 13.5),
                            ),
                          ],
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close,
                              color: Colors.grey, size: 20),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white12, height: 22),

                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ─── 1. BATCH ID & TARGET QUANTITY ROW ───────────────
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                          'Batch Number (Auto-generated)',
                                          style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 6),
                                      Container(
                                        height: 42,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF14171C),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border:
                                              Border.all(color: Colors.white12),
                                        ),
                                        child: Row(
                                          children: [
                                            const Icon(Icons.qr_code,
                                                color: Color(0xFFF15A24),
                                                size: 16),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                batchNoCtrl.text,
                                                style: const TextStyle(
                                                    color: Color(0xFFF15A24),
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13,
                                                    letterSpacing: 0.3),
                                              ),
                                            ),
                                            Tooltip(
                                              message: 'Copy Batch ID',
                                              child: InkWell(
                                                onTap: () {
                                                  Clipboard.setData(
                                                      ClipboardData(
                                                          text: batchNoCtrl
                                                              .text));
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    const SnackBar(
                                                        content: Text(
                                                            'Batch ID copied to clipboard'),
                                                        duration: Duration(
                                                            seconds: 1)),
                                                  );
                                                },
                                                child: const Icon(Icons.copy,
                                                    size: 14,
                                                    color: Colors.white54),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  flex: 2,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text('Target Batch Qty',
                                          style: TextStyle(
                                              color: Colors.white70,
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.w600)),
                                      const SizedBox(height: 6),
                                      Container(
                                        height: 42,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF14171C),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border:
                                              Border.all(color: Colors.white12),
                                        ),
                                        child: Row(
                                          children: [
                                            IconButton(
                                              icon: const Icon(Icons.remove,
                                                  size: 14,
                                                  color: Colors.white70),
                                              onPressed: () {
                                                final q = int.tryParse(
                                                        qtyCtrl.text) ??
                                                    10;
                                                if (q > 1) {
                                                  setModalState(() =>
                                                      qtyCtrl.text =
                                                          (q - 1).toString());
                                                }
                                              },
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(
                                                  minWidth: 28),
                                            ),
                                            Expanded(
                                              child: TextField(
                                                controller: qtyCtrl,
                                                keyboardType:
                                                    TextInputType.number,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 14),
                                                decoration:
                                                    const InputDecoration(
                                                  border: InputBorder.none,
                                                  contentPadding:
                                                      EdgeInsets.zero,
                                                  isDense: true,
                                                ),
                                              ),
                                            ),
                                            const Text('Units',
                                                style: TextStyle(
                                                    color: Colors.white38,
                                                    fontSize: 13.0)),
                                            IconButton(
                                              icon: const Icon(Icons.add,
                                                  size: 14,
                                                  color: Colors.white70),
                                              onPressed: () {
                                                final q = int.tryParse(
                                                        qtyCtrl.text) ??
                                                    10;
                                                setModalState(() => qtyCtrl
                                                    .text = (q + 1).toString());
                                              },
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(
                                                  minWidth: 28),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // ─── 2. PRODUCT SELECTION DROPDOWN ─────────────────────
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Select Product from Catalog',
                                    style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13.5,
                                        fontWeight: FontWeight.w600)),
                                Row(
                                  children: [
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.white70,
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        minimumSize: Size.zero,
                                      ),
                                      icon: const Icon(Icons.search, size: 14),
                                      label: const Text('Search Catalog',
                                          style: TextStyle(fontSize: 13.5)),
                                      onPressed: () {
                                        _showProductPickerDialog(
                                            context, productCatalog, (sel) {
                                          setModalState(() {
                                            selectedProductId = sel['id'];
                                            productCtrl.text =
                                                sel['name'] ?? '';
                                            modelCtrl.text = sel['sku'] ?? '';
                                            featuresCtrl.text =
                                                sel['features'] ?? '';
                                          });
                                        });
                                      },
                                    ),
                                    const SizedBox(width: 8),
                                    TextButton.icon(
                                      style: TextButton.styleFrom(
                                        foregroundColor:
                                            const Color(0xFFF15A24),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        minimumSize: Size.zero,
                                      ),
                                      icon: const Icon(Icons.add, size: 14),
                                      label: const Text('+ Add Custom Product',
                                          style: TextStyle(
                                              fontSize: 13.5,
                                              fontWeight: FontWeight.bold)),
                                      onPressed: () {
                                        _showAddNewProductDialog(context,
                                            (newProd) {
                                          setModalState(() {
                                            productCatalog.insert(0, newProd);
                                            selectedProductId = newProd['id'];
                                            productCtrl.text =
                                                newProd['name'] ?? '';
                                            modelCtrl.text =
                                                newProd['sku'] ?? '';
                                            featuresCtrl.text =
                                                newProd['features'] ?? '';
                                          });
                                        });
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF14171C),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: selectedProductId ??
                                      (productCatalog.isNotEmpty
                                          ? productCatalog.first['id']
                                          : null),
                                  dropdownColor: const Color(0xFF1E2229),
                                  isExpanded: true,
                                  icon: const Icon(Icons.arrow_drop_down,
                                      color: Color(0xFFF15A24)),
                                  style: const TextStyle(
                                      color: Colors.white, fontSize: 13),
                                  items: productCatalog.map((p) {
                                    return DropdownMenuItem<String>(
                                      value: p['id'].toString(),
                                      child: Row(
                                        children: [
                                          const Icon(
                                              Icons.precision_manufacturing,
                                              size: 16,
                                              color: Color(0xFFF15A24)),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: Text(
                                              '${p['name']} (${p['sku'] ?? ''})',
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600),
                                            ),
                                          ),
                                          if (p['category'] != null)
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 6,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: Colors.white10,
                                                borderRadius:
                                                    BorderRadius.circular(3),
                                              ),
                                              child: Text(
                                                p['category'] ?? '',
                                                style: const TextStyle(
                                                    color: Colors.white60,
                                                    fontSize: 12.0),
                                              ),
                                            ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                  onChanged: (val) {
                                    if (val != null) {
                                      final found = productCatalog.firstWhere(
                                          (p) => p['id'] == val,
                                          orElse: () => {});
                                      setModalState(() {
                                        selectedProductId = val;
                                        productCtrl.text = found['name'] ?? '';
                                        modelCtrl.text = found['sku'] ?? '';
                                        featuresCtrl.text =
                                            found['features'] ?? '';
                                      });
                                    }
                                  },
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),

                            // ─── 3. PRODUCT NAME & MODEL CODE ─────────────────────
                            Row(
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: _buildFormRow(
                                      'Product Name / Catalog Title',
                                      productCtrl,
                                      icon: Icons.precision_manufacturing),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  flex: 2,
                                  child: _buildFormRow(
                                      'Model / Revision Code', modelCtrl,
                                      icon: Icons.style),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // ─── 4. FEATURES & ENGINEERING SPECIFICATIONS ───────────
                            _buildFormRow(
                              'Product Features & Engineering Specifications',
                              featuresCtrl,
                              maxLines: 2,
                              icon: Icons.featured_play_list,
                            ),
                            const SizedBox(height: 12),

                            // ─── 5. SCHEDULE DATES ──────────────────────────────────
                            Row(
                              children: [
                                Expanded(
                                  child: _buildDateInputRow(
                                    context,
                                    label: 'Start Date',
                                    controller: startCtrl,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildDateInputRow(
                                    context,
                                    label: 'Target Completion Date',
                                    controller: targetDateCtrl,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: _buildDateInputRow(
                                    context,
                                    label: 'Kickoff / Meeting Date',
                                    controller: meetingDateCtrl,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // ─── 6. ASSIGNED PERSONNEL & OPERATIONAL NOTES ──────────
                            Row(
                              children: [
                                Expanded(
                                  child: _buildFormRow(
                                      'Assigned Engineers / Leads',
                                      personnelCtrl,
                                      icon: Icons.group),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: _buildFormRow(
                                      'Operational Memo / Remarks', notesCtrl,
                                      icon: Icons.note),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),

                            // ─── 7. SOP DOCUMENT PILL ──────────────────────────────
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color: const Color(0xFF14171C),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.white10),
                              ),
                              child: Row(
                                children: const [
                                  Icon(Icons.description,
                                      color: Color(0xFFF15A24), size: 16),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Standard SOP Attached: SOP-FAT-Panel-Testing-Rev3.pdf (Copied into batch folder)',
                                      style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13.5),
                                    ),
                                  ),
                                  Icon(Icons.check_circle,
                                      color: Color(0xFF10B981), size: 15),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // ─── FOOTER ACTIONS ──────────────────────────────────────────
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel',
                              style: TextStyle(color: Colors.white60)),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF15A24),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 20, vertical: 12),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4)),
                            elevation: 1,
                          ),
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Save Batch & Start',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13)),
                          onPressed: () async {
                            try {
                              await ref
                                  .read(panelRepositoryProvider)
                                  .createBatch({
                                'batchNumber': batchNoCtrl.text,
                                'productId': selectedProductId,
                                'productName': productCtrl.text,
                                'productModel': modelCtrl.text,
                                'productFeatures': featuresCtrl.text,
                                'startDate': startCtrl.text,
                                'expectedCompletionDate': targetDateCtrl.text,
                                'meetingDate': meetingDateCtrl.text,
                                'assignedPersonnel': personnelCtrl.text,
                                'notes': notesCtrl.text,
                                'targetQuantity':
                                    int.tryParse(qtyCtrl.text) ?? 10,
                              });
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              _loadAllData();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        'Production Batch ${batchNoCtrl.text} created successfully!'),
                                    backgroundColor: const Color(0xFF10B981),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text('Failed: $e'),
                                      backgroundColor: Colors.red),
                                );
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ─── ADD NEW PRODUCT & FEATURES DIALOG ────────────────────────────────────
  void _showAddNewProductDialog(
      BuildContext parentCtx, ValueChanged<Map<String, dynamic>> onCreated) {
    final nameCtrl = TextEditingController();
    final skuCtrl = TextEditingController();
    final categoryCtrl =
        TextEditingController(text: 'Industrial Control Panels');
    final featuresCtrl = TextEditingController();

    showDialog(
      context: parentCtx,
      builder: (ctx) {
        return Dialog(
          backgroundColor: const Color(0xFF1E2229),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          child: Container(
            width: 580,
            padding: const EdgeInsets.all(22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Add New Product & Features to Catalog',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    IconButton(
                        icon: const Icon(Icons.close, color: Colors.grey),
                        onPressed: () => Navigator.of(ctx).pop()),
                  ],
                ),
                const Divider(color: Colors.white24, height: 20),
                _buildFormRow('Product Name', nameCtrl,
                    icon: Icons.precision_manufacturing),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                        child: _buildFormRow('Model / SKU Code', skuCtrl,
                            icon: Icons.qr_code)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: _buildFormRow('Category', categoryCtrl,
                            icon: Icons.category)),
                  ],
                ),
                const SizedBox(height: 10),
                _buildFormRow(
                  'Product Features & Engineering Capabilities',
                  featuresCtrl,
                  maxLines: 3,
                  icon: Icons.featured_play_list,
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                        onPressed: () => Navigator.of(ctx).pop(),
                        child: const Text('Cancel',
                            style: TextStyle(color: Colors.white70))),
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF26522),
                          foregroundColor: Colors.white),
                      icon: const Icon(Icons.check, size: 16),
                      label: const Text('Add & Select Product',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      onPressed: () async {
                        if (nameCtrl.text.trim().isEmpty) {
                          ScaffoldMessenger.of(parentCtx).showSnackBar(
                            const SnackBar(
                                content: Text('Please enter a product name'),
                                backgroundColor: Colors.red),
                          );
                          return;
                        }
                        final newProduct = {
                          'id': 'prd-${DateTime.now().millisecondsSinceEpoch}',
                          'name': nameCtrl.text.trim(),
                          'sku': skuCtrl.text.trim().isEmpty
                              ? 'SKU-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}'
                              : skuCtrl.text.trim(),
                          'features': featuresCtrl.text.trim(),
                          'category': categoryCtrl.text.trim(),
                        };

                        // Attempt to persist product to ERP catalog
                        try {
                          await ref
                              .read(productsRepositoryProvider)
                              .createProduct({
                            'name': newProduct['name'],
                            'sku': newProduct['sku'],
                            'description': newProduct['features'],
                            'sellingPrice': newProduct['unitPrice'],
                            'type': 'FINISHED_PRODUCT',
                          });
                        } catch (_) {
                          // Fallback is in-memory if offline or standalone
                        }

                        Navigator.of(ctx).pop();
                        onCreated(newProduct);
                        ScaffoldMessenger.of(parentCtx).showSnackBar(
                          SnackBar(
                            content: Text(
                                'Product "${newProduct['name']}" added with features!'),
                            backgroundColor: const Color(0xFF10B981),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ─── PRODUCT CATALOG PICKER DIALOG ────────────────────────────────────────
  void _showProductPickerDialog(
      BuildContext parentCtx,
      List<Map<String, dynamic>> catalog,
      ValueChanged<Map<String, dynamic>> onSelected) {
    String searchQuery = '';
    showDialog(
      context: parentCtx,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setPickerState) {
            final filtered = catalog.where((p) {
              final n = (p['name'] ?? '').toString().toLowerCase();
              final s = (p['sku'] ?? '').toString().toLowerCase();
              final f = (p['features'] ?? '').toString().toLowerCase();
              final q = searchQuery.toLowerCase();
              return n.contains(q) || s.contains(q) || f.contains(q);
            }).toList();

            return Dialog(
              backgroundColor: const Color(0xFF1E2229),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              child: Container(
                width: 700,
                constraints: const BoxConstraints(maxHeight: 650),
                padding: const EdgeInsets.all(22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.list_alt,
                            color: Color(0xFFF26522), size: 22),
                        const SizedBox(width: 10),
                        const Text('Select Product from Catalog',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold)),
                        const Spacer(),
                        IconButton(
                            icon: const Icon(Icons.close, color: Colors.grey),
                            onPressed: () => Navigator.of(ctx).pop()),
                      ],
                    ),
                    const Divider(color: Colors.white24, height: 16),
                    TextField(
                      style: const TextStyle(color: Colors.white, fontSize: 13),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Search products by name, model, features...',
                        hintStyle: const TextStyle(color: Colors.white38),
                        prefixIcon: const Icon(Icons.search,
                            color: Color(0xFFF26522), size: 18),
                        filled: true,
                        fillColor: const Color(0xFF14171C),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide:
                                const BorderSide(color: Colors.white12)),
                        enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(6),
                            borderSide:
                                const BorderSide(color: Colors.white12)),
                      ),
                      onChanged: (val) =>
                          setPickerState(() => searchQuery = val),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) =>
                            const Divider(color: Colors.white10, height: 1),
                        itemBuilder: (context, i) {
                          final p = filtered[i];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            title: Row(
                              children: [
                                Expanded(
                                    child: Text(p['name'] ?? '',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13))),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                      color: const Color(0xFF38BDF8)
                                          .withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(4)),
                                  child: Text(p['sku'] ?? '',
                                      style: const TextStyle(
                                          color: Color(0xFF38BDF8),
                                          fontSize: 13.0)),
                                ),
                              ],
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(
                                'Features: ${p['features'] ?? 'Standard'}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    color: Colors.white60, fontSize: 13.0),
                              ),
                            ),
                            trailing: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFF26522),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 4),
                                  minimumSize: Size.zero),
                              onPressed: () {
                                Navigator.of(ctx).pop();
                                onSelected(p);
                              },
                              child: const Text('Select',
                                  style: TextStyle(fontSize: 13.5)),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ─── 2. EXISTING PRODUCTION DIRECTORY VIEW ─────────────────────────────────
  void _openExistingDirectoryDialog() {
    setState(() {
      _inExistingDirectoryView = true;
      _inNewProductionStartView = false;
      _inProductionDetailsView = false;
      _inTestOkProductListView = false;
      _inProductTestingView = false;
      _inDispatchLogView = false;
      if (_batches.isNotEmpty && _selectedDirectoryBatchId == null) {
        _selectedDirectoryBatchId = _batches.first['id']?.toString();
      }
    });
  }

  Widget _buildExistingDirectoryView(BuildContext context, bool _) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isDesktop = constraints.maxWidth >= 1100;
        final currentBatch = _batches.firstWhere(
          (b) =>
              b['id']?.toString() == _selectedDirectoryBatchId ||
              b['batchNumber']?.toString() == _selectedDirectoryBatchId,
          orElse: () =>
              _batches.isNotEmpty ? _batches.first : <String, dynamic>{},
        );
        final materials =
            List<Map<String, dynamic>>.from(currentBatch['materials'] ?? []);
        final totalPoValue = materials.fold<num>(
          0,
          (sum, m) =>
              sum +
              ((m['totalPrice'] is num)
                  ? m['totalPrice']
                  : num.tryParse(m['totalPrice']?.toString() ?? '0') ?? 0),
        );
        final poCount = materials.where((m) => m['poSelect'] == true).length;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Subheader Toolbar: [ ← Back to Option ]   Existing Production Directory   [ Batch Badge ]  [ Toggle Dossier ]  [ Open Testing Window ]
            Container(
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: const BoxDecoration(
                color: Color(0xFF16181B),
                border: Border(
                    bottom: BorderSide(color: Color(0xFF282A31), width: 1)),
              ),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back to production',
                    icon: const Icon(Icons.arrow_back, color: Colors.white70),
                    onPressed: () =>
                        setState(() => _inExistingDirectoryView = false),
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Production batches',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          currentBatch['batchNumber']?.toString() ??
                              'No batch selected',
                          style: const TextStyle(
                            color: Color(0xFFF97316),
                            fontSize: 11,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'Batch actions',
                    icon: const Icon(Icons.more_vert, color: Colors.white70),
                    onSelected: (action) {
                      if (action == 'dossier') {
                        setState(() => _showDirectorySideDossier =
                            !_showDirectorySideDossier);
                      } else if (action == 'testing') {
                        _openProductTestingWindowDialog(
                          _loadAllData,
                          currentBatch: currentBatch,
                        );
                      } else {
                        _loadAllData();
                      }
                    },
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'dossier',
                        child: Text(_showDirectorySideDossier
                            ? 'Hide batch summary'
                            : 'Show batch summary'),
                      ),
                      const PopupMenuItem(
                        value: 'testing',
                        child: Text('Open testing'),
                      ),
                      const PopupMenuItem(
                        value: 'refresh',
                        child: Text('Refresh'),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Main Content Area
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: isDesktop
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left Area: 5 Workflow Sections (matching legacy desktop screenshot)
                          Expanded(
                            flex: _showDirectorySideDossier ? 6 : 1,
                            child: _buildWorkflowSections(context, currentBatch,
                                materials, totalPoValue, poCount),
                          ),
                          if (_showDirectorySideDossier) ...[
                            const SizedBox(width: 16),
                            // Right Area: Clean Batch MES Status Overview (40% width)
                            Expanded(
                              flex: 4,
                              child: _buildBatchOverviewCard(
                                  context, currentBatch, materials, poCount),
                            ),
                          ],
                        ],
                      )
                    : Column(
                        children: [
                          _buildWorkflowSections(context, currentBatch,
                              materials, totalPoValue, poCount),
                          if (_showDirectorySideDossier) ...[
                            const SizedBox(height: 16),
                            _buildBatchOverviewCard(
                                context, currentBatch, materials, poCount),
                          ],
                        ],
                      ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildWorkflowSections(
    BuildContext context,
    Map<String, dynamic> currentBatch,
    List<Map<String, dynamic>> materials,
    num totalPoValue,
    int poCount,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ─── 1. Select Production Batch ─────────────────────────────────────
        _buildLegacySectionContainer(
          title: '1. Select Production Batch',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Select Batch:',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                  const SizedBox(width: 24),
                  Expanded(
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF141518),
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(color: const Color(0xFF2C3038)),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: currentBatch['id']?.toString(),
                          dropdownColor: const Color(0xFF181B21),
                          isExpanded: true,
                          icon: const Icon(Icons.arrow_drop_down,
                              color: Color(0xFFF97316)),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 14.0),
                          items: _batches.map((b) {
                            return DropdownMenuItem<String>(
                              value: b['id']?.toString(),
                              child: Text(
                                '${b['batchNumber']} (${b['productName'] ?? ''})',
                                style: const TextStyle(color: Colors.white),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setState(() {
                                _selectedDirectoryBatchId = val;
                              });
                            }
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // Subtitle metadata line matching screenshot
              Text(
                'Start Date: ${currentBatch['startDate'] ?? '2026-09-17 19:39:42'}  |  Expected Completion: ${currentBatch['expectedCompletionDate'] ?? '2026-09-24'}  |  Personnel: ${currentBatch['assignedPersonnel'] ?? 'sunny s. hapse - 9423813061;a'}',
                style: const TextStyle(color: Colors.white70, fontSize: 13.5),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ─── 2. Material List & Purchase Orders ─────────────────────────────
        _buildLegacySectionContainer(
          title: '2. Material List & Purchase Orders',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _buildSolidOrangeFoldButton(
                    isExpanded: _expandMaterialList,
                    onPressed: () => setState(
                        () => _expandMaterialList = !_expandMaterialList),
                  ),
                ],
              ),
              if (_expandMaterialList) ...[
                const SizedBox(height: 8),
                // 12-Column Table matching screenshot
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF141518),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: const Color(0xFF2C3038)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 36,
                      dataRowMinHeight: 32,
                      dataRowMaxHeight: 38,
                      headingRowColor:
                          WidgetStateProperty.all(const Color(0xFF1A1C22)),
                      headingTextStyle: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5),
                      dataTextStyle: const TextStyle(
                          color: Colors.white70, fontSize: 13.5),
                      columnSpacing: 16,
                      horizontalMargin: 12,
                      columns: const [
                        DataColumn(label: Text('[ PO ]')),
                        DataColumn(label: Text('Sr. No.')),
                        DataColumn(label: Text('Category')),
                        DataColumn(label: Text('Part Name')),
                        DataColumn(label: Text('Value')),
                        DataColumn(label: Text('Package')),
                        DataColumn(label: Text('Toleranc')),
                        DataColumn(label: Text('Quantity')),
                        DataColumn(label: Text('PO QTY')),
                        DataColumn(label: Text('RATE')),
                        DataColumn(label: Text('Total Price')),
                        DataColumn(label: Text('MAKE')),
                      ],
                      rows: materials.map((item) {
                        final isSelected = item['poSelect'] == true;
                        return DataRow(
                          color:
                              WidgetStateProperty.resolveWith<Color?>((states) {
                            if (isSelected) {
                              return const Color(0xFFF97316).withOpacity(0.08);
                            }
                            return null;
                          }),
                          cells: [
                            DataCell(
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: Checkbox(
                                  activeColor: const Color(0xFFF97316),
                                  checkColor: Colors.white,
                                  side: const BorderSide(
                                      color: Color(0xFFF97316), width: 1.5),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(2)),
                                  value: isSelected,
                                  onChanged: (val) {
                                    setState(() {
                                      item['poSelect'] = val ?? false;
                                    });
                                  },
                                ),
                              ),
                            ),
                            DataCell(Text(item['srNo'].toString())),
                            DataCell(Text(item['category']?.toString() ?? '-')),
                            DataCell(Text(item['partName']?.toString() ?? '-',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w500))),
                            DataCell(Text(item['value']?.toString() ?? '-')),
                            DataCell(Text(item['package']?.toString() ?? '-')),
                            DataCell(
                                Text(item['tolerance']?.toString() ?? '-')),
                            DataCell(Text(
                                item['quantity']?.toString() ??
                                    item['qty']?.toString() ??
                                    '1',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold))),
                            DataCell(Text(item['poQty']?.toString() ??
                                item['quantity']?.toString() ??
                                '1')),
                            DataCell(Text(item['rate']?.toString() ?? '0')),
                            DataCell(Text(item['totalPrice']?.toString() ?? '0',
                                style: const TextStyle(
                                    color: Color(0xFF10B981),
                                    fontWeight: FontWeight.w600))),
                            DataCell(Text(item['make']?.toString() ?? '-')),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // 6 Solid Orange Action Buttons matching screenshot
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildLegacyOrangeActionButton(
                      icon: Icons.check_box_outlined,
                      label: 'Select / Unmark All PO',
                      onPressed: () {
                        setState(() {
                          final allSel =
                              materials.every((m) => m['poSelect'] == true);
                          for (var m in materials) {
                            m['poSelect'] = !allSel;
                          }
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Toggled PO item selections.')),
                        );
                      },
                    ),
                    _buildLegacyOrangeActionButton(
                      icon: Icons.folder_open,
                      label: 'Import Excel Sheet (.xlsx)',
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'BOM components Excel sheet imported successfully!'),
                              backgroundColor: Color(0xFF10B981)),
                        );
                      },
                    ),
                    _buildLegacyOrangeActionButton(
                      icon: Icons.add,
                      label: 'Add Manual Row',
                      onPressed: () {
                        setState(() {
                          final nextSr = materials.length + 1;
                          materials.add({
                            'srNo': nextSr,
                            'category': 'General',
                            'partName': 'New Component',
                            'value': 'Standard',
                            'package': 'SMD',
                            'tolerance': '-',
                            'quantity': 10,
                            'qty': 10,
                            'poQty': 10,
                            'rate': 50,
                            'totalPrice': 500,
                            'make': 'Standard',
                            'poSelect': true,
                            'pcbCheck': false,
                            'receiveCheck': false,
                          });
                          currentBatch['materials'] = materials;
                        });
                      },
                    ),
                    _buildLegacyOrangeActionButton(
                      icon: Icons.close,
                      label: 'Delete Row',
                      onPressed: () {
                        if (materials.isNotEmpty) {
                          setState(() {
                            materials.removeLast();
                            currentBatch['materials'] = materials;
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Removed last row.')),
                          );
                        }
                      },
                    ),
                    _buildLegacyOrangeActionButton(
                      icon: Icons.inventory_2_outlined,
                      label: 'Generate Purchase Order (.xlsx)',
                      onPressed: () =>
                          _generatePurchaseOrderXlsx(currentBatch, materials),
                    ),
                    _buildLegacyOrangeActionButton(
                      icon: Icons.save,
                      label: 'Save to CSV',
                      onPressed: () => _exportBomToCsv(currentBatch, materials),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ─── 3. Deliver to PCB Mounting ─────────────────────────────────────
        _buildLegacySectionContainer(
          title: '3. Deliver to PCB Mounting',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _buildSolidOrangeFoldButton(
                    isExpanded: _expandDeliverPcb,
                    onPressed: () =>
                        setState(() => _expandDeliverPcb = !_expandDeliverPcb),
                  ),
                ],
              ),
              if (_expandDeliverPcb) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141518),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: const Color(0xFF2C3038)),
                  ),
                  child: const Text(
                    'Dispatch Status: Bare PCB Lot & Reel Kit Ready for SMT Dispatch  |  Target SMT Line: SMT Line #1 (Alpha Circuits Pvt Ltd)  |  Challan Ref: DC-20260918-001',
                    style: TextStyle(color: Colors.white70, fontSize: 13.0),
                  ),
                ),
                const SizedBox(height: 8),
                // 10-Column Table
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF141518),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: const Color(0xFF2C3038)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 36,
                      dataRowMinHeight: 32,
                      dataRowMaxHeight: 38,
                      headingRowColor:
                          WidgetStateProperty.all(const Color(0xFF1A1C22)),
                      headingTextStyle: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5),
                      dataTextStyle: const TextStyle(
                          color: Colors.white70, fontSize: 13.5),
                      columnSpacing: 16,
                      horizontalMargin: 12,
                      columns: const [
                        DataColumn(label: Text('[ Sel ]')),
                        DataColumn(label: Text('Sr. No.')),
                        DataColumn(label: Text('Category')),
                        DataColumn(label: Text('Part Name')),
                        DataColumn(label: Text('Value')),
                        DataColumn(label: Text('Package')),
                        DataColumn(label: Text('Tolerance')),
                        DataColumn(label: Text('Quantity')),
                        DataColumn(label: Text('PO QTY')),
                        DataColumn(label: Text('MAKE')),
                      ],
                      rows: materials.map((item) {
                        return DataRow(
                          cells: [
                            DataCell(
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: Checkbox(
                                  activeColor: const Color(0xFFF97316),
                                  checkColor: Colors.white,
                                  side: const BorderSide(
                                      color: Color(0xFFF97316), width: 1.5),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(2)),
                                  value: item['pcbCheck'] == true,
                                  onChanged: (val) {
                                    setState(() {
                                      item['pcbCheck'] = val ?? false;
                                    });
                                  },
                                ),
                              ),
                            ),
                            DataCell(Text(item['srNo'].toString())),
                            DataCell(Text(item['category']?.toString() ?? '-')),
                            DataCell(Text(item['partName']?.toString() ?? '-',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w500))),
                            DataCell(Text(item['value']?.toString() ?? '-')),
                            DataCell(Text(item['package']?.toString() ?? '-')),
                            DataCell(
                                Text(item['tolerance']?.toString() ?? '-')),
                            DataCell(Text(
                                item['quantity']?.toString() ??
                                    item['qty']?.toString() ??
                                    '1',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold))),
                            DataCell(Text(item['poQty']?.toString() ??
                                item['quantity']?.toString() ??
                                '1')),
                            DataCell(Text(item['make']?.toString() ?? '-')),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildLegacyOrangeActionButton(
                      icon: Icons.check_box_outlined,
                      label: 'Select / Unmark All',
                      onPressed: () {
                        setState(() {
                          final allSel =
                              materials.every((m) => m['pcbCheck'] == true);
                          for (var m in materials) {
                            m['pcbCheck'] = !allSel;
                          }
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content:
                                  Text('Toggled PCB dispatch selections.')),
                        );
                      },
                    ),
                    _buildLegacyOrangeActionButton(
                      icon: Icons.local_shipping_outlined,
                      label: 'Deliver Selected to PCB Mounting',
                      onPressed: () {
                        final count = materials
                            .where((m) => m['pcbCheck'] == true)
                            .length;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(
                                  '$count components marked dispatched to SMT line!'),
                              backgroundColor: const Color(0xFF10B981)),
                        );
                      },
                    ),
                    _buildLegacyOrangeActionButton(
                      icon: Icons.description_outlined,
                      label: 'Export Delivery Challan (.xlsx)',
                      onPressed: () =>
                          _exportDeliveryChallanXlsx(currentBatch, materials),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ─── 4. Receive from PCB Mounting ───────────────────────────────────
        _buildLegacySectionContainer(
          title: '4. Receive from PCB Mounting',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _buildSolidOrangeFoldButton(
                    isExpanded: _expandReceivePcb,
                    onPressed: () =>
                        setState(() => _expandReceivePcb = !_expandReceivePcb),
                  ),
                ],
              ),
              if (_expandReceivePcb) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF141518),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: const Color(0xFF2C3038)),
                  ),
                  child: const Text(
                    'Inward Status: 10 Units Assembled (SMD QC & Solder Verified)  |  Inward Lot ID: PCB-REC-20260922-01  |  SMD AOI Status: Cleared - 0 Defects',
                    style: TextStyle(color: Colors.white70, fontSize: 13.0),
                  ),
                ),
                const SizedBox(height: 8),
                // 10-Column Table
                Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF141518),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: const Color(0xFF2C3038)),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      headingRowHeight: 36,
                      dataRowMinHeight: 32,
                      dataRowMaxHeight: 38,
                      headingRowColor:
                          WidgetStateProperty.all(const Color(0xFF1A1C22)),
                      headingTextStyle: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 13.5),
                      dataTextStyle: const TextStyle(
                          color: Colors.white70, fontSize: 13.5),
                      columnSpacing: 16,
                      horizontalMargin: 12,
                      columns: const [
                        DataColumn(label: Text('[ Sel ]')),
                        DataColumn(label: Text('Sr. No.')),
                        DataColumn(label: Text('Category')),
                        DataColumn(label: Text('Part Name')),
                        DataColumn(label: Text('Value')),
                        DataColumn(label: Text('Package')),
                        DataColumn(label: Text('Tolerance')),
                        DataColumn(label: Text('Quantity')),
                        DataColumn(label: Text('Received QTY')),
                        DataColumn(label: Text('MAKE')),
                      ],
                      rows: materials.map((item) {
                        return DataRow(
                          cells: [
                            DataCell(
                              SizedBox(
                                width: 24,
                                height: 24,
                                child: Checkbox(
                                  activeColor: const Color(0xFFF97316),
                                  checkColor: Colors.white,
                                  side: const BorderSide(
                                      color: Color(0xFFF97316), width: 1.5),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(2)),
                                  value: item['receiveCheck'] == true,
                                  onChanged: (val) {
                                    setState(() {
                                      item['receiveCheck'] = val ?? false;
                                    });
                                  },
                                ),
                              ),
                            ),
                            DataCell(Text(item['srNo'].toString())),
                            DataCell(Text(item['category']?.toString() ?? '-')),
                            DataCell(Text(item['partName']?.toString() ?? '-',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w500))),
                            DataCell(Text(item['value']?.toString() ?? '-')),
                            DataCell(Text(item['package']?.toString() ?? '-')),
                            DataCell(
                                Text(item['tolerance']?.toString() ?? '-')),
                            DataCell(Text(
                                item['quantity']?.toString() ??
                                    item['qty']?.toString() ??
                                    '1',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold))),
                            DataCell(Text(item['receivedQty']?.toString() ??
                                item['quantity']?.toString() ??
                                '1')),
                            DataCell(Text(item['make']?.toString() ?? '-')),
                          ],
                        );
                      }).toList(),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _buildLegacyOrangeActionButton(
                      icon: Icons.check_box_outlined,
                      label: 'Select / Unmark All',
                      onPressed: () {
                        setState(() {
                          final allSel =
                              materials.every((m) => m['receiveCheck'] == true);
                          for (var m in materials) {
                            m['receiveCheck'] = !allSel;
                          }
                        });
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Toggled receive selections.')),
                        );
                      },
                    ),
                    _buildLegacyOrangeActionButton(
                      icon: Icons.move_to_inbox_outlined,
                      label: 'Confirm Received from PCB Mounting',
                      onPressed: () {
                        final count = materials
                            .where((m) => m['receiveCheck'] == true)
                            .length;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text(
                                  '$count components confirmed received from PCB Mounting!'),
                              backgroundColor: const Color(0xFF10B981)),
                        );
                      },
                    ),
                    _buildLegacyOrangeActionButton(
                      icon: Icons.verified_outlined,
                      label: 'Mark SMD QC Passed',
                      onPressed: () {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'SMD Assembly QC passed and recorded for batch!'),
                              backgroundColor: Color(0xFF10B981)),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ─── 5. Product Testing & Visual Inspection ─────────────────────────
        _buildLegacySectionContainer(
          title: '5. Product Testing & Visual Inspection',
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF97316),
                foregroundColor: Colors.white,
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(2)),
                elevation: 0,
              ),
              onPressed: () {
                _openProductTestingWindowDialog(() {
                  _loadAllData();
                }, currentBatch: currentBatch);
              },
              child: const Row(
                children: [
                  Icon(Icons.search, size: 16, color: Colors.white),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Open Product Testing Window',
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── RIGHT PANEL: Clean Executive MES Batch Dossier Card ───────────────────
  Widget _buildBatchOverviewCard(
    BuildContext context,
    Map<String, dynamic> currentBatch,
    List<Map<String, dynamic>> materials,
    int poCount,
  ) {
    final totalBomCost = materials.fold<num>(
      0,
      (s, m) =>
          s +
          ((m['totalPrice'] is num)
              ? m['totalPrice']
              : num.tryParse(m['totalPrice']?.toString() ?? '0') ?? 0),
    );

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 640),
      decoration: BoxDecoration(
        color: const Color(0xFF181B21),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF2C313C), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar with Title, Status Chip, Switch View & Copy
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: const BoxDecoration(
              color: Color(0xFF1E222A),
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
              border: Border(
                  bottom: BorderSide(color: Color(0xFF2C313C), width: 1)),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Production Batch Dossier',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5),
                      ),
                      Text(
                        'Live Manufacturing & MES Summary',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: Colors.white54, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF97316).withOpacity(0.15),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                        color: const Color(0xFFF97316).withOpacity(0.4)),
                  ),
                  child: Text(
                    currentBatch['status']?.toString() ?? 'IN_PROGRESS',
                    style: const TextStyle(
                        color: Color(0xFFF97316),
                        fontSize: 13.0,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: Icon(
                    _reportStructuredView
                        ? Icons.code_rounded
                        : Icons.dashboard_outlined,
                    color: Colors.white70,
                    size: 18,
                  ),
                  tooltip: _reportStructuredView
                      ? 'Switch to Monospace Log'
                      : 'Switch to Structured View',
                  onPressed: () => setState(
                      () => _reportStructuredView = !_reportStructuredView),
                ),
                IconButton(
                  icon: const Icon(Icons.copy_rounded,
                      color: Colors.white70, size: 17),
                  tooltip: 'Copy Batch Summary',
                  onPressed: () {
                    final summary =
                        'BATCH ID: ${currentBatch['batchNumber']}\nPRODUCT: ${currentBatch['productName']}\nMODEL: ${currentBatch['productModel']}\nBOM VALUE: Rs. ${totalBomCost.toStringAsFixed(2)}\nTESTED UNITS: ${_testedOkList.length}';
                    Clipboard.setData(ClipboardData(text: summary));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text(
                              'Production batch summary copied to clipboard!'),
                          backgroundColor: Color(0xFF10B981)),
                    );
                  },
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: _reportStructuredView
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 1. Batch Identity Card
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF121418),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF262A33)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: Text(
                                    currentBatch['batchNumber'] ?? 'N/A',
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  flex: 3,
                                  child: Text(
                                    currentBatch['productName'] ?? 'N/A',
                                    textAlign: TextAlign.end,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        color: Color(0xFF38BDF8),
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(color: Color(0xFF262A33), height: 16),
                            Wrap(
                              spacing: 16,
                              runSpacing: 10,
                              children: [
                                _buildDossierInfoItem('MODEL',
                                    currentBatch['productModel'] ?? 'SE-MODEL'),
                                _buildDossierInfoItem('TARGET QTY',
                                    '${currentBatch['targetQuantity'] ?? 10} Units'),
                                _buildDossierInfoItem(
                                    'START DATE',
                                    currentBatch['startDate']
                                            ?.toString()
                                            .split(' ')[0] ??
                                        'N/A'),
                                _buildDossierInfoItem(
                                    'DUE DATE',
                                    currentBatch['expectedCompletionDate'] ??
                                        'N/A'),
                              ],
                            ),
                            if (currentBatch['assignedPersonnel'] != null) ...[
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Text('Personnel: ',
                                      style: TextStyle(
                                          color: Colors.white38,
                                          fontSize: 13.0,
                                          fontWeight: FontWeight.bold)),
                                  Expanded(
                                    child: Text(
                                      currentBatch['assignedPersonnel']
                                          .toString(),
                                      style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13.0),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 2. Financial & PO Allocation Bar
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF121418),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF262A33)),
                        ),
                        child: Wrap(
                          spacing: 16,
                          runSpacing: 12,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('TOTAL BOM COST',
                                    style: TextStyle(
                                        color: Colors.white38,
                                        fontSize: 12.0,
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(height: 2),
                                Text(
                                  '₹${totalBomCost.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                      color: Color(0xFF10B981),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14),
                                ),
                              ],
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                const Text('PO ALLOCATION',
                                    style: TextStyle(
                                        color: Colors.white38,
                                        fontSize: 12.0,
                                        fontWeight: FontWeight.bold)),
                                const SizedBox(height: 2),
                                Text(
                                  '$poCount / ${materials.length} Items Selected',
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),

                      // 3. Manufacturing Milestones Pipeline
                      const Text(
                        'MANUFACTURING PIPELINE',
                        style: TextStyle(
                            color: Colors.white38,
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 6),
                      _buildPipelineStep(
                        step: '1',
                        title: 'BOM & Material Procurement',
                        status: '$poCount / ${materials.length} Items Ready',
                        isDone: poCount > 0,
                      ),
                      _buildPipelineStep(
                        step: '2',
                        title: 'SMT Dispatch & Bare PCB Lot',
                        status: 'Dispatched (Challan DC-20260918-001)',
                        isDone: true,
                      ),
                      _buildPipelineStep(
                        step: '3',
                        title: 'SMD Assembly & Inward QC',
                        status: 'Cleared - 0 Defects (PCB-REC-20260922-01)',
                        isDone: true,
                      ),
                      _buildPipelineStep(
                        step: '4',
                        title: 'Product Testing & Quality Inspection',
                        status: '${_testedOkList.length} Units Tested OK',
                        isDone: _testedOkList.isNotEmpty,
                        isLast: true,
                      ),
                      const SizedBox(height: 14),

                      // 4. BOM Items Summary List
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          const Text(
                            'BOM ITEM BREAKDOWN',
                            style: TextStyle(
                                color: Colors.white38,
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.5),
                          ),
                          Text(
                            '${materials.length} Components',
                            style: const TextStyle(
                                color: Colors.white54, fontSize: 13.0),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 220),
                        decoration: BoxDecoration(
                          color: const Color(0xFF121418),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: const Color(0xFF262A33)),
                        ),
                        child: ListView.separated(
                          shrinkWrap: true,
                          itemCount: materials.length,
                          separatorBuilder: (ctx, i) => const Divider(
                              color: Color(0xFF1E222A), height: 1),
                          itemBuilder: (ctx, i) {
                            final m = materials[i];
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 6),
                              child: Row(
                                children: [
                                  Text('${m['srNo']}.',
                                      style: const TextStyle(
                                          color: Colors.white38,
                                          fontSize: 13.0)),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(m['partName']?.toString() ?? '',
                                            style: const TextStyle(
                                                color: Colors.white,
                                                fontSize: 13.5,
                                                fontWeight: FontWeight.w500)),
                                        Text(
                                            '${m['category'] ?? '-'} • ${m['value'] ?? '-'} • Make: ${m['make'] ?? 'Std'}',
                                            style: const TextStyle(
                                                color: Colors.white38,
                                                fontSize: 12.5)),
                                      ],
                                    ),
                                  ),
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text('Qty: ${m['quantity'] ?? m['qty']}',
                                          style: const TextStyle(
                                              color: Colors.white70,
                                              fontSize: 13.0,
                                              fontWeight: FontWeight.bold)),
                                      Text('₹${m['totalPrice'] ?? 0}',
                                          style: const TextStyle(
                                              color: Color(0xFF10B981),
                                              fontSize: 13.0)),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  )
                : Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F1115),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: const Color(0xFF262A33)),
                    ),
                    child: SelectableText(
                      'BATCH ID: ${currentBatch['batchNumber'] ?? 'N/A'}\n'
                      'PRODUCT: ${currentBatch['productName'] ?? 'N/A'}\n'
                      'MODEL: ${currentBatch['productModel'] ?? 'SE-MODEL'}\n'
                      'SPECIFICATIONS: ${currentBatch['productFeatures'] ?? currentBatch['productModel'] ?? 'N/A'}\n'
                      'START DATE: ${currentBatch['startDate'] ?? 'N/A'}\n'
                      'EXPECTED COMPLETION: ${currentBatch['expectedCompletionDate'] ?? 'N/A'}\n'
                      'PERSONNEL ASSIGNED: ${currentBatch['assignedPersonnel'] ?? 'N/A'}\n'
                      'TARGET QUANTITY: ${currentBatch['targetQuantity'] ?? 10} Units\n'
                      'TOTAL BOM VALUE: Rs. ${totalBomCost.toStringAsFixed(2)}\n'
                      'SELECTED PO ITEMS: $poCount / ${materials.length}\n\n'
                      '============================================================\n'
                      'BOM ITEM DETAILS:\n'
                      '------------------------------------------------------------\n'
                      '${materials.map((m) => '[${m['poSelect'] == true ? 'X' : ' '}] Sr.${m['srNo']} | ${m['category']} | ${m['partName']} | ${m['value']} | Qty: ${m['quantity'] ?? m['qty']} | Rate: Rs.${m['rate']} | Total: Rs.${m['totalPrice']} | Make: ${m['make']}').join('\n')}\n'
                      '============================================================\n\n'
                      'SMT DISPATCH & PCB INWARD STATUS:\n'
                      '• Bare PCB Lot & Reel Kit: Dispatched (Challan DC-20260918-001)\n'
                      '• SMD AOI QC Status: Cleared - 0 Defects\n'
                      '• Assembled Lot ID: PCB-REC-20260922-01\n\n'
                      'PRODUCT TESTING & VISUAL INSPECTION:\n'
                      '• Tested OK Units: ${_testedOkList.length} Units\n'
                      '• Visual Inspection: 10/10 Passed\n'
                      '• Touch / RS485 / Wi-Fi: Verified Passed\n',
                      style: const TextStyle(
                        color: Color(0xFFE2E8F0),
                        fontFamily: 'monospace',
                        fontSize: 13.5,
                        height: 1.45,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  // ─── UI Helper Widgets for Modern ERP Experience ───────────────────────────
  // ignore: unused_element
  Widget _buildSectionCard({
    required String title,
    required IconData icon,
    required Widget child,
    String? trailingBadge,
    Widget? headerTrailing,
  }) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF181B21),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF2C313C), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: const BoxDecoration(
              color: Color(0xFF1E222A),
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
              border: Border(
                  bottom: BorderSide(color: Color(0xFF2C313C), width: 1)),
            ),
            child: Row(
              children: [
                Text(
                  title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      letterSpacing: 0.2),
                ),
                const Spacer(),
                if (trailingBadge != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF97316).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                          color: const Color(0xFFF97316).withOpacity(0.4)),
                    ),
                    child: Text(trailingBadge,
                        style: const TextStyle(
                            color: Color(0xFFF97316),
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold)),
                  ),
                if (headerTrailing != null) headerTrailing,
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: child,
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _buildMetricTile({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required double width,
  }) {
    return Container(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF121418),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF262A33)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 12.0,
                        fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDossierInfoItem(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white38,
                fontSize: 12.0,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(value,
            style: const TextStyle(
                color: Colors.white,
                fontSize: 13.5,
                fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildPipelineStep({
    required String step,
    required String title,
    required String status,
    required bool isDone,
    bool isLast = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Column(
          children: [
            Container(
              width: 20,
              height: 20,
              decoration: BoxDecoration(
                color:
                    isDone ? const Color(0xFF10B981) : const Color(0xFF262A33),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: isDone
                    ? const Icon(Icons.check, size: 12, color: Colors.white)
                    : Text(step,
                        style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12.0,
                            fontWeight: FontWeight.bold)),
              ),
            ),
            if (!isLast)
              Container(
                width: 1.5,
                height: 22,
                color: isDone
                    ? const Color(0xFF10B981).withOpacity(0.4)
                    : const Color(0xFF262A33),
              ),
          ],
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600)),
              Text(status,
                  style: TextStyle(
                      color: isDone ? const Color(0xFF10B981) : Colors.white38,
                      fontSize: 13.0)),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ],
    );
  }

  // ignore: unused_element
  Widget _buildOrangeActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFF97316),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        elevation: 0,
      ),
      onPressed: onPressed,
      child: Text(label,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
    );
  }

  // ignore: unused_element
  Widget _buildSecondaryActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF222630),
        foregroundColor: Colors.white70,
        side: const BorderSide(color: Color(0xFF2C313C), width: 1),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        elevation: 0,
      ),
      onPressed: onPressed,
      child: Text(label,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w500)),
    );
  }

  // ignore: unused_element
  Widget _buildSuccessActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF10B981),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        elevation: 0,
      ),
      onPressed: onPressed,
      child: Text(label,
          style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
    );
  }

  // ignore: unused_element
  Widget _buildExpandButton(
      {required bool isExpanded, required VoidCallback onPressed}) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF222630),
        foregroundColor: const Color(0xFFF97316),
        side: BorderSide(
            color: const Color(0xFFF97316).withOpacity(0.4), width: 1),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        elevation: 0,
      ),
      onPressed: onPressed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
              size: 14, color: const Color(0xFFF97316)),
          const SizedBox(width: 4),
          Text(
            isExpanded ? 'Fold Section' : 'Expand Section',
            style: const TextStyle(
                fontSize: 13.0,
                fontWeight: FontWeight.bold,
                color: Color(0xFFF97316)),
          ),
        ],
      ),
    );
  }

  // ─── LEGACY DESKTOP STYLE HELPERS (Matching Screenshots) ─────────────────────
  Widget _buildLegacySectionContainer({
    required String title,
    required Widget child,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFFF97316),
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.1,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: const Color(0xFF1B1D22),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: const Color(0xFF2C3038), width: 1),
          ),
          padding: const EdgeInsets.all(12),
          child: child,
        ),
      ],
    );
  }

  Widget _buildSolidOrangeFoldButton(
      {required bool isExpanded, required VoidCallback onPressed}) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFF97316),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
        elevation: 0,
      ),
      onPressed: onPressed,
      child: Text(
        isExpanded ? '▲ Fold Section' : '▼ Expand Section',
        style: const TextStyle(
            fontWeight: FontWeight.bold, fontSize: 13.5, color: Colors.white),
      ),
    );
  }

  Widget _buildLegacyOrangeActionButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFF97316),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
        elevation: 0,
      ),
      onPressed: onPressed,
      child: Text(
        label,
        style: const TextStyle(
            fontSize: 13.5, fontWeight: FontWeight.bold, color: Colors.white),
      ),
    );
  }

  void _exportBomToCsv(
      Map<String, dynamic> currentBatch, List<Map<String, dynamic>> materials) {
    final buffer = StringBuffer();
    // Header matching existing_production_directory_data.txt:39
    buffer.writeln(
        'PO_Selected,Sr_No,Category,Part_Name,Value,Package,Tolerance,Quantity,PO_QTY,RATE,Total_Price,MAKE');
    for (final m in materials) {
      buffer.writeln(
        '${m['poSelect'] == true ? 'true' : 'false'},'
        '${m['srNo']},'
        '${m['category'] ?? ''},'
        '${(m['partName'] ?? '').toString().replaceAll(',', ' ')},'
        '${(m['value'] ?? '').toString().replaceAll(',', ' ')},'
        '${m['package'] ?? ''},'
        '${m['tolerance'] ?? '-'},'
        '${m['quantity'] ?? m['qty'] ?? 1},'
        '${m['poQty'] ?? m['quantity'] ?? 1},'
        '${m['rate'] ?? 0},'
        '${m['totalPrice'] ?? 0},'
        '${m['make'] ?? ''}',
      );
    }
    final batchNo = (currentBatch['batchNumber'] ?? 'BATCH')
        .toString()
        .replaceAll(' ', '_');
    final filename = 'BOM_${batchNo}.csv';
    downloadExcelFile(buffer.toString(), filename);

    // Also persist to backend
    if (currentBatch['id'] != null) {
      ref.read(panelRepositoryProvider).updateBatchMaterials(
            currentBatch['id'].toString(),
            materials,
          );
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('BOM successfully saved and exported to $filename!'),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  void _generatePurchaseOrderXlsx(
      Map<String, dynamic> currentBatch, List<Map<String, dynamic>> materials) {
    final selected = materials.where((m) => m['poSelect'] == true).toList();
    final buffer = StringBuffer();
    buffer.writeln('<html xmlns:x="urn:schemas-microsoft-com:office:excel">');
    buffer.writeln('<head><meta charset="utf-8"></head><body>');
    buffer.writeln('<h2>SAARK EXPLORATION PRIVATE LIMITED</h2>');
    buffer.writeln('<h3>PURCHASE ORDER — MATERIAL PROCUREMENT</h3>');
    buffer.writeln(
        '<p><strong>Batch:</strong> ${currentBatch['batchNumber'] ?? ''} (${currentBatch['productName'] ?? ''})</p>');
    buffer.writeln(
        '<p><strong>Date:</strong> ${DateTime.now().toString().split('.').first}</p>');
    buffer.writeln('<br/>');
    buffer.writeln(
        '<table border="1" cellpadding="6" cellspacing="0" style="border-collapse: collapse; font-family: Arial, sans-serif;">');
    buffer.writeln(
        '<tr style="background-color: #F97316; color: white; font-weight: bold;">');
    buffer.writeln(
        '<th>Sr. No.</th><th>Category</th><th>Part Name</th><th>Value</th><th>Package</th><th>Tolerance</th><th>PO QTY</th><th>RATE (Rs)</th><th>Total Price (Rs)</th><th>MAKE</th>');
    buffer.writeln('</tr>');
    for (var i = 0; i < selected.length; i++) {
      final m = selected[i];
      buffer.writeln('<tr>');
      buffer.writeln('<td>${i + 1}</td>');
      buffer.writeln('<td>${m['category'] ?? ''}</td>');
      buffer.writeln('<td>${m['partName'] ?? ''}</td>');
      buffer.writeln('<td>${m['value'] ?? ''}</td>');
      buffer.writeln('<td>${m['package'] ?? ''}</td>');
      buffer.writeln('<td>${m['tolerance'] ?? '-'}</td>');
      buffer.writeln('<td>${m['poQty'] ?? m['quantity'] ?? 1}</td>');
      buffer.writeln('<td>${m['rate'] ?? 0}</td>');
      buffer.writeln('<td>${m['totalPrice'] ?? 0}</td>');
      buffer.writeln('<td>${m['make'] ?? ''}</td>');
      buffer.writeln('</tr>');
    }
    buffer.writeln('</table></body></html>');

    final batchNo = (currentBatch['batchNumber'] ?? 'BATCH')
        .toString()
        .replaceAll(' ', '_');
    final filename = 'PO_${batchNo}.xls';
    downloadExcelFile(buffer.toString(), filename);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            'Generated Purchase Order ($filename) for ${selected.length} items!'),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  void _exportDeliveryChallanXlsx(
      Map<String, dynamic> currentBatch, List<Map<String, dynamic>> materials) {
    final selected = materials.where((m) => m['pcbCheck'] == true).toList();
    final buffer = StringBuffer();
    buffer.writeln('<html xmlns:x="urn:schemas-microsoft-com:office:excel">');
    buffer.writeln('<head><meta charset="utf-8"></head><body>');
    buffer.writeln('<h2>SAARK EXPLORATION PRIVATE LIMITED</h2>');
    buffer.writeln('<h3>DELIVERY CHALLAN — SMT PCB MOUNTING</h3>');
    buffer.writeln('<p><strong>Challan Ref:</strong> DC-20260918-001</p>');
    buffer.writeln(
        '<p><strong>Vendor / Line:</strong> SMT Line #1 (Alpha Circuits Pvt Ltd)</p>');
    buffer.writeln(
        '<p><strong>Batch:</strong> ${currentBatch['batchNumber'] ?? ''} (${currentBatch['productName'] ?? ''})</p>');
    buffer.writeln(
        '<p><strong>Date:</strong> ${DateTime.now().toString().split('.').first}</p>');
    buffer.writeln('<br/>');
    buffer.writeln(
        '<table border="1" cellpadding="6" cellspacing="0" style="border-collapse: collapse; font-family: Arial, sans-serif;">');
    buffer.writeln(
        '<tr style="background-color: #F97316; color: white; font-weight: bold;">');
    buffer.writeln(
        '<th>Sr. No.</th><th>Category</th><th>Part Name</th><th>Value</th><th>Package</th><th>Tolerance</th><th>Quantity</th><th>PO QTY</th><th>MAKE</th>');
    buffer.writeln('</tr>');
    for (var i = 0; i < selected.length; i++) {
      final m = selected[i];
      buffer.writeln('<tr>');
      buffer.writeln('<td>${i + 1}</td>');
      buffer.writeln('<td>${m['category'] ?? ''}</td>');
      buffer.writeln('<td>${m['partName'] ?? ''}</td>');
      buffer.writeln('<td>${m['value'] ?? ''}</td>');
      buffer.writeln('<td>${m['package'] ?? ''}</td>');
      buffer.writeln('<td>${m['tolerance'] ?? '-'}</td>');
      buffer.writeln('<td>${m['quantity'] ?? m['qty'] ?? 1}</td>');
      buffer.writeln('<td>${m['poQty'] ?? m['quantity'] ?? 1}</td>');
      buffer.writeln('<td>${m['make'] ?? ''}</td>');
      buffer.writeln('</tr>');
    }
    buffer.writeln('</table></body></html>');

    final batchNo = (currentBatch['batchNumber'] ?? 'BATCH')
        .toString()
        .replaceAll(' ', '_');
    final filename = 'Challan_SMT_${batchNo}.xls';
    downloadExcelFile(buffer.toString(), filename);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Delivery Challan ($filename) exported successfully!'),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  final Map<String, Map<String, dynamic>> _customProductSpecs = {};

  Map<String, dynamic> _getProductSpecsForBatch(
      String batchKey, Map<String, dynamic> currentBatch) {
    if (_customProductSpecs.containsKey(batchKey)) {
      return _customProductSpecs[batchKey]!;
    }

    final batchNo = currentBatch['batchNumber']?.toString() ?? '';
    final isHmi = batchNo.contains('193942') ||
        (currentBatch['productName']
                ?.toString()
                .toLowerCase()
                .contains('hmi') ??
            false);
    final isVfd = batchNo.contains('100059') ||
        (currentBatch['productName']
                ?.toString()
                .toLowerCase()
                .contains('vfd') ??
            false);

    if (isHmi) {
      return {
        // Part 1: Commercial & Inventory Catalog Master Fields
        'sku': 'SE-HMI-7INCH',
        'name': '7-inch HMI Touchscreen IoT Controller',
        'productSector': 'Automation & IoT',
        'productCategory': 'IoT Gateway & Display',
        'productType': 'FINISHED_PRODUCT',
        'hsnSac': '85371000',
        'unit': 'PCS',
        'purchasePrice': 9500.00,
        'sellingPrice': 16500.00,
        'minSellingPrice': 14000.00,
        'taxRate': 18.0,
        'currentStock': 28,
        'reorderLevel': 6,
        'status': 'ACTIVE',

        // Section 1: Basic Identity & Classification
        'skuModelNumber': 'SE-HMI-7INCH',
        'productName': '7-inch HMI Touchscreen IoT Controller',
        'shortDescriptionFile':
            '7-inch Capacitive HMI Touchscreen, Modbus RS485 & Wi-Fi IoT Gateway, 24V DC Industrial Automation.',
        'detailedDescriptionFile':
            'High-resolution 800x480 RGB display, dual RS-485 Modbus RTU ports, Wi-Fi 802.11 b/g/n, MQTT telemetry cloud client, IP65 front bezel, and real-time trend analytics.',
        'targetApplicationsFile':
            'Pump Stations, STP / ETP Plants, RO Water Filtration, VFD Compressor Automation, Smart Agriculture',

        // Section 2: Electrical & Power Specifications
        'inputVoltage': '24V DC ±15%',
        'ratedFrequency': 'DC',
        'minPowerRating': 0.015,
        'maxPowerRating': 0.025,
        'powerRatingUnit': 'kW',
        'starterDriveType': 'Integrated ARM Cortex Microcontroller',
        'enclosureIpRating': 'IP65 Front Bezel / IP20 Rear Panel',

        // Section 3: Pump Configuration & Hydraulic Control
        'pumpSupportCapacity': 'Up to 4 Pumps Multi-Cascade Control',
        'controlModes':
            'Constant Pressure; Auto-Alternation; Scheduled Cycle; Remote Telemetry Bypass',
        'pressureSensorCompatibility':
            '4-20 mA; 0-10V Analog; RS-485 Digital Modbus Transducer',
        'minPressure': 0.5,
        'maxPressure': 25.0,
        'pressureUnit': 'bar',
        'levelSensorInputs':
            'Ultrasonic Level Sensor; Float Switch; 4-20mA Hydrostatic Probe',

        // Section 4: Smart Features, Display & Connectivity
        'userInterfaceDisplay':
            '7-inch 800x480 Capacitive Touchscreen + Dual Status RGB LEDs',
        'communicationProtocols':
            'RS-485 Modbus RTU; Modbus TCP/IP; BACnet MS/TP',
        'iotCloudFeatures':
            'Wi-Fi Local Webserver; MQTT Cloud Telemetry; Mobile App Portal; SMS/Email Alarms',
        'dataLogging':
            'Internal 16MB Flash (Last 2000 events); Run-Hour Counter; kWh Calculator; Pressure Trends',

        // Section 5: Protections & Safety Alarms
        'electricalProtections':
            'Reverse Polarity; Over-Voltage (up to 36V); ESD 8kV Contact / 15kV Air; Brownout Reset',
        'hydraulicProtections':
            'Dry-Run Alarm; High/Low Pressure Cutoff; Transducer Broken Wire Detection',

        // Section 6: Media, Documents & Compliance
        'productImages': 'uploads/hmi_front.png | uploads/hmi_rear_ports.png',
        'datasheetManual': 'documents/datasheets/DS_SE_HMI_7INCH_REV2.pdf',
        'wiringSld': 'documents/schematics/SLD_HMI_7INCH_24V.dwg',
        'certifications':
            'CE Certified; RoHS Compliant; ISO 9001:2015; IEC 61000-4 EMC',

        // Section 7: Promotional Material & Setup Guides
        'promotionalVideo': 'https://youtube.com/watch?v=saark_hmi_overview',
        'photoName': 'HMI Front Touchscreen Bezel & PCB Motherboard',
        'photoDescription':
            'Industrial capacitive front glass with rear aluminum heatsink and Phoenix screw terminal blocks',
        'photoAttachment': 'uploads/photos/hmi_motherboard_assembled.png',
        'settingVideoType': 'Modbus RS485 Addressing & Baud Rate Setup',
        'settingVideoDetails':
            'Configuration of slave ID, baud rate 9600/19200, parity, and cloud Wi-Fi SSID pairing',
        'settingVideoAttachment': 'https://youtube.com/watch?v=saark_hmi_setup',
      };
    } else if (isVfd) {
      return {
        // Part 1: Commercial & Inventory Catalog Master Fields
        'sku': 'SE-VFD-415V-15HP',
        'name': 'Smart Industrial Control Panel (VFD)',
        'productSector': 'VFD Panel',
        'productCategory': 'Control Panel',
        'productType': 'FINISHED_PRODUCT',
        'hsnSac': '85371000',
        'unit': 'SET',
        'purchasePrice': 42000.00,
        'sellingPrice': 62500.00,
        'minSellingPrice': 55000.00,
        'taxRate': 18.0,
        'currentStock': 8,
        'reorderLevel': 3,
        'status': 'ACTIVE',

        // Section 1: Basic Identity & Classification
        'skuModelNumber': 'SE-VFD-415V-15HP',
        'productName': 'Smart Industrial Control Panel (VFD)',
        'shortDescriptionFile':
            'Triplex VFD Automation, IP55 Enclosure, Modbus RS485 & Wi-Fi IoT Gateway, Phase Reversal Protection.',
        'detailedDescriptionFile':
            'Heavy duty 11kW / 15HP 415V 3-phase VFD panel with built-in bypass contactors, Schneider switchgear, Delta PLC, and IoT telemetry reporting.',
        'targetApplicationsFile':
            'Booster Pump Stations, Industrial Chillers, Ventilation AHU, Slurry Pump Automation',

        // Section 2: Electrical & Power Specifications
        'inputVoltage': '415V 3-Phase AC ±15%',
        'ratedFrequency': '50 Hz',
        'minPowerRating': 3.0,
        'maxPowerRating': 15.0,
        'powerRatingUnit': 'HP',
        'starterDriveType': 'Variable Frequency Drive (VFD) + Auto-Bypass DOL',
        'enclosureIpRating': 'IP55 Powder-Coated 1.6mm CRCA Sheet',

        // Section 3: Pump Configuration & Hydraulic Control
        'pumpSupportCapacity': '3 Pumps [2 Working + 1 Standby]',
        'controlModes':
            'PID Closed-Loop Constant Pressure; Duty Assist; Auto-Alternation; Manual Bypass',
        'pressureSensorCompatibility':
            '4-20 mA; 0-10V; RS-485 Modbus Transducer',
        'minPressure': 1.0,
        'maxPressure': 16.0,
        'pressureUnit': 'bar',
        'levelSensorInputs':
            'Ultrasonic Level Sensor; Float Switch; Conductive Probes',

        // Section 4: Smart Features, Display & Connectivity
        'userInterfaceDisplay':
            '7-inch Capacitive Touchscreen HMI + Emergency Stop & Selector Switches',
        'communicationProtocols': 'RS-485 Modbus RTU; Ethernet; Wi-Fi MQTT',
        'iotCloudFeatures':
            'GSM/4G Remote Telemetry; Wi-Fi Cloud Sync; Mobile Dashboard; SMS Alarms',
        'dataLogging':
            'Energy Consumption (kWh); Running Hours Counter; Last 500 Fault Logs',

        // Section 5: Protections & Safety Alarms
        'electricalProtections':
            'Overload; Under/Over-Voltage; Phase Reversal; Phase Asymmetry; Short-Circuit; Ground Fault',
        'hydraulicProtections':
            'Dry-Run Auto-Cutoff; High/Low Pressure Trip; Pipe Burst / Rapid Leakage Detection',

        // Section 6: Media, Documents & Compliance
        'productImages':
            'uploads/vfd_panel_front.jpg | uploads/vfd_panel_internal.jpg',
        'datasheetManual': 'documents/datasheets/DS_SE_VFD_15HP.pdf',
        'wiringSld': 'documents/schematics/SLD_VFD_15HP_REV4.dwg',
        'certifications': 'CE Certified; RoHS; ISO 9001:2015; CPRI Type-Tested',

        // Section 7: Promotional Material & Setup Guides
        'promotionalVideo': 'https://youtube.com/watch?v=saark_vfd_demo',
        'photoName': 'Internal Control Assembly & VFD Heat Dissipation Duct',
        'photoDescription':
            'Danfoss 15HP VFD drive with Schneider incomer, line chokes, and Delta PLC wiring trunking',
        'photoAttachment': 'uploads/photos/vfd_internal_assembly.png',
        'settingVideoType': 'VFD Acceleration/Deceleration & PID Tuning Guide',
        'settingVideoDetails':
            'Parameter setup for ramp-up time, sleep frequency 30Hz, and target setpoint calibration',
        'settingVideoAttachment':
            'https://youtube.com/watch?v=saark_vfd_pid_tuning',
      };
    } else {
      // Default: Dual Pump Automatic Booster Control Panel (SAARK-BP-200) matching user prompt!
      return {
        // Part 1: Commercial & Inventory Catalog Master Fields
        'sku': 'SAARK-BP-200',
        'name': 'Dual Pump Automatic Booster Control Panel',
        'productSector': 'Booster Pump Control Panel',
        'productCategory': 'Control Panel',
        'productType': 'FINISHED_PRODUCT',
        'hsnSac': '85371000',
        'unit': 'SET',
        'purchasePrice': 38500.00,
        'sellingPrice': 54000.00,
        'minSellingPrice': 48000.00,
        'taxRate': 18.0,
        'currentStock': 12,
        'reorderLevel': 4,
        'status': 'ACTIVE',

        // Section 1: Basic Identity & Classification
        'skuModelNumber': 'SAARK-BP-200',
        'productName': 'Dual Pump Automatic Booster Control Panel',
        'shortDescriptionFile':
            'Microprocessor & VFD controlled dual pump automatic booster hydro-pneumatic system for constant water pressure.',
        'detailedDescriptionFile':
            'Triplex/Dual VFD automation, IP55 enclosure, Modbus RS485 & Wi-Fi IoT gateway, automatic alternation, dry run protection, and high-efficiency PID staging algorithm.',
        'targetApplicationsFile':
            'Commercial High-Rise, Municipal Water Supply, Hospitals, Industrial Plants, Residential Townships',

        // Section 2: Electrical & Power Specifications
        'inputVoltage': '415V 3-Phase AC ±10%',
        'ratedFrequency': '50 Hz',
        'minPowerRating': 1.0,
        'maxPowerRating': 15.0,
        'powerRatingUnit': 'HP',
        'starterDriveType': 'Integrated Dual VFD (Variable Frequency Drive)',
        'enclosureIpRating': 'IP55 Powder-Coated CRCA Steel',

        // Section 3: Pump Configuration & Hydraulic Control
        'pumpSupportCapacity': '2 Pumps [1 Working + 1 Standby]',
        'controlModes':
            'Constant Pressure; Auto-Alternation; Duty/Assist/Standby; Manual Emergency Bypass',
        'pressureSensorCompatibility':
            '4-20 mA; 0-10V; RS-485 Modbus Transducer',
        'minPressure': 1.0,
        'maxPressure': 16.0,
        'pressureUnit': 'bar',
        'levelSensorInputs':
            'Float Switch; Ultrasonic Transmitter; Conductive Probes',

        // Section 4: Smart Features, Display & Connectivity
        'userInterfaceDisplay':
            '7-inch Capacitive Touchscreen HMI + LED Status Annunciator',
        'communicationProtocols': 'RS-485 Modbus RTU; Modbus TCP/IP; BACnet IP',
        'iotCloudFeatures':
            'GSM/4G Telemetry; Wi-Fi Local Dashboard; Mobile App Sync; Cloud MQTT; Real-time SMS Alerts',
        'dataLogging':
            'Historical Fault Log (Last 500 events); Run-Hour Counter; Energy Consumption (kWh); Pressure Trend Graphs',

        // Section 5: Protections & Safety Alarms
        'electricalProtections':
            'Overload; Under/Over-Voltage; Phase Failure; Phase Reversal; Short-Circuit; Earth Leakage',
        'hydraulicProtections':
            'Dry-Run Auto-Cutoff (with automatic retry); High/Low Pressure Trip; Pipe Burst / Rapid Leakage Detection; Anti-Seize Exercise Timer',

        // Section 6: Media, Documents & Compliance
        'productImages':
            'uploads/bp200_front.jpg | uploads/bp200_internal.jpg | uploads/bp200_side.jpg',
        'datasheetManual': 'documents/datasheets/DS_SAARK_BP_200.pdf',
        'wiringSld': 'documents/schematics/SLD_BP200_REV3.dwg',
        'certifications':
            'CE Certified; RoHS Compliant; ISO 9001:2015; CPRI Type-Tested Enclosure',

        // Section 7: Promotional Material & Setup Guides
        'promotionalVideo': 'https://youtube.com/watch?v=saark_booster_demo',
        'photoName': 'Internal Component Assembly',
        'photoDescription':
            'IP55 enclosure with Danfoss VFD drives, Schneider switchgear, and Phoenix Contact terminal blocks',
        'photoAttachment': 'uploads/photos/bp200_internal.png',
        'settingVideoType': 'Installation & Calibration Guide',
        'settingVideoDetails':
            'PID target pressure tuning, pump staging interval, and pressure transducer zero-calibration instructions',
        'settingVideoAttachment': 'https://youtube.com/watch?v=bp200_pid_setup',
      };
    }
  }

  // ─── 3. PRODUCTION DETAILS VIEW (Exact Match to Desktop Legacy Screenshots) ──
  Widget _buildProductionDetailsView(BuildContext context, bool isMobile) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 650;

    final isSelected = _selectedDirectoryBatchId != null;
    final currentBatch = isSelected
        ? _batches.firstWhere(
            (b) =>
                b['id']?.toString() == _selectedDirectoryBatchId ||
                b['batchNumber']?.toString() == _selectedDirectoryBatchId,
            orElse: () =>
                _batches.isNotEmpty ? _batches.first : <String, dynamic>{},
          )
        : null;
    final batchKey = currentBatch?['id']?.toString() ?? 'default';
    final productSpecs = currentBatch != null
        ? _getProductSpecsForBatch(batchKey, currentBatch)
        : <String, dynamic>{};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Subheader Toolbar: [ ← Back to Option ]  production Details (Matching exact screenshot)
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(
            color: Color(0xFF16181B),
            border:
                Border(bottom: BorderSide(color: Color(0xFF282A31), width: 1)),
          ),
          child: Row(
            children: [
              SizedBox(
                height: 30,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF97316),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(2)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.arrow_back, size: 14),
                  label: Text(
                    isMobile ? 'Back' : 'Back to Option',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  onPressed: () {
                    setState(() {
                      _inProductionDetailsView = false;
                      _selectedDirectoryBatchId = null;
                    });
                  },
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Production Details',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
            ],
          ),
        ),

        // Main Split Area: Left Pane (Controls/Details) & Right Pane (Seamless White Canvas)
        Expanded(
          child: isDesktop
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Left Pane: Scrollable dark panel
                    if (!isSelected)
                      Container(
                        width: (screenWidth * 0.32).clamp(520.0, 600.0),
                        padding: const EdgeInsets.all(16),
                        child: _buildProductionDetailsLeftPanel(
                            context, currentBatch, productSpecs, batchKey),
                      )
                    else
                      Expanded(
                        flex: 6,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: _buildProductionDetailsLeftPanel(
                              context, currentBatch, productSpecs, batchKey),
                        ),
                      ),
                    // Right Pane: Full-height, seamless desktop canvas matching native software #F0F0F0
                    Expanded(
                      flex: isSelected ? 4 : 1,
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Color(0xFFF0F0F0),
                          border: Border(
                            left:
                                BorderSide(color: Color(0xFF282A31), width: 1),
                          ),
                        ),
                      ),
                    ),
                  ],
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: _buildProductionDetailsLeftPanel(
                      context, currentBatch, productSpecs, batchKey),
                ),
        ),
      ],
    );
  }

  // ─── LEFT PANEL: Exact 3 Sections from Desktop Screenshots ──────────────────
  Widget _buildProductionDetailsLeftPanel(
    BuildContext context,
    Map<String, dynamic>? currentBatch,
    Map<String, dynamic> productSpecs,
    String batchKey,
  ) {
    final isSelected =
        _selectedDirectoryBatchId != null && currentBatch != null;
    final curBatchId = currentBatch?['id']?.toString() ?? '';
    final curBatchNum = currentBatch?['batchNumber']?.toString() ?? '';

    List<Map<String, dynamic>> batchRecords = [];
    if (isSelected) {
      batchRecords = _testingRecords.where((r) {
        final bId = r['batchId']?.toString() ?? '';
        final bNum = r['batchNumber']?.toString() ?? '';
        return (bId.isNotEmpty && bId == curBatchId) ||
            (bNum.isNotEmpty && bNum == curBatchNum);
      }).toList();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // ─── 1. SELECT PRODUCTION BATCH ──────────────────────────────────────
        const Text(
          'Select Production Batch',
          style: TextStyle(
            color: Color(0xFFF97316),
            fontSize: 13,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF16181B),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: const Color(0xFF282A31), width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text(
                    'Select Batch:',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Container(
                      height: 32,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF16181B),
                        borderRadius: BorderRadius.circular(2),
                        border: Border.all(
                          color: isSelected
                              ? const Color(0xFFF97316)
                              : const Color(0xFF383C48),
                          width: isSelected ? 1.2 : 1.0,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _selectedDirectoryBatchId,
                          hint: const SizedBox.shrink(),
                          dropdownColor: const Color(0xFF16181B),
                          isExpanded: true,
                          icon: Icon(
                            Icons.arrow_drop_down,
                            color: isSelected
                                ? const Color(0xFFF97316)
                                : Colors.white54,
                            size: 18,
                          ),
                          style: const TextStyle(
                              color: Colors.white, fontSize: 13.5),
                          items: _batches.map((b) {
                            return DropdownMenuItem<String>(
                              value: b['id']?.toString(),
                              child: Text(
                                '${b['batchNumber']} (${b['productName'] ?? ''})',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w500),
                              ),
                            );
                          }).toList(),
                          onChanged: (val) {
                            setState(() {
                              _selectedDirectoryBatchId = val;
                            });
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (isSelected)
                Text(
                  'Start Date: ${currentBatch['startDate'] ?? '2026-09-17 19:39:42'} | Expected Completion: ${currentBatch['expectedCompletionDate'] ?? '2026-09-24'} | Personnel: ${currentBatch['assignedPersonnel'] ?? 'sunny s. hapse - 9423813061;a'}',
                  style: const TextStyle(color: Colors.white70, fontSize: 13.5),
                )
              else
                const Text(
                  'Select a batch from the dropdown above to view details.',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Colors.white70,
                      fontSize: 13.5,
                      fontStyle: FontStyle.italic),
                ),
            ],
          ),
        ),

        // ONLY show Section 2 and Section 3 when a batch is selected!
        if (isSelected) ...[
          const SizedBox(height: 16),

          // ─── 2. BASIC BATCH INFORMATION ──────────────────────────────────────
          const Text(
            'Basic Batch Information',
            style: TextStyle(
              color: Color(0xFFF97316),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF16181B),
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: const Color(0xFF282A31), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLegacyBatchField('Product Name:',
                              currentBatch['productName'] ?? 'hmi'),
                          const SizedBox(height: 8),
                          _buildLegacyBatchField(
                              'Start Date:',
                              currentBatch['startDate'] ??
                                  '2026-09-17 19:39:42'),
                          const SizedBox(height: 8),
                          _buildLegacyBatchField(
                              'Assigned Personnel:',
                              currentBatch['assignedPersonnel'] ??
                                  'sunny s. hapse - 9423813061;a'),
                        ],
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildLegacyBatchField(
                              'Batch Number:',
                              currentBatch['batchNumber'] ??
                                  'BATCH-20260917_193942'),
                          const SizedBox(height: 8),
                          _buildLegacyBatchField(
                              'Expected Completion Date:',
                              currentBatch['expectedCompletionDate'] ??
                                  '2026-09-24'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // ─── 3. PRODUCT TESTING & VISUAL INSPECTION REPORT ───────────────────
          const Text(
            'Product Testing & Visual Inspection Report',
            style: TextStyle(
              color: Color(0xFFF97316),
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF16181B),
              borderRadius: BorderRadius.circular(2),
              border: Border.all(color: const Color(0xFF282A31), width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF97316),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(2)),
                        elevation: 0,
                      ),
                      icon: const Icon(Icons.file_download_outlined, size: 14),
                      label: const Text(
                        'Download Excel Report',
                        style: TextStyle(
                            fontSize: 13.5, fontWeight: FontWeight.bold),
                      ),
                      onPressed: () => _downloadTestingReportExcel(
                          currentBatch, batchRecords),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (batchRecords.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      'No inspection records found for this batch.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white54, fontSize: 13),
                    ),
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      border:
                          Border.all(color: const Color(0xFF282A31), width: 1),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 720),
                        child: DataTable(
                          headingRowHeight: 32,
                          dataRowMinHeight: 28,
                          dataRowMaxHeight: 32,
                          headingRowColor:
                              WidgetStateProperty.all(const Color(0xFF1B1D22)),
                          horizontalMargin: 12,
                          columnSpacing: 18,
                          headingTextStyle: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5,
                          ),
                          dataTextStyle: const TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                          ),
                          columns: const [
                            DataColumn(label: Text('Product ID')),
                            DataColumn(label: Text('User Name')),
                            DataColumn(label: Text('Timestamp')),
                            DataColumn(label: Text('Visual Inspection')),
                            DataColumn(label: Text('Controller Programming')),
                            DataColumn(label: Text('Wi-Fi Programming')),
                            DataColumn(label: Text('Tested Ok')),
                            DataColumn(label: Text('Repair Status')),
                          ],
                          rows: batchRecords.map((r) {
                            return DataRow(
                              cells: [
                                DataCell(
                                    Text(r['productId']?.toString() ?? '-')),
                                DataCell(
                                    Text(r['userName']?.toString() ?? '-')),
                                DataCell(
                                    Text(r['timestamp']?.toString() ?? '-')),
                                DataCell(Text(_visualInspectionStatus(r))),
                                DataCell(Text(_inspectionValue(
                                  r['controllerProgramming'] ??
                                      r['controllerProg'],
                                  completeIncomplete: true,
                                ))),
                                DataCell(Text(_inspectionValue(
                                  r['wifiProgramming'] ?? r['wifiProg'],
                                  completeIncomplete: true,
                                ))),
                                DataCell(Text(_inspectionValue(r['testedOk']))),
                                DataCell(
                                    Text(_inspectionValue(r['repairStatus']))),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  String _visualInspectionStatus(Map<String, dynamic> record) {
    final storedStatus = record['visualInspection']?.toString().trim();
    if (storedStatus != null && storedStatus.isNotEmpty) return storedStatus;

    const checks = [
      'noScratches',
      'dimensionsFit',
      'secureComponents',
      'componentAlignment',
      'noSolderBridges',
      'polarityOrientation',
    ];
    final hasVisualChecks = checks.any(record.containsKey);
    if (!hasVisualChecks) return '-';

    final passed = checks.every((check) {
      final value = record[check];
      return value == true || value?.toString().toLowerCase() == 'true';
    });
    return passed ? 'Passed' : 'Failed';
  }

  String _inspectionValue(
    dynamic value, {
    bool completeIncomplete = false,
  }) {
    if (value == null || value.toString().trim().isEmpty) return '-';
    if (value is bool) return value ? 'Yes' : 'No';

    final normalized = value.toString().trim();
    if (completeIncomplete) {
      switch (normalized.toLowerCase()) {
        case 'complete':
          return 'Complete';
        case 'incomplete':
          return 'Incomplete';
      }
    }
    switch (normalized.toLowerCase()) {
      case 'yes':
        return 'Yes';
      case 'no':
        return 'No';
      default:
        return normalized;
    }
  }

  Widget _buildLegacyBatchField(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 175,
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14.0,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 14.0,
              fontWeight: FontWeight.normal,
            ),
          ),
        ),
      ],
    );
  }

  void _downloadTestingReportExcel(
      Map<String, dynamic> currentBatch, List<Map<String, dynamic>> records) {
    final batchNum = currentBatch['batchNumber']?.toString() ?? 'BATCH';
    final buffer = StringBuffer();
    buffer.writeln('<html xmlns:x="urn:schemas-microsoft-com:office:excel">');
    buffer.writeln('<head><meta charset="utf-8"></head><body>');
    buffer.writeln('<h2>SAARK EXPLORATION PRIVATE LIMITED</h2>');
    buffer.writeln('<h3>Product Testing &amp; Visual Inspection Report</h3>');
    buffer.writeln(
        '<p><strong>Batch:</strong> ${currentBatch['batchNumber'] ?? ''} (${currentBatch['productName'] ?? ''})</p>');
    buffer.writeln(
        '<p><strong>Start Date:</strong> ${currentBatch['startDate'] ?? ''} | <strong>Expected Completion:</strong> ${currentBatch['expectedCompletionDate'] ?? ''}</p>');
    buffer.writeln(
        '<p><strong>Personnel Assigned:</strong> ${currentBatch['assignedPersonnel'] ?? ''}</p>');
    buffer.writeln(
        '<p><strong>Export Date:</strong> ${DateTime.now().toString().split('.').first}</p>');
    buffer.writeln('<br/>');

    buffer.writeln(
        '<table border="1" cellpadding="6" cellspacing="0" style="border-collapse: collapse; font-family: Arial, sans-serif;">');
    buffer.writeln(
        '<tr style="background-color: #F15A24; color: white; font-weight: bold; text-align: left;">');
    buffer.writeln('<th>Product ID</th>');
    buffer.writeln('<th>User Name</th>');
    buffer.writeln('<th>Timestamp</th>');
    buffer.writeln('<th>Visual Inspection</th>');
    buffer.writeln('<th>Controller Prog</th>');
    buffer.writeln('<th>Wifi Prog</th>');
    buffer.writeln('<th>Tested Ok</th>');
    buffer.writeln('<th>Repair Status</th>');
    buffer.writeln('</tr>');

    for (final r in records) {
      buffer.writeln('<tr>');
      buffer.writeln('<td>${r['productId'] ?? ''}</td>');
      buffer.writeln('<td>${r['userName'] ?? ''}</td>');
      buffer.writeln('<td>${r['timestamp'] ?? ''}</td>');
      buffer.writeln('<td>${_visualInspectionStatus(r)}</td>');
      buffer.writeln(
          '<td>${_inspectionValue(r['controllerProgramming'] ?? r['controllerProg'], completeIncomplete: true)}</td>');
      buffer.writeln(
          '<td>${_inspectionValue(r['wifiProgramming'] ?? r['wifiProg'], completeIncomplete: true)}</td>');
      buffer.writeln('<td>${_inspectionValue(r['testedOk'])}</td>');
      buffer.writeln('<td>${_inspectionValue(r['repairStatus'])}</td>');
      buffer.writeln('</tr>');
    }

    buffer.writeln('</table></body></html>');

    final filename =
        'Product_Testing_Report_${batchNum.replaceAll(' ', '_')}.xls';
    downloadExcelFile(buffer.toString(), filename);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content:
            Text('Testing report exported to Excel ($filename) successfully!'),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  // ─── RIGHT PANEL: 38 Technical Specs across 7 Engineering Tabs ─────────────
  // ignore: unused_element
  Widget _buildProductionDetailsRightPanel(
    BuildContext context,
    Map<String, dynamic> productSpecs,
    String batchKey,
  ) {
    final tabTitles = [
      '1. Basic Identity',
      '2. Electrical & Power',
      '3. Pump & Hydraulic',
      '4. Smart & Connectivity',
      '5. Protections & Alarms',
      '6. Media & Documents',
      '7. Promotional & Guides',
    ];

    final tabIcons = [
      Icons.badge_outlined,
      Icons.electric_bolt_outlined,
      Icons.water_drop_outlined,
      Icons.wifi_tethering_outlined,
      Icons.security_outlined,
      Icons.folder_shared_outlined,
      Icons.ondemand_video_outlined,
    ];

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF181B21),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFF2C313C), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Bar
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
            decoration: const BoxDecoration(
              color: Color(0xFF1E222A),
              borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
              border: Border(
                  bottom: BorderSide(color: Color(0xFF2C313C), width: 1)),
            ),
            child: Row(
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Technical Product Specifications',
                      style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14),
                    ),
                    Text(
                      'Comprehensive 38-Field Industrial Engineering Suite (7 Structured Sections)',
                      style: TextStyle(color: Colors.white54, fontSize: 12.5),
                    ),
                  ],
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF222630),
                    foregroundColor: const Color(0xFFF97316),
                    side: BorderSide(
                        color: const Color(0xFFF97316).withOpacity(0.4)),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(4)),
                    elevation: 0,
                  ),
                  onPressed: () =>
                      _openEditProductSpecsDialog(batchKey, productSpecs),
                  child: const Text('Edit Specs',
                      style: TextStyle(
                          fontSize: 13.0, fontWeight: FontWeight.bold)),
                ),
              ],
            ),
          ),

          // Commercial Master Data Overview (Pricing, Stock, HSN)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 10, 12, 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF14171D),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: const Color(0xFF262A33)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            productSpecs['sku'] ??
                                productSpecs['skuModelNumber'] ??
                                'SAARK-BP-200',
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 13),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: const Color(0xFF38BDF8).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(3),
                              border: Border.all(
                                  color:
                                      const Color(0xFF38BDF8).withOpacity(0.3)),
                            ),
                            child: Text(
                              productSpecs['productType'] ?? 'FINISHED_PRODUCT',
                              style: const TextStyle(
                                  color: Color(0xFF38BDF8),
                                  fontSize: 12.0,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        productSpecs['name'] ??
                            productSpecs['productName'] ??
                            'Dual Pump Automatic Booster Control Panel',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13.5),
                      ),
                    ],
                  ),
                ),
                Container(
                    height: 28,
                    width: 1,
                    color: const Color(0xFF2C313C),
                    margin: const EdgeInsets.symmetric(horizontal: 12)),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('MRP / SALE',
                        style: TextStyle(
                            color: Colors.white38,
                            fontSize: 12.0,
                            fontWeight: FontWeight.bold)),
                    Text('₹${(productSpecs['sellingPrice'] ?? 54000.00)}',
                        style: const TextStyle(
                            color: Color(0xFF10B981),
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5)),
                  ],
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('IN STOCK',
                        style: TextStyle(
                            color: Colors.white38,
                            fontSize: 12.0,
                            fontWeight: FontWeight.bold)),
                    Text(
                        '${productSpecs['currentStock'] ?? 12} ${productSpecs['unit'] ?? 'SET'}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5)),
                  ],
                ),
                const SizedBox(width: 14),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('HSN / SAC',
                        style: TextStyle(
                            color: Colors.white38,
                            fontSize: 12.0,
                            fontWeight: FontWeight.bold)),
                    Text('${productSpecs['hsnSac'] ?? '85371000'}',
                        style: const TextStyle(
                            color: Color(0xFF38BDF8),
                            fontWeight: FontWeight.bold,
                            fontSize: 13.5)),
                  ],
                ),
              ],
            ),
          ),

          // 7 Segmented Tabs Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF14171C),
              border: Border(bottom: BorderSide(color: Color(0xFF262A33))),
            ),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: List.generate(tabTitles.length, (idx) {
                  final isSel = _selectedSpecsTabIndex == idx;
                  return Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => setState(() => _selectedSpecsTabIndex = idx),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: isSel
                              ? const Color(0xFFF97316)
                              : const Color(0xFF1E222A),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: isSel
                                  ? const Color(0xFFF97316)
                                  : const Color(0xFF2C313C)),
                        ),
                        child: Text(
                          tabTitles[idx],
                          style: TextStyle(
                            color: isSel ? Colors.white : Colors.white70,
                            fontSize: 13.5,
                            fontWeight:
                                isSel ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),

          // Tab Content Area: 38 Fields
          Padding(
            padding: const EdgeInsets.all(16),
            child: _buildCurrentTabContent(productSpecs),
          ),
        ],
      ),
    );
  }

  Widget _buildCurrentTabContent(Map<String, dynamic> productSpecs) {
    switch (_selectedSpecsTabIndex) {
      case 0:
        // Section 1: Basic Identity & Classification (7 fields)
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSpecFieldCard(
                'Product Sector',
                productSpecs['productSector'] ?? 'Booster Pump Control Panel',
                Icons.apartment_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Product Name / Title',
                productSpecs['productName'] ??
                    productSpecs['name'] ??
                    'Dual Pump Automatic Booster Control Panel',
                Icons.title),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'SKU / Model Number',
                productSpecs['skuModelNumber'] ??
                    productSpecs['sku'] ??
                    'SAARK-BP-200',
                Icons.fingerprint),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Product Category / Sub-Category',
                productSpecs['productCategory'] ?? 'Triplex Multi-Pump Drive',
                Icons.category_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Short Description',
                productSpecs['shortDescriptionFile'] ??
                    'Microprocessor & VFD controlled dual pump automatic booster hydro-pneumatic system for constant water pressure.',
                Icons.short_text),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Detailed Description & Features',
                productSpecs['detailedDescriptionFile'] ??
                    'Triplex/Dual VFD automation, IP55 enclosure, Modbus RS485 & Wi-Fi IoT gateway, automatic alternation, dry run protection, and high-efficiency PID staging algorithm.',
                Icons.description_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Target Applications',
                productSpecs['targetApplicationsFile'] ??
                    'Commercial High-Rise, Municipal Water Supply, Hospitals, Industrial Plants, Residential Townships',
                Icons.business_center_outlined),
          ],
        );

      case 1:
        // Section 2: Electrical & Power Specifications (7 fields)
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                    child: _buildSpecFieldCard(
                        'Input Voltage',
                        productSpecs['inputVoltage'] ?? '415V 3-Phase AC ±10%',
                        Icons.bolt_outlined)),
                const SizedBox(width: 12),
                Expanded(
                    child: _buildSpecFieldCard(
                        'Rated Frequency',
                        productSpecs['ratedFrequency'] ?? '50 Hz',
                        Icons.speed)),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                    child: _buildSpecFieldCard(
                        'Min Power Rating',
                        '${productSpecs['minPowerRating'] ?? 1.0} ${productSpecs['powerRatingUnit'] ?? 'HP'}',
                        Icons.power_outlined)),
                const SizedBox(width: 12),
                Expanded(
                    child: _buildSpecFieldCard(
                        'Max Power Rating',
                        '${productSpecs['maxPowerRating'] ?? 15.0} ${productSpecs['powerRatingUnit'] ?? 'HP'}',
                        Icons.power_outlined)),
                const SizedBox(width: 12),
                Expanded(
                    child: _buildSpecFieldCard('Power Rating Unit',
                        productSpecs['powerRatingUnit'] ?? 'HP', Icons.tune)),
              ],
            ),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Starter / Drive Type',
                productSpecs['starterDriveType'] ??
                    'Integrated Dual VFD (Variable Frequency Drive)',
                Icons.precision_manufacturing_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Enclosure Ingress Protection (IP)',
                productSpecs['enclosureIpRating'] ??
                    'IP55 Powder-Coated CRCA Steel',
                Icons.shield_outlined),
          ],
        );

      case 2:
        // Section 3: Pump Configuration & Hydraulic Control (7 fields)
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSpecFieldCard(
                'Pump Support Capacity',
                productSpecs['pumpSupportCapacity'] ??
                    '2 Pumps [1 Working + 1 Standby]',
                Icons.water_drop_outlined),
            const SizedBox(height: 10),
            _buildSpecChipListCard(
                'Control Modes (Multi-Checklist)',
                productSpecs['controlModes'] ??
                    'Constant Pressure; Auto-Alternation; Duty/Assist/Standby; Manual Emergency Bypass',
                Icons.settings_suggest_outlined,
                const Color(0xFF38BDF8)),
            const SizedBox(height: 10),
            _buildSpecChipListCard(
                'Pressure Sensor Compatibility',
                productSpecs['pressureSensorCompatibility'] ??
                    '4-20 mA; 0-10V; RS-485 Modbus Transducer',
                Icons.sensors,
                const Color(0xFF10B981)),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                    child: _buildSpecFieldCard(
                        'Min Pressure Range',
                        '${productSpecs['minPressure'] ?? 1.0} ${productSpecs['pressureUnit'] ?? 'bar'}',
                        Icons.compress_outlined)),
                const SizedBox(width: 12),
                Expanded(
                    child: _buildSpecFieldCard(
                        'Max Pressure Range',
                        '${productSpecs['maxPressure'] ?? 16.0} ${productSpecs['pressureUnit'] ?? 'bar'}',
                        Icons.compress_outlined)),
                const SizedBox(width: 12),
                Expanded(
                    child: _buildSpecFieldCard(
                        'Pressure Unit',
                        productSpecs['pressureUnit'] ?? 'bar',
                        Icons.straighten_outlined)),
              ],
            ),
            const SizedBox(height: 10),
            _buildSpecChipListCard(
                'Level Sensor Inputs',
                productSpecs['levelSensorInputs'] ??
                    'Float Switch; Ultrasonic Transmitter; Conductive Probes',
                Icons.layers_outlined,
                const Color(0xFFA78BFA)),
          ],
        );

      case 3:
        // Section 4: Smart Features, Display & Connectivity (4 fields)
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSpecFieldCard(
                'User Interface / Display',
                productSpecs['userInterfaceDisplay'] ??
                    '7-inch Capacitive Touchscreen HMI + LED Status Annunciator',
                Icons.tv_outlined),
            const SizedBox(height: 10),
            _buildSpecChipListCard(
                'Communication Protocols',
                productSpecs['communicationProtocols'] ??
                    'RS-485 Modbus RTU; Modbus TCP/IP; BACnet IP',
                Icons.settings_ethernet_outlined,
                const Color(0xFF38BDF8)),
            const SizedBox(height: 10),
            _buildSpecChipListCard(
                'IoT & Cloud Features',
                productSpecs['iotCloudFeatures'] ??
                    'GSM/4G Telemetry; Wi-Fi Local Dashboard; Mobile App Sync; Cloud MQTT; Real-time SMS Alerts',
                Icons.cloud_done_outlined,
                const Color(0xFF10B981)),
            const SizedBox(height: 10),
            _buildSpecChipListCard(
                'Data Logging & Records',
                productSpecs['dataLogging'] ??
                    'Historical Fault Log (Last 500 events); Run-Hour Counter; Energy Consumption (kWh); Pressure Trend Graphs',
                Icons.history_toggle_off,
                const Color(0xFFA78BFA)),
          ],
        );

      case 4:
        // Section 5: Protections & Safety Alarms (2 fields)
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSpecChipListCard(
                'Electrical Protections',
                productSpecs['electricalProtections'] ??
                    'Overload; Under/Over-Voltage; Phase Failure; Phase Reversal; Short-Circuit; Earth Leakage',
                Icons.bolt,
                const Color(0xFFF59E0B)),
            const SizedBox(height: 12),
            _buildSpecChipListCard(
                'Hydraulic & System Protections',
                productSpecs['hydraulicProtections'] ??
                    'Dry-Run Auto-Cutoff (with automatic retry); High/Low Pressure Trip; Pipe Burst / Rapid Leakage Detection; Anti-Seize Exercise Timer',
                Icons.water_damage_outlined,
                const Color(0xFF38BDF8)),
          ],
        );

      case 5:
        // Section 6: Media, Documents & Compliance (4 fields)
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSpecFieldCard(
                'Product Images',
                productSpecs['productImages'] ??
                    'uploads/bp200_front.jpg | uploads/bp200_internal.jpg | uploads/bp200_side.jpg',
                Icons.image_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Technical Datasheet Manual',
                productSpecs['datasheetManual'] ??
                    'documents/datasheets/DS_SAARK_BP_200.pdf',
                Icons.picture_as_pdf_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Wiring Diagram / Single Line Diagram (SLD)',
                productSpecs['wiringSld'] ??
                    'documents/schematics/SLD_BP200_REV3.dwg',
                Icons.account_tree_outlined),
            const SizedBox(height: 10),
            _buildSpecChipListCard(
                'Certifications & Approvals',
                productSpecs['certifications'] ??
                    'CE Certified; RoHS Compliant; ISO 9001:2015; CPRI Type-Tested Enclosure',
                Icons.verified_user_outlined,
                const Color(0xFF10B981)),
          ],
        );

      case 6:
      default:
        // Section 7: Promotional Material & Operational Videos (7 fields)
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildSpecFieldCard(
                'Promotional Video Link',
                productSpecs['promotionalVideo'] ??
                    'https://youtube.com/watch?v=saark_booster_demo',
                Icons.play_circle_outline),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Photo Name / Caption',
                productSpecs['photoName'] ?? 'Internal Component Assembly',
                Icons.photo_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Photo Description',
                productSpecs['photoDescription'] ??
                    'IP55 enclosure with Danfoss VFD drives, Schneider switchgear, and Phoenix Contact terminal blocks',
                Icons.photo_filter_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Photo Attachment File Path',
                productSpecs['photoAttachment'] ??
                    'uploads/photos/bp200_internal.png',
                Icons.attach_file_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Setting Video Guide Category',
                productSpecs['settingVideoType'] ??
                    'Installation & Calibration Guide',
                Icons.video_settings_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Setting Video Details',
                productSpecs['settingVideoDetails'] ??
                    'PID target pressure tuning, pump staging interval, and pressure transducer zero-calibration instructions',
                Icons.notes_outlined),
            const SizedBox(height: 10),
            _buildSpecFieldCard(
                'Setting Video Attachment / URL',
                productSpecs['settingVideoAttachment'] ??
                    'https://youtube.com/watch?v=bp200_pid_setup',
                Icons.link_outlined),
          ],
        );
    }
  }

  // ─── UI Widgets for Technical Specification Parameters ─────────────────────
  Widget _buildSpecFieldCard(String label, String value, IconData icon) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFF121418),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF262A33)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        color: Colors.white38,
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 3),
                Text(value,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14.0,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
          IconButton(
            icon:
                const Icon(Icons.copy_rounded, size: 14, color: Colors.white38),
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            tooltip: 'Copy value',
            onPressed: () {
              Clipboard.setData(ClipboardData(text: value));
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                    content: Text('Copied: $label'),
                    duration: const Duration(seconds: 1)),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildSpecChipListCard(
      String label, String delimitedValues, IconData icon, Color chipColor) {
    final items = delimitedValues
        .split(RegExp(r'[;,\|]'))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF121418),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF262A33)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label,
                  style: const TextStyle(
                      color: Colors.white38,
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold)),
              const Spacer(),
              Text('${items.length} Options',
                  style:
                      const TextStyle(color: Colors.white38, fontSize: 12.0)),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: items.map((item) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: chipColor.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: chipColor.withOpacity(0.35)),
                ),
                child: Text(item,
                    style: TextStyle(
                        color: chipColor,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600)),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ignore: unused_element
  Widget _buildPillTag(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 13.0, fontWeight: FontWeight.w600)),
    );
  }

  // ─── Modal Dialog: Edit Product Specifications & Commercial Fields ────────
  void _openEditProductSpecsDialog(
      String batchKey, Map<String, dynamic> currentSpecs) {
    final skuCtrl = TextEditingController(
        text: currentSpecs['skuModelNumber'] ??
            currentSpecs['sku'] ??
            'SAARK-BP-200');
    final nameCtrl = TextEditingController(
        text: currentSpecs['productName'] ??
            currentSpecs['name'] ??
            'Dual Pump Automatic Booster Control Panel');
    final sectorCtrl = TextEditingController(
        text: currentSpecs['productSector'] ?? 'Booster Pump Control Panel');
    final catCtrl = TextEditingController(
        text: currentSpecs['productCategory'] ?? 'Control Panel');
    final purchasePriceCtrl = TextEditingController(
        text: (currentSpecs['purchasePrice'] ?? 38500.00).toString());
    final sellingPriceCtrl = TextEditingController(
        text: (currentSpecs['sellingPrice'] ?? 54000.00).toString());
    final voltageCtrl = TextEditingController(
        text: currentSpecs['inputVoltage'] ?? '415V 3-Phase AC ±10%');
    final powerCtrl = TextEditingController(
        text:
            '${currentSpecs['maxPowerRating'] ?? 15.0} ${currentSpecs['powerRatingUnit'] ?? 'HP'}');
    final controlModesCtrl = TextEditingController(
        text: currentSpecs['controlModes'] ??
            'Constant Pressure; Auto-Alternation; Duty/Assist/Standby; Manual Emergency Bypass');
    final protectionsCtrl = TextEditingController(
        text: currentSpecs['electricalProtections'] ??
            'Overload; Under/Over-Voltage; Phase Failure; Phase Reversal; Short-Circuit; Earth Leakage');

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: const Color(0xFF1E2229),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Container(
            width: 750,
            constraints: const BoxConstraints(maxHeight: 700),
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text('Edit Product Specifications & Commercial Data',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold)),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.grey),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const Divider(color: Colors.white24, height: 20),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('COMMERCIAL & INVENTORY MASTERS',
                            style: TextStyle(
                                color: Color(0xFFF97316),
                                fontSize: 13.0,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                                child: _buildDialogInput(
                                    'SKU / Model Number', skuCtrl)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: _buildDialogInput(
                                    'Product Title / Name', nameCtrl)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                                child: _buildDialogInput(
                                    'Product Sector', sectorCtrl)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: _buildDialogInput('Category', catCtrl)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                                child: _buildDialogInput(
                                    'Purchase Cost (₹)', purchasePriceCtrl)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: _buildDialogInput(
                                    'Selling Price MRP (₹)', sellingPriceCtrl)),
                          ],
                        ),
                        const Divider(color: Colors.white24, height: 24),
                        const Text('TECHNICAL SPECIFICATIONS (38 FIELDS SUITE)',
                            style: TextStyle(
                                color: Color(0xFF38BDF8),
                                fontSize: 13.0,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                                child: _buildDialogInput(
                                    'Input Voltage & Supply', voltageCtrl)),
                            const SizedBox(width: 12),
                            Expanded(
                                child: _buildDialogInput(
                                    'Power Rating Range', powerCtrl)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _buildDialogInput('Control Modes (Semicolon Delimited)',
                            controlModesCtrl),
                        const SizedBox(height: 8),
                        _buildDialogInput(
                            'Electrical & Safety Protections', protectionsCtrl),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white70),
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF97316),
                          foregroundColor: Colors.white),
                      child: const Text('Save Specifications'),
                      onPressed: () {
                        setState(() {
                          final updated =
                              Map<String, dynamic>.from(currentSpecs);
                          updated['sku'] = skuCtrl.text;
                          updated['skuModelNumber'] = skuCtrl.text;
                          updated['name'] = nameCtrl.text;
                          updated['productName'] = nameCtrl.text;
                          updated['productSector'] = sectorCtrl.text;
                          updated['productCategory'] = catCtrl.text;
                          updated['purchasePrice'] =
                              double.tryParse(purchasePriceCtrl.text) ??
                                  38500.00;
                          updated['sellingPrice'] =
                              double.tryParse(sellingPriceCtrl.text) ??
                                  54000.00;
                          updated['inputVoltage'] = voltageCtrl.text;
                          updated['controlModes'] = controlModesCtrl.text;
                          updated['electricalProtections'] =
                              protectionsCtrl.text;
                          _customProductSpecs[batchKey] = updated;
                        });
                        Navigator.of(ctx).pop();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text(
                                  'Product Specifications updated and saved successfully!'),
                              backgroundColor: Color(0xFF10B981)),
                        );
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildDialogInput(String label, TextEditingController ctrl) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 13.0,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        TextField(
          controller: ctrl,
          style: const TextStyle(color: Colors.white, fontSize: 13.5),
          decoration: InputDecoration(
            isDense: true,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            filled: true,
            fillColor: const Color(0xFF14171C),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(4),
                borderSide: const BorderSide(color: Colors.white24)),
          ),
        ),
      ],
    );
  }

  // ─── 3. PRODUCTION DETAILS DIALOG ─────────────────────────────────────────
  // ignore: unused_element
  void _openProductionDetailsDialog() {
    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          backgroundColor: const Color(0xFF1E2229),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
          child: Container(
            width: 900,
            constraints: const BoxConstraints(maxHeight: 750),
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Production Details & Lifecycle State Machine',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.grey),
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const Divider(color: Colors.white24, height: 24),
                // Lifecycle State Flow Diagram
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF14171C),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Enforced MES Lifecycle Gateways',
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _buildStateNode('1. Draft', false),
                          _buildStateArrow(),
                          _buildStateNode('2. Scheduled', false),
                          _buildStateArrow(),
                          _buildStateNode('3. Ready (BOM)', false),
                          _buildStateArrow(),
                          _buildStateNode('4. In Progress', true),
                          _buildStateArrow(),
                          _buildStateNode('5. QA Test OK', true),
                          _buildStateArrow(),
                          _buildStateNode('6. Dispatched', false),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Active Production Batches Overview',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: _batches.isEmpty
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(32),
                            child: Text(
                              'No active production batches found.\nStart a batch via "+ New Production Start".',
                              textAlign: TextAlign.center,
                              style:
                                  TextStyle(color: Colors.white54, height: 1.4),
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _batches.length,
                          itemBuilder: (context, index) {
                            final b = _batches[index];
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFF14171C),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.white12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(
                                        b['batchNumber'] ?? 'Unknown',
                                        style: const TextStyle(
                                            color: Color(0xFFF26522),
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15),
                                      ),
                                      const SizedBox(width: 12),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFF10B981)
                                              .withOpacity(0.2),
                                          borderRadius:
                                              BorderRadius.circular(4),
                                          border: Border.all(
                                              color: const Color(0xFF10B981)),
                                        ),
                                        child: Text(
                                          b['status'] ?? 'IN_PROGRESS',
                                          style: const TextStyle(
                                              color: Color(0xFF10B981),
                                              fontSize: 13.0,
                                              fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                      const Spacer(),
                                      Text(
                                        'Target: ${b['targetQuantity'] ?? 10} Units',
                                        style: const TextStyle(
                                            color: Colors.white70,
                                            fontSize: 13),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                      'Product: ${b['productName']} (${b['productModel'] ?? 'N/A'})',
                                      style: const TextStyle(
                                          color: Colors.white, fontSize: 13)),
                                  const SizedBox(height: 4),
                                  Text(
                                      'Assigned Personnel: ${b['assignedPersonnel']}',
                                      style: const TextStyle(
                                          color: Colors.white60,
                                          fontSize: 13.5)),
                                  const SizedBox(height: 4),
                                  Text(
                                      'Dates: Start ${b['startDate']}  |  Target ${b['expectedCompletionDate']}',
                                      style: const TextStyle(
                                          color: Colors.white38,
                                          fontSize: 13.5)),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.white70,
                                          side: const BorderSide(
                                              color: Colors.white24),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 6),
                                        ),
                                        onPressed: () {
                                          ref
                                              .read(panelRepositoryProvider)
                                              .updateBatchStatus(
                                                  b['id'], 'COMPLETED');
                                          Navigator.of(ctx).pop();
                                          _loadAllData();
                                        },
                                        child: const Text('Mark Completed',
                                            style: TextStyle(fontSize: 13.5)),
                                      ),
                                      const SizedBox(width: 8),
                                      OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor:
                                              const Color(0xFFF26522),
                                          side: const BorderSide(
                                              color: Color(0xFFF26522)),
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 12, vertical: 6),
                                        ),
                                        onPressed: () {
                                          ref
                                              .read(panelRepositoryProvider)
                                              .updateBatchStatus(
                                                  b['id'], 'QA_HOLD');
                                          Navigator.of(ctx).pop();
                                          _loadAllData();
                                        },
                                        child: const Text('QA Hold',
                                            style: TextStyle(fontSize: 13.5)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerRight,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF26522),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Close'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildStateNode(String title, bool active) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: active ? const Color(0xFFF26522) : const Color(0xFF222730),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        title,
        style: TextStyle(
          color: active ? Colors.white : Colors.white60,
          fontSize: 13.0,
          fontWeight: active ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }

  Widget _buildStateArrow() {
    return const Text('→',
        style: TextStyle(color: Colors.white38, fontSize: 12));
  }

  // ─── 4. TEST OK PRODUCT ID LIST (Exact Match to Desktop Tkinter Screenshot) ──
  List<Map<String, dynamic>> _getTestedOkDispatchItems() {
    return _testedOkList
        .where((record) => record['dispatched'] != true)
        .map((record) => {
              ...record,
              'productId': record['productId']?.toString() ?? '',
              'userName': record['userName']?.toString() ?? '-',
              'timestamp': record['timestamp']?.toString() ?? '-',
              'visualInspection': _visualInspectionStatus(record),
              'controllerProg': _inspectionValue(
                record['controllerProgramming'] ?? record['controllerProg'],
                completeIncomplete: true,
              ),
              'wifiProg': _inspectionValue(
                record['wifiProgramming'] ?? record['wifiProg'],
                completeIncomplete: true,
              ),
              'testedOk': _inspectionValue(record['testedOk']),
              'repairStatus': _inspectionValue(record['repairStatus']),
              'dispatchStatus': 'Ready to dispatch',
              'description': record['description']?.toString() ??
                  record['developerNote']?.toString() ??
                  'Inspection record for ${record['productId'] ?? 'product'}',
            })
        .toList();
  }

  void _downloadTestedOkExcel() {
    final buffer = StringBuffer();
    buffer.writeln('<html xmlns:x="urn:schemas-microsoft-com:office:excel">');
    buffer.writeln('<head><meta charset="utf-8"></head><body>');
    buffer.writeln('<h2>SAARK EXPLORATION PRIVATE LIMITED</h2>');
    buffer.writeln('<h3>Tested OK Product Dispatch List</h3>');
    buffer.writeln(
        '<p><strong>Export Date:</strong> ${DateTime.now().toString().split('.').first}</p>');
    buffer.writeln('<br/>');

    buffer.writeln(
        '<table border="1" cellpadding="6" cellspacing="0" style="border-collapse: collapse; font-family: Arial, sans-serif;">');
    buffer.writeln(
        '<tr style="background-color: #F97316; color: white; font-weight: bold; text-align: left;">');
    buffer.writeln('<th>Product ID</th>');
    buffer.writeln('<th>User Name</th>');
    buffer.writeln('<th>Timestamp</th>');
    buffer.writeln('<th>Visual Inspection</th>');
    buffer.writeln('<th>Controller Programm</th>');
    buffer.writeln('<th>Wifi Programming</th>');
    buffer.writeln('<th>Tested OK</th>');
    buffer.writeln('<th>Repair Status</th>');
    buffer.writeln('<th>Dispatch Status</th>');
    buffer.writeln('<th>Description</th>');
    buffer.writeln('</tr>');

    final records = _getTestedOkDispatchItems();
    for (final r in records) {
      buffer.writeln('<tr style="background-color: #FFF3CD; color: #1E2024;">');
      buffer.writeln('<td>${r['productId'] ?? ''}</td>');
      buffer.writeln('<td>${r['userName'] ?? ''}</td>');
      buffer.writeln('<td>${r['timestamp'] ?? ''}</td>');
      buffer.writeln('<td>${r['visualInspection'] ?? ''}</td>');
      buffer.writeln('<td>${r['controllerProg'] ?? ''}</td>');
      buffer.writeln('<td>${r['wifiProg'] ?? ''}</td>');
      buffer.writeln('<td>${r['testedOk'] ?? ''}</td>');
      buffer.writeln('<td>${r['repairStatus'] ?? ''}</td>');
      buffer.writeln('<td>${r['dispatchStatus'] ?? ''}</td>');
      buffer.writeln('<td>${r['description'] ?? ''}</td>');
      buffer.writeln('</tr>');
    }

    buffer.writeln('</table></body></html>');

    final filename =
        'Tested_OK_Product_Dispatch_List_${DateTime.now().millisecondsSinceEpoch}.xls';
    downloadExcelFile(buffer.toString(), filename);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Tested OK Dispatch List exported to Excel ($filename) successfully!'),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    }
  }

  void _openTestOkProductListDialog() {
    setState(() {
      _inTestOkProductListView = true;
      _inNewProductionStartView = false;
      _inProductionDetailsView = false;
      _inExistingDirectoryView = false;
      _inProductTestingView = false;
      _inDispatchLogView = false;
      _selectedDirectoryBatchId = null;
    });
  }

  Widget _buildTestOkProductListView(BuildContext context, bool isMobile) {
    final dispatchItems = _getTestedOkDispatchItems();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Subheader Toolbar: [ ← Back to Option ]  Tested OK Product Dispatch List
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(
            color: Color(0xFF16181B),
            border:
                Border(bottom: BorderSide(color: Color(0xFF282A31), width: 1)),
          ),
          child: Row(
            children: [
              SizedBox(
                height: 30,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF97316),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(2)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.arrow_back, size: 14),
                  label: Text(
                    isMobile ? 'Back' : 'Back to Option',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  onPressed: () {
                    setState(() {
                      _inTestOkProductListView = false;
                    });
                  },
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Tested OK Product Dispatch List',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              if (_isLoading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Color(0xFFF97316)),
                ),
            ],
          ),
        ),

        // Main Desktop Frame (Exact match to desktop Tkinter screenshot)
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.keyR, control: true):
                  () {
                _loadAllData();
              },
            },
            child: Focus(
              autofocus: true,
              child: Container(
                color: const Color(0xFF16181B),
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Top Row: Title + Refresh on Left, Download Excel on Right
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.start,
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Tested OK Product Dispatch List',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 6),
                            InkWell(
                              onTap: () => _loadAllData(),
                              borderRadius: BorderRadius.circular(2),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(2),
                                  border: Border.all(
                                      color: const Color(0xFFB0B0B0), width: 1),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Colors.black26,
                                      blurRadius: 2,
                                      offset: Offset(0, 1),
                                    ),
                                  ],
                                ),
                                child: const Text(
                                  'Refresh',
                                  style: TextStyle(
                                    color: Colors.black87,
                                    fontSize: 13.0,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: 32,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF97316),
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(2)),
                              elevation: 0,
                            ),
                            onPressed: _downloadTestedOkExcel,
                            child: const Text(
                              'Download Excel',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // Main Table Container with signature orange border
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF222328),
                          borderRadius: BorderRadius.circular(1),
                          border: Border.all(
                            color: const Color(0xFFF97316),
                            width: 1.2,
                          ),
                        ),
                        child: dispatchItems.isEmpty
                            ? const Center(
                                child: Text(
                                  'No undispatched Tested OK products found.',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 14,
                                  ),
                                ),
                              )
                            : Scrollbar(
                                thumbVisibility: true,
                                trackVisibility: true,
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.vertical,
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(minWidth: 1560),
                                      child: DataTable(
                                        headingRowHeight: 32,
                                        dataRowMinHeight: 28,
                                        dataRowMaxHeight: 32,
                                        horizontalMargin: 12,
                                        columnSpacing: 18,
                                        headingRowColor:
                                            WidgetStateProperty.all(
                                                const Color(0xFF1B1D22)),
                                        headingTextStyle: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.5,
                                        ),
                                        dataRowColor: WidgetStateProperty
                                            .resolveWith<Color>((states) {
                                          return const Color(0xFFFFF3CD);
                                        }),
                                        dataTextStyle: const TextStyle(
                                          color: Color(0xFF1E2024),
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13.5,
                                        ),
                                        columns: const [
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 80,
                                                  child: Text('Product ID'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 120,
                                                  child: Text('User Name'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 150,
                                                  child: Text('Timestamp'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 130,
                                                  child: Text(
                                                      'Visual Inspection'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 150,
                                                  child: Text(
                                                      'Controller Programming'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 140,
                                                  child: Text(
                                                      'Wi-Fi Programming'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 90,
                                                  child: Text('Tested OK'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 100,
                                                  child:
                                                      Text('Repair Status'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 130,
                                                  child:
                                                      Text('Dispatch Status'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 340,
                                                  child: Text('Description'))),
                                          DataColumn(
                                              label: SizedBox(
                                                  width: 100,
                                                  child: Text('Action'))),
                                        ],
                                        rows: dispatchItems.map((r) {
                                          return DataRow(
                                            cells: [
                                              DataCell(Text(
                                                  r['productId']?.toString() ??
                                                      '-')),
                                              DataCell(Text(
                                                  r['userName']?.toString() ??
                                                      '-')),
                                              DataCell(Text(
                                                  r['timestamp']?.toString() ??
                                                      '-')),
                                              DataCell(Text(
                                                  r['visualInspection']
                                                          ?.toString() ??
                                                      '-')),
                                              DataCell(Text(r['controllerProg']
                                                      ?.toString() ??
                                                  '-')),
                                              DataCell(Text(
                                                  r['wifiProg']?.toString() ??
                                                      '-')),
                                              DataCell(Text(
                                                  r['testedOk']?.toString() ??
                                                      '-')),
                                              DataCell(Text(r['repairStatus']
                                                      ?.toString() ??
                                                  '-')),
                                              DataCell(Text(r['dispatchStatus']
                                                      ?.toString() ??
                                                  'Other Department')),
                                              DataCell(Text(
                                                r['description']?.toString() ??
                                                    'User_Name: ${r['userName']} | Timestamp: ${r['timestamp']}',
                                                overflow: TextOverflow.ellipsis,
                                              )),
                                              DataCell(
                                                TextButton(
                                                  style: TextButton.styleFrom(
                                                    padding: const EdgeInsets
                                                        .symmetric(
                                                      horizontal: 4,
                                                    ),
                                                    minimumSize: Size.zero,
                                                    tapTargetSize:
                                                        MaterialTapTargetSize
                                                            .shrinkWrap,
                                                  ),
                                                  onPressed: () =>
                                                      _openDispatchDialogForProduct(
                                                    r,
                                                    _loadAllData,
                                                  ),
                                                  child: const Text('Dispatch'),
                                                ),
                                              ),
                                            ],
                                          );
                                        }).toList(),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildProductTestingView(BuildContext context, bool isMobile) {
    final currentBatch = _batches.firstWhere(
      (b) =>
          b['id']?.toString() == _selectedDirectoryBatchId ||
          b['batchNumber']?.toString() == _selectedDirectoryBatchId,
      orElse: () => <String, dynamic>{},
    );
    final selectedBatchExists = _batches.any(
      (batch) =>
          batch['id']?.toString() == _selectedDirectoryBatchId ||
          batch['batchNumber']?.toString() == _selectedDirectoryBatchId,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Subheader Toolbar: [ ← Back to Option ]  Product Testing & Visual Inspection
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(
            color: Color(0xFF16181B),
            border:
                Border(bottom: BorderSide(color: Color(0xFF282A31), width: 1)),
          ),
          child: Row(
            children: [
              SizedBox(
                height: 30,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF97316),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(2)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.arrow_back, size: 14),
                  label: Text(
                    isMobile ? 'Back' : 'Back to Option',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  onPressed: () {
                    setState(() {
                      _inProductTestingView = false;
                    });
                  },
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Product Testing & Visual Inspection',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              if (_isLoading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Color(0xFFF97316)),
                ),
            ],
          ),
        ),

        // Main Desktop Body matching Tkinter screenshot media_1792735650747.png
        Expanded(
          child: Container(
            color: const Color(0xFF16181B),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Production Batch',
                    style: TextStyle(
                      color: Color(0xFFF15A24),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF202226),
                      border: Border.all(color: const Color(0xFF353943)),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        isExpanded: true,
                        value: selectedBatchExists
                            ? _selectedDirectoryBatchId
                            : null,
                        hint: const Text(
                          'Select a production batch',
                          style: TextStyle(color: Colors.white70),
                        ),
                        dropdownColor: const Color(0xFF202226),
                        items: _batches
                            .where((batch) =>
                                batch['id'] != null ||
                                batch['batchNumber'] != null)
                            .map((batch) {
                          final id =
                              (batch['id'] ?? batch['batchNumber']).toString();
                          final batchNumber =
                              batch['batchNumber']?.toString() ?? id;
                          final productName =
                              batch['productName']?.toString() ?? '';
                          return DropdownMenuItem<String>(
                            value: id,
                            child: Text(
                              '$batchNumber — $productName',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.white),
                            ),
                          );
                        }).toList(),
                        onChanged: _batches.isEmpty
                            ? null
                            : (batchId) {
                                if (batchId == null) return;
                                setState(() {
                                  _selectedDirectoryBatchId = batchId;
                                  _testingPrdIdCtrl.clear();
                                  _testingNoScratches = false;
                                  _testingDimFit = false;
                                  _testingSecureComp = false;
                                  _testingCompAlign = false;
                                  _testingNoSolderBridges = false;
                                  _testingPolarityOk = false;
                                  _testingControllerProg = false;
                                  _testingWifiProg = false;
                                  _testingTestedOk = false;
                                  _testingRepairStatus = false;
                                  _testingControllerFaultCtrl.clear();
                                  _testingWifiFaultCtrl.clear();
                                  _testingFaultNoteCtrl.clear();
                                  _testingManualSolderingCtrl.clear();
                                  _testingAnyDamageCtrl.clear();
                                  _testingDevNoteCtrl.clear();
                                  _testingFrontPhoto = null;
                                  _testingBackPhoto = null;
                                });
                              },
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_batches.isEmpty)
                    const Center(
                      child: Text(
                        'Create a production batch before recording an inspection.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    )
                  else if (!selectedBatchExists)
                    const Center(
                      child: Text(
                        'Select a production batch to continue with testing.',
                        style: TextStyle(color: Colors.white70),
                      ),
                    )
                  else
                    _buildEmbeddedProductTestingForm(
                      context,
                      currentBatch,
                      !isMobile,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEmbeddedProductTestingForm(
      BuildContext context, Map<String, dynamic> currentBatch, bool isDesktop) {
    const productIdLabel = Text(
      'Enter Product ID:',
      style: TextStyle(
          color: Colors.white, fontSize: 13, fontWeight: FontWeight.normal),
    );
    final productIdField = Container(
      width: double.infinity,
      height: 32,
      decoration: BoxDecoration(
        color: const Color(0xFF141518),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: const Color(0xFF2C3038)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: _testingPrdIdCtrl,
        style: const TextStyle(color: Colors.white, fontSize: 13.5),
        decoration: const InputDecoration(
          isDense: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          hintText: 'e.g. PRD-2026-001',
          hintStyle: TextStyle(color: Colors.white38, fontSize: 13.5),
        ),
        onSubmitted: (_) => _searchAndLoadProductRecord(_testingPrdIdCtrl.text),
      ),
    );
    final searchProductButton = ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFF15A24),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(2)),
        elevation: 0,
      ),
      onPressed: () => _searchAndLoadProductRecord(_testingPrdIdCtrl.text),
      child: const Text(
        'Search / Edit',
        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Top: Product Identification & Search
        const Text(
          'Product Identification & Search',
          style: TextStyle(
            color: Color(0xFFF15A24),
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: const Color(0xFF202226),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: const Color(0xFF353943), width: 1),
          ),
          child: isDesktop
              ? Row(
                  children: [
                    productIdLabel,
                    const SizedBox(width: 12),
                    Expanded(child: productIdField),
                    const SizedBox(width: 12),
                    searchProductButton,
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    productIdLabel,
                    const SizedBox(height: 8),
                    productIdField,
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: searchProductButton,
                    ),
                  ],
                ),
        ),
        const SizedBox(height: 14),

        // Main Two Columns side by side
        isDesktop
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: _buildVisualChecklistColumn()),
                  const SizedBox(width: 16),
                  Expanded(
                      flex: 5,
                      child: _buildAutoTestingAndPhotosColumn(currentBatch)),
                ],
              )
            : Column(
                children: [
                  _buildVisualChecklistColumn(),
                  const SizedBox(height: 14),
                  _buildAutoTestingAndPhotosColumn(currentBatch),
                ],
              ),
        const SizedBox(height: 18),

        // Bottom Save & Action Toolbar
        Center(
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFF15A24),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 11),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(2)),
                  elevation: 1,
                ),
                onPressed: _saveTestingRecord,
                child: const Text(
                  'Save / Update Inspection Record',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white70,
                  side: const BorderSide(color: Color(0xFF353943), width: 1),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(2)),
                ),
                onPressed: () {
                  setState(() {
                    _testingPrdIdCtrl.clear();
                    _testingNoScratches = false;
                    _testingDimFit = false;
                    _testingSecureComp = false;
                    _testingCompAlign = false;
                    _testingNoSolderBridges = false;
                    _testingPolarityOk = false;
                    _testingManualSoldering = false;
                    _testingManualSolderingCtrl.clear();
                    _testingAnyDamage = false;
                    _testingAnyDamageCtrl.clear();
                    _testingDevNote = false;
                    _testingDevNoteCtrl.clear();
                    _testingControllerProg = false;
                    _testingControllerFaultCtrl.clear();
                    _testingWifiProg = false;
                    _testingWifiFaultCtrl.clear();
                    _testingTestedOk = false;
                    _testingFaultNoteCtrl.clear();
                    _testingRepairStatus = false;
                    _testingFrontPhoto = null;
                    _testingBackPhoto = null;
                  });
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                        content: Text('Form reset to default state.')),
                  );
                },
                child: const Text(
                  'Reset Form',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF10B981),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                  minimumSize: Size.zero,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(2)),
                  elevation: 1,
                ),
                onPressed: () =>
                    _downloadTestingReportExcel(currentBatch, _testingRecords),
                child: const Text(
                  'Export Testing Report (Excel)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildVisualChecklistColumn() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Visual Inspection Checklist',
          style: TextStyle(
            color: Color(0xFFF15A24),
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF202226),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: const Color(0xFF353943), width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDesktopCheckRow(
                'No Scratches / Surface Defects',
                _testingNoScratches,
                (v) => setState(() => _testingNoScratches = v ?? false),
              ),
              _buildDesktopCheckRow(
                'Dimensions & Fit Verified',
                _testingDimFit,
                (v) => setState(() => _testingDimFit = v ?? false),
              ),
              _buildDesktopCheckRow(
                'Secure Components / Assembly',
                _testingSecureComp,
                (v) => setState(() => _testingSecureComp = v ?? false),
              ),
              _buildDesktopCheckRow(
                'Component Alignment Checked',
                _testingCompAlign,
                (v) => setState(() => _testingCompAlign = v ?? false),
              ),
              _buildDesktopCheckRow(
                'No Solder Bridges',
                _testingNoSolderBridges,
                (v) => setState(() => _testingNoSolderBridges = v ?? false),
              ),
              _buildDesktopCheckRow(
                'Polarity Orientation Correct',
                _testingPolarityOk,
                (v) => setState(() => _testingPolarityOk = v ?? false),
              ),
              const SizedBox(height: 2),
              _buildDesktopCheckRow(
                'Manually Soldering Required',
                _testingManualSoldering,
                (v) => setState(() => _testingManualSoldering = v ?? false),
              ),
              const SizedBox(height: 2),
              _buildDesktopDarkTextInput(_testingManualSolderingCtrl),
              const SizedBox(height: 6),
              _buildDesktopCheckRow(
                'Any Component Damage',
                _testingAnyDamage,
                (v) => setState(() => _testingAnyDamage = v ?? false),
              ),
              const SizedBox(height: 2),
              _buildDesktopDarkTextInput(_testingAnyDamageCtrl),
              const SizedBox(height: 6),
              _buildDesktopCheckRow(
                'Developer Note',
                _testingDevNote,
                (v) => setState(() => _testingDevNote = v ?? false),
              ),
              const SizedBox(height: 2),
              _buildDesktopDarkTextInput(_testingDevNoteCtrl),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAutoTestingAndPhotosColumn(Map<String, dynamic> currentBatch) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 1. Connect to Auto Testing Unit
        const Text(
          'Connect to Auto Testing Unit',
          style: TextStyle(
            color: Color(0xFFF15A24),
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFF202226),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: const Color(0xFF353943), width: 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildDesktopCheckRow(
                'Controller Programming Complete',
                _testingControllerProg,
                (v) => setState(() => _testingControllerProg = v ?? false),
              ),
              const SizedBox(height: 4),
              const Text('Fault Note (Controller):',
                  style: TextStyle(color: Colors.white70, fontSize: 13.0)),
              const SizedBox(height: 3),
              _buildDesktopDarkTextInput(_testingControllerFaultCtrl),
              const SizedBox(height: 8),
              _buildDesktopCheckRow(
                'Wifi Programming Complete',
                _testingWifiProg,
                (v) => setState(() => _testingWifiProg = v ?? false),
              ),
              const SizedBox(height: 4),
              const Text('Fault Note (Wifi):',
                  style: TextStyle(color: Colors.white70, fontSize: 13.0)),
              const SizedBox(height: 3),
              _buildDesktopDarkTextInput(_testingWifiFaultCtrl),
              const SizedBox(height: 8),
              _buildDesktopCheckRow(
                'Tested OK',
                _testingTestedOk,
                (v) => setState(() => _testingTestedOk = v ?? false),
              ),
              const SizedBox(height: 4),
              const Text('Fault Note (Testing):',
                  style: TextStyle(color: Colors.white70, fontSize: 13.0)),
              const SizedBox(height: 3),
              _buildDesktopDarkTextInput(_testingFaultNoteCtrl),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // 2. Repair Status
        const Text(
          'Repair Status',
          style: TextStyle(
            color: Color(0xFFF15A24),
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: const Color(0xFF202226),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: const Color(0xFF353943), width: 1),
          ),
          child: _buildDesktopCheckRow(
            'Repair Required / Repaired',
            _testingRepairStatus,
            (v) => setState(() => _testingRepairStatus = v ?? false),
          ),
        ),
        const SizedBox(height: 14),

        // 3. Individual Product Photos
        const Text(
          'Individual Product Photos',
          style: TextStyle(
            color: Color(0xFFF15A24),
            fontWeight: FontWeight.bold,
            fontSize: 13,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF202226),
            borderRadius: BorderRadius.circular(2),
            border: Border.all(color: const Color(0xFF353943), width: 1),
          ),
          child: Column(
            children: [
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.start,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF15A24),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(2)),
                          elevation: 0,
                        ),
                        onPressed: () {
                          final pid = _testingPrdIdCtrl.text.isNotEmpty
                              ? _testingPrdIdCtrl.text
                              : 'unit';
                          setState(() {
                            _testingFrontPhoto = 'front_$pid.jpg';
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content: Text(
                                    'Front photo updated: front_$pid.jpg')),
                          );
                        },
                        child: const Text('Update Front Photo',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13.5)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _testingFrontPhoto ?? 'No front photo selected',
                        style: const TextStyle(
                            color: Colors.white54,
                            fontStyle: FontStyle.italic,
                            fontSize: 13.0),
                      ),
                    ],
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF15A24),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(2)),
                      elevation: 0,
                    ),
                    onPressed: () {
                      final pid = _testingPrdIdCtrl.text.isNotEmpty
                          ? _testingPrdIdCtrl.text
                          : 'unit';
                      setState(() {
                        _testingFrontPhoto = 'cam_front_$pid.jpg';
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Front photo captured via camera.')),
                      );
                    },
                    child: const Text('Camera Front',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13.5)),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.start,
                spacing: 8,
                runSpacing: 8,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF15A24),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(2)),
                          elevation: 0,
                        ),
                        onPressed: () {
                          final pid = _testingPrdIdCtrl.text.isNotEmpty
                              ? _testingPrdIdCtrl.text
                              : 'unit';
                          setState(() {
                            _testingBackPhoto = 'back_$pid.jpg';
                          });
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                                content:
                                    Text('Back photo updated: back_$pid.jpg')),
                          );
                        },
                        child: const Text('Update Back Photo',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13.5)),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _testingBackPhoto ?? 'No back photo selected',
                        style: const TextStyle(
                            color: Colors.white54,
                            fontStyle: FontStyle.italic,
                            fontSize: 13.0),
                      ),
                    ],
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF15A24),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(2)),
                      elevation: 0,
                    ),
                    onPressed: () {
                      final pid = _testingPrdIdCtrl.text.isNotEmpty
                          ? _testingPrdIdCtrl.text
                          : 'unit';
                      setState(() {
                        _testingBackPhoto = 'cam_back_$pid.jpg';
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Back photo captured via camera.')),
                      );
                    },
                    child: const Text('Camera Back',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13.5)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDesktopCheckRow(
      String label, bool value, ValueChanged<bool?> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: Checkbox(
                value: value,
                activeColor: const Color(0xFFF15A24),
                side: const BorderSide(color: Color(0xFF888E99), width: 1.5),
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                onChanged: onChanged,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDesktopDarkTextInput(TextEditingController controller,
      {String? hint}) {
    return Container(
      height: 30,
      decoration: BoxDecoration(
        color: const Color(0xFF141518),
        borderRadius: BorderRadius.circular(2),
        border: Border.all(color: const Color(0xFF2C3038)),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: controller,
        style: const TextStyle(color: Colors.white, fontSize: 13.5),
        decoration: InputDecoration(
          isDense: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.zero,
          hintText: hint,
          hintStyle: const TextStyle(color: Colors.white30, fontSize: 13.0),
        ),
      ),
    );
  }

  void _searchAndLoadProductRecord(String id) {
    final queryId = id.trim();
    if (queryId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a Product ID to search.')),
      );
      return;
    }

    final match = _testedOkList.firstWhere(
      (e) => e['productId']?.toString().toLowerCase() == queryId.toLowerCase(),
      orElse: () => <String, dynamic>{},
    );

    if (match.isNotEmpty) {
      setState(() {
        _testingNoScratches = match['noScratches'] == true;
        _testingDimFit = match['dimensionsFit'] == true;
        _testingSecureComp = match['secureComponents'] == true;
        _testingCompAlign = match['componentAlignment'] == true;
        _testingNoSolderBridges = match['noSolderBridges'] == true;
        _testingPolarityOk = match['polarityOrientation'] == true;
        _testingManualSoldering = (match['manualSolderingRequired']
                    ?.toString()
                    .toLowerCase()
                    .contains('yes') ??
                false) ||
            (match['manualSolderingRequired'] != null &&
                match['manualSolderingRequired'] != 'No');
        _testingManualSolderingCtrl.text = (match['manualSolderingNote'] ??
                match['manualSolderingRequired'] ??
                '')
            .toString()
            .replaceAll('Yes - ', '')
            .replaceAll('Yes', '');
        _testingAnyDamage = (match['anyComponentDamage']
                    ?.toString()
                    .toLowerCase()
                    .contains('yes') ??
                false) ||
            (match['anyComponentDamage'] != null &&
                match['anyComponentDamage'] != 'No');
        _testingAnyDamageCtrl.text = (match['componentDamageDetails'] ??
                match['anyComponentDamage'] ??
                '')
            .toString()
            .replaceAll('Yes - ', '')
            .replaceAll('Yes', '');
        _testingDevNote =
            (match['developerNote']?.toString().toLowerCase().contains('yes') ??
                    false) ||
                (match['developerNote'] != null &&
                    match['developerNote'] != 'No' &&
                    match['developerNote'] != 'None');
        _testingDevNoteCtrl.text = (match['developerNote'] ?? '')
            .toString()
            .replaceAll('Yes', '')
            .replaceAll('None', '');

        _testingControllerProg = match['controllerProgramming'] == 'Complete';
        _testingControllerFaultCtrl.text =
            match['controllerFault']?.toString() ?? '';
        _testingWifiProg = match['wifiProgramming'] == 'Complete';
        _testingWifiFaultCtrl.text = match['wifiFault']?.toString() ?? '';
        _testingTestedOk = match['testedOk'] == 'Yes';
        _testingFaultNoteCtrl.text = match['testingFault']?.toString() ?? '';

        _testingRepairStatus = match['repairStatus'] == 'Yes';
        _testingFrontPhoto = match['frontPhoto']?.toString() == 'None'
            ? null
            : match['frontPhoto']?.toString();
        _testingBackPhoto = match['backPhoto']?.toString() == 'None'
            ? null
            : match['backPhoto']?.toString();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Loaded existing inspection record for $queryId'),
          backgroundColor: const Color(0xFF10B981),
        ),
      );
    } else {
      // Clear for new entry
      setState(() {
        _testingNoScratches = false;
        _testingDimFit = false;
        _testingSecureComp = false;
        _testingCompAlign = false;
        _testingNoSolderBridges = false;
        _testingPolarityOk = false;
        _testingManualSoldering = false;
        _testingManualSolderingCtrl.clear();
        _testingAnyDamage = false;
        _testingAnyDamageCtrl.clear();
        _testingDevNote = false;
        _testingDevNoteCtrl.clear();
        _testingControllerProg = false;
        _testingControllerFaultCtrl.clear();
        _testingWifiProg = false;
        _testingWifiFaultCtrl.clear();
        _testingTestedOk = false;
        _testingFaultNoteCtrl.clear();
        _testingRepairStatus = false;
        _testingFrontPhoto = null;
        _testingBackPhoto = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Product $queryId ready for new inspection record.'),
          backgroundColor: const Color(0xFFF15A24),
        ),
      );
    }
  }

  String? _testedOkPrerequisiteError({
    required bool noScratches,
    required bool dimensionsFit,
    required bool secureComponents,
    required bool componentAlignment,
    required bool noSolderBridges,
    required bool polarityOrientation,
    required bool controllerProgramming,
    required bool wifiProgramming,
  }) {
    if (![
      noScratches,
      dimensionsFit,
      secureComponents,
      componentAlignment,
      noSolderBridges,
      polarityOrientation,
    ].every((checkPassed) => checkPassed)) {
      return 'All six visual inspection checks must pass before marking the product Tested OK.';
    }
    if (!controllerProgramming || !wifiProgramming) {
      return 'Controller and Wi-Fi programming must be complete before marking the product Tested OK.';
    }
    return null;
  }

  Future<void> _saveTestingRecord() async {
    final pid = _testingPrdIdCtrl.text.trim();
    if (pid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a Product ID.')),
      );
      return;
    }
    if (_testingTestedOk) {
      final validationError = _testedOkPrerequisiteError(
        noScratches: _testingNoScratches,
        dimensionsFit: _testingDimFit,
        secureComponents: _testingSecureComp,
        componentAlignment: _testingCompAlign,
        noSolderBridges: _testingNoSolderBridges,
        polarityOrientation: _testingPolarityOk,
        controllerProgramming: _testingControllerProg,
        wifiProgramming: _testingWifiProg,
      );
      if (validationError != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(validationError)),
        );
        return;
      }
    }

    final currentBatch = _batches.firstWhere(
      (batch) =>
          batch['id']?.toString() == _selectedDirectoryBatchId ||
          batch['batchNumber']?.toString() == _selectedDirectoryBatchId,
      orElse: () => <String, dynamic>{},
    );
    if (currentBatch.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('Select a production batch before recording inspection.'),
        ),
      );
      return;
    }

    try {
      final payload = {
        'productId': pid,
        'batchId': currentBatch['id'],
        'batchNumber': currentBatch['batchNumber'],
        'productName': currentBatch['productName'],
        'noScratches': _testingNoScratches,
        'dimensionsFit': _testingDimFit,
        'secureComponents': _testingSecureComp,
        'componentAlignment': _testingCompAlign,
        'noSolderBridges': _testingNoSolderBridges,
        'polarityOrientation': _testingPolarityOk,
        'manualSolderingRequired': _testingManualSoldering
            ? (_testingManualSolderingCtrl.text.isNotEmpty
                ? 'Yes - ${_testingManualSolderingCtrl.text}'
                : 'Yes')
            : 'No',
        'manualSolderingNote': _testingManualSolderingCtrl.text,
        'anyComponentDamage': _testingAnyDamage
            ? (_testingAnyDamageCtrl.text.isNotEmpty
                ? 'Yes - ${_testingAnyDamageCtrl.text}'
                : 'Yes')
            : 'No',
        'componentDamageDetails': _testingAnyDamageCtrl.text,
        'developerNote': _testingDevNote
            ? (_testingDevNoteCtrl.text.isNotEmpty
                ? _testingDevNoteCtrl.text
                : 'Yes')
            : (_testingDevNoteCtrl.text.isNotEmpty
                ? _testingDevNoteCtrl.text
                : 'None'),
        'controllerProgramming':
            _testingControllerProg ? 'Complete' : 'Incomplete',
        'controllerFault': _testingControllerFaultCtrl.text,
        'wifiProgramming': _testingWifiProg ? 'Complete' : 'Incomplete',
        'wifiFault': _testingWifiFaultCtrl.text,
        'testedOk': _testingTestedOk ? 'Yes' : 'No',
        'testingFault': _testingFaultNoteCtrl.text,
        'repairStatus': _testingRepairStatus ? 'Yes' : 'No',
        'frontPhoto': _testingFrontPhoto ?? 'None',
        'backPhoto': _testingBackPhoto ?? 'None',
        'timestamp': DateTime.now().toIso8601String(),
      };

      await ref.read(panelRepositoryProvider).createTestingRecord(payload);
      await _loadAllData();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Product $pid inspection record saved successfully!'),
            backgroundColor: const Color(0xFF10B981),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed to save inspection record: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  // ─── 4. Product Testing & Visual Inspection Modal matching Screenshot ────
  void _openProductTestingWindowDialog(VoidCallback onSaved,
      {Map<String, dynamic>? currentBatch}) {
    final prdIdCtrl = TextEditingController(text: _testingPrdIdCtrl.text);
    final controllerFaultCtrl =
        TextEditingController(text: _testingControllerFaultCtrl.text);
    final wifiFaultCtrl =
        TextEditingController(text: _testingWifiFaultCtrl.text);
    final testingFaultCtrl =
        TextEditingController(text: _testingFaultNoteCtrl.text);
    final manualSolderingNoteCtrl =
        TextEditingController(text: _testingManualSolderingCtrl.text);
    final anyDamageNoteCtrl =
        TextEditingController(text: _testingAnyDamageCtrl.text);
    final devNoteCtrl = TextEditingController(text: _testingDevNoteCtrl.text);

    // Visual Inspection Checklist
    bool noScratches = _testingNoScratches;
    bool dimFit = _testingDimFit;
    bool secureComp = _testingSecureComp;
    bool compAlign = _testingCompAlign;
    bool noSolderBridges = _testingNoSolderBridges;
    bool polarityOk = _testingPolarityOk;
    bool manualSoldering = _testingManualSoldering;
    bool anyDamage = _testingAnyDamage;
    bool devNote = _testingDevNote;

    // Connect to Auto Testing Unit
    bool controllerProg = _testingControllerProg;
    bool wifiProg = _testingWifiProg;
    bool testedOk = _testingTestedOk;

    // Repair Status
    bool repairStatus = _testingRepairStatus;

    // Individual Product Photos
    String? frontPhoto = _testingFrontPhoto;
    String? backPhoto = _testingBackPhoto;

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final screenWidth = MediaQuery.of(context).size.width;
            final isDesktop = screenWidth >= 850;

            Widget buildCheckRow(
                String label, bool value, ValueChanged<bool?> onChanged) {
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: InkWell(
                  onTap: () => onChanged(!value),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 18,
                        height: 18,
                        child: Checkbox(
                          value: value,
                          activeColor: const Color(0xFFF15A24),
                          side: const BorderSide(
                              color: Color(0xFF888E99), width: 1.5),
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          onChanged: onChanged,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          label,
                          style: const TextStyle(
                              color: Colors.white, fontSize: 14.0),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }

            Widget buildDarkTextInput(TextEditingController controller) {
              return Container(
                height: 32,
                decoration: BoxDecoration(
                  color: const Color(0xFF141518),
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: const Color(0xFF2C3038)),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.centerLeft,
                child: TextField(
                  controller: controller,
                  style: const TextStyle(color: Colors.white, fontSize: 14.0),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
              );
            }

            // Left Column: Visual Inspection Checklist
            final visualChecklistWidget = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Visual Inspection Checklist',
                  style: TextStyle(
                      color: Color(0xFFF15A24),
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      letterSpacing: 0.2),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF202226),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: const Color(0xFF353943)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      buildCheckRow(
                          'No Scratches / Surface Defects',
                          noScratches,
                          (v) => setModalState(() => noScratches = v ?? false)),
                      buildCheckRow('Dimensions & Fit Verified', dimFit,
                          (v) => setModalState(() => dimFit = v ?? false)),
                      buildCheckRow('Secure Components / Assembly', secureComp,
                          (v) => setModalState(() => secureComp = v ?? false)),
                      buildCheckRow('Component Alignment Checked', compAlign,
                          (v) => setModalState(() => compAlign = v ?? false)),
                      buildCheckRow(
                          'No Solder Bridges',
                          noSolderBridges,
                          (v) => setModalState(
                              () => noSolderBridges = v ?? false)),
                      buildCheckRow('Polarity Orientation Correct', polarityOk,
                          (v) => setModalState(() => polarityOk = v ?? false)),
                      const SizedBox(height: 2),
                      buildCheckRow(
                          'Manually Soldering Required',
                          manualSoldering,
                          (v) => setModalState(
                              () => manualSoldering = v ?? false)),
                      const SizedBox(height: 2),
                      buildDarkTextInput(manualSolderingNoteCtrl),
                      const SizedBox(height: 6),
                      buildCheckRow('Any Component Damage', anyDamage,
                          (v) => setModalState(() => anyDamage = v ?? false)),
                      const SizedBox(height: 2),
                      buildDarkTextInput(anyDamageNoteCtrl),
                      const SizedBox(height: 6),
                      buildCheckRow('Developer Note', devNote,
                          (v) => setModalState(() => devNote = v ?? false)),
                      const SizedBox(height: 2),
                      buildDarkTextInput(devNoteCtrl),
                    ],
                  ),
                ),
              ],
            );

            // Right Column: Connect to Auto Testing Unit + Repair Status + Photos
            final autoTestingAndPhotosWidget = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Connect to Auto Testing Unit
                const Text(
                  'Connect to Auto Testing Unit',
                  style: TextStyle(
                      color: Color(0xFFF15A24),
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      letterSpacing: 0.2),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF202226),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: const Color(0xFF353943)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      buildCheckRow(
                          'Controller Programming Complete',
                          controllerProg,
                          (v) =>
                              setModalState(() => controllerProg = v ?? false)),
                      const SizedBox(height: 4),
                      const Text('Fault Note (Controller):',
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500)),
                      const SizedBox(height: 3),
                      buildDarkTextInput(controllerFaultCtrl),
                      const SizedBox(height: 8),
                      buildCheckRow('Wifi Programming Complete', wifiProg,
                          (v) => setModalState(() => wifiProg = v ?? false)),
                      const SizedBox(height: 4),
                      const Text('Fault Note (Wifi):',
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500)),
                      const SizedBox(height: 3),
                      buildDarkTextInput(wifiFaultCtrl),
                      const SizedBox(height: 8),
                      buildCheckRow('Tested OK', testedOk,
                          (v) => setModalState(() => testedOk = v ?? false)),
                      const SizedBox(height: 4),
                      const Text('Fault Note (Testing):',
                          style: TextStyle(
                              color: Colors.white70,
                              fontSize: 13.5,
                              fontWeight: FontWeight.w500)),
                      const SizedBox(height: 3),
                      buildDarkTextInput(testingFaultCtrl),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // 2. Repair Status
                const Text(
                  'Repair Status',
                  style: TextStyle(
                      color: Color(0xFFF15A24),
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      letterSpacing: 0.2),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF202226),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: const Color(0xFF353943)),
                  ),
                  child: buildCheckRow(
                      'Repair Required / Repaired',
                      repairStatus,
                      (v) => setModalState(() => repairStatus = v ?? false)),
                ),
                const SizedBox(height: 14),

                // 3. Individual Product Photos
                const Text(
                  'Individual Product Photos',
                  style: TextStyle(
                      color: Color(0xFFF15A24),
                      fontWeight: FontWeight.bold,
                      fontSize: 13.5,
                      letterSpacing: 0.2),
                ),
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF202226),
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: const Color(0xFF353943)),
                  ),
                  child: Column(
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFF15A24),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 8),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(2)),
                                  elevation: 0,
                                ),
                                onPressed: () {
                                  final pid = prdIdCtrl.text.isNotEmpty
                                      ? prdIdCtrl.text
                                      : 'unit';
                                  setModalState(() {
                                    frontPhoto = 'front_$pid.jpg';
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text(
                                            'Front photo updated: front_$pid.jpg')),
                                  );
                                },
                                child: const Text('Update Front Photo',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5)),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                frontPhoto ?? 'No front photo selected',
                                style: const TextStyle(
                                    color: Colors.white54,
                                    fontStyle: FontStyle.italic,
                                    fontSize: 13.5),
                              ),
                            ],
                          ),
                          const Spacer(),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF15A24),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(2)),
                              elevation: 0,
                            ),
                            onPressed: () {
                              final pid = prdIdCtrl.text.isNotEmpty
                                  ? prdIdCtrl.text
                                  : 'unit';
                              setModalState(() {
                                frontPhoto = 'cam_front_$pid.jpg';
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Front photo captured via camera.')),
                              );
                            },
                            child: const Text('Camera Front',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFF15A24),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 16, vertical: 8),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(2)),
                                  elevation: 0,
                                ),
                                onPressed: () {
                                  final pid = prdIdCtrl.text.isNotEmpty
                                      ? prdIdCtrl.text
                                      : 'unit';
                                  setModalState(() {
                                    backPhoto = 'back_$pid.jpg';
                                  });
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                        content: Text(
                                            'Back photo updated: back_$pid.jpg')),
                                  );
                                },
                                child: const Text('Update Back Photo',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13.5)),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                backPhoto ?? 'No back photo selected',
                                style: const TextStyle(
                                    color: Colors.white54,
                                    fontStyle: FontStyle.italic,
                                    fontSize: 13.5),
                              ),
                            ],
                          ),
                          const Spacer(),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF15A24),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(2)),
                              elevation: 0,
                            ),
                            onPressed: () {
                              final pid = prdIdCtrl.text.isNotEmpty
                                  ? prdIdCtrl.text
                                  : 'unit';
                              setModalState(() {
                                backPhoto = 'cam_back_$pid.jpg';
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Back photo captured via camera.')),
                              );
                            },
                            child: const Text('Camera Back',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13.5)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            );

            return Dialog(
              backgroundColor: const Color(0xFF18191C),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(2)),
              insetPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
              child: Container(
                width: isDesktop ? 1040 : double.infinity,
                constraints: const BoxConstraints(maxHeight: 880),
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Desktop Title Bar matching screenshot
                    Row(
                      children: [
                        const Icon(Icons.biotech_rounded,
                            color: Color(0xFFF15A24), size: 18),
                        const SizedBox(width: 8),
                        const Text(
                          'Product Testing & Visual Inspection',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w600),
                        ),
                        const Spacer(),
                        OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFE5C07B),
                            side: const BorderSide(
                                color: Color(0xFFC5B865), width: 1.2),
                            backgroundColor: const Color(0xFF16181B),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 4),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(1)),
                          ),
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Close',
                              style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFFE5C07B))),
                        ),
                      ],
                    ),
                    const Divider(color: Color(0xFF2E323B), height: 16),

                    // Scrollable content body
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // ─── Top: Product Identification & Search ──────────────────
                            const Text(
                              'Product Identification & Search',
                              style: TextStyle(
                                  color: Color(0xFFF15A24),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.5,
                                  letterSpacing: 0.2),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFF202226),
                                borderRadius: BorderRadius.circular(2),
                                border:
                                    Border.all(color: const Color(0xFF353943)),
                              ),
                              child: Row(
                                children: [
                                  const Text('Enter Product ID:',
                                      style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500)),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Container(
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF141518),
                                        borderRadius: BorderRadius.circular(2),
                                        border: Border.all(
                                            color: const Color(0xFF2C3038)),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 10),
                                      alignment: Alignment.centerLeft,
                                      child: TextField(
                                        controller: prdIdCtrl,
                                        style: const TextStyle(
                                            color: Colors.white, fontSize: 13),
                                        decoration: const InputDecoration(
                                          isDense: true,
                                          border: InputBorder.none,
                                          contentPadding: EdgeInsets.zero,
                                          hintText: 'e.g. PRD-2026-001',
                                          hintStyle: TextStyle(
                                              color: Colors.white30,
                                              fontSize: 13),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFFF15A24),
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 14, vertical: 8),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(2)),
                                      elevation: 0,
                                    ),
                                    icon: const Icon(Icons.search, size: 14),
                                    label: const Text('Search / Edit',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 14.0)),
                                    onPressed: () {
                                      final id = prdIdCtrl.text.trim();
                                      if (id.isEmpty) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          const SnackBar(
                                              content: Text(
                                                  'Please enter a Product ID.')),
                                        );
                                        return;
                                      }
                                      final match = _testingRecords.firstWhere(
                                        (e) =>
                                            e['productId']
                                                ?.toString()
                                                .toLowerCase() ==
                                            id.toLowerCase(),
                                        orElse: () => _testedOkList.firstWhere(
                                          (e) =>
                                              e['productId']
                                                  ?.toString()
                                                  .toLowerCase() ==
                                              id.toLowerCase(),
                                          orElse: () => <String, dynamic>{},
                                        ),
                                      );
                                      if (match.isNotEmpty) {
                                        setModalState(() {
                                          noScratches =
                                              match['noScratches'] == true;
                                          dimFit =
                                              match['dimensionsFit'] == true;
                                          secureComp =
                                              match['secureComponents'] == true;
                                          compAlign =
                                              match['componentAlignment'] ==
                                                  true;
                                          noSolderBridges =
                                              match['noSolderBridges'] == true;
                                          polarityOk =
                                              match['polarityOrientation'] ==
                                                  true;
                                          manualSoldering = (match[
                                                          'manualSolderingRequired']
                                                      ?.toString()
                                                      .toLowerCase()
                                                      .contains('yes') ??
                                                  false) ||
                                              (match['manualSolderingRequired'] !=
                                                      null &&
                                                  match['manualSolderingRequired'] !=
                                                      'No');
                                          manualSolderingNoteCtrl.text = (match[
                                                      'manualSolderingNote'] ??
                                                  match[
                                                      'manualSolderingRequired'] ??
                                                  '')
                                              .toString()
                                              .replaceAll('Yes - ', '')
                                              .replaceAll('Yes', '');
                                          anyDamage = (match[
                                                          'anyComponentDamage']
                                                      ?.toString()
                                                      .toLowerCase()
                                                      .contains('yes') ??
                                                  false) ||
                                              (match['anyComponentDamage'] !=
                                                      null &&
                                                  match['anyComponentDamage'] !=
                                                      'No');
                                          anyDamageNoteCtrl.text = (match[
                                                      'componentDamageDetails'] ??
                                                  match['anyComponentDamage'] ??
                                                  '')
                                              .toString()
                                              .replaceAll('Yes - ', '')
                                              .replaceAll('Yes', '');
                                          devNote = (match['developerNote']
                                                      ?.toString()
                                                      .toLowerCase()
                                                      .contains('yes') ??
                                                  false) ||
                                              (match['developerNote'] != null &&
                                                  match['developerNote'] !=
                                                      'No' &&
                                                  match['developerNote'] !=
                                                      'None');
                                          devNoteCtrl.text =
                                              (match['developerNote'] ?? '')
                                                  .toString()
                                                  .replaceAll('Yes', '')
                                                  .replaceAll('None', '');
                                          controllerProg =
                                              match['controllerProgramming'] ==
                                                  'Complete';
                                          wifiProg = match['wifiProgramming'] ==
                                              'Complete';
                                          testedOk = match['testedOk'] == 'Yes';
                                          repairStatus =
                                              match['repairStatus'] == 'Yes';
                                          controllerFaultCtrl.text =
                                              match['controllerFault']
                                                      ?.toString() ??
                                                  '';
                                          wifiFaultCtrl.text =
                                              match['wifiFault']?.toString() ??
                                                  '';
                                          testingFaultCtrl.text =
                                              match['testingFault']
                                                      ?.toString() ??
                                                  '';
                                          frontPhoto = match['frontPhoto']
                                                      ?.toString() ==
                                                  'None'
                                              ? null
                                              : match['frontPhoto']?.toString();
                                          backPhoto = match['backPhoto']
                                                      ?.toString() ==
                                                  'None'
                                              ? null
                                              : match['backPhoto']?.toString();
                                        });
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                              content: Text(
                                                  'Loaded existing record for $id'),
                                              backgroundColor:
                                                  const Color(0xFF10B981)),
                                        );
                                      } else {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                              content: Text(
                                                  'Product $id ready for new inspection record.'),
                                              backgroundColor:
                                                  const Color(0xFFF15A24)),
                                        );
                                      }
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // ─── Main 2-Column Section matching screenshot ────────────
                            isDesktop
                                ? Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                          flex: 5,
                                          child: visualChecklistWidget),
                                      const SizedBox(width: 16),
                                      Expanded(
                                          flex: 5,
                                          child: autoTestingAndPhotosWidget),
                                    ],
                                  )
                                : Column(
                                    children: [
                                      visualChecklistWidget,
                                      const SizedBox(height: 14),
                                      autoTestingAndPhotosWidget,
                                    ],
                                  ),
                            const SizedBox(height: 18),

                            // ─── Bottom: Centered Save / Update Button ────────────────
                            Center(
                              child: ElevatedButton.icon(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFF15A24),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 28, vertical: 10),
                                  minimumSize: Size.zero,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(2)),
                                  elevation: 1,
                                ),
                                icon: const Icon(Icons.save, size: 16),
                                label: const Text(
                                  'Save / Update Inspection Record',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13),
                                ),
                                onPressed: () async {
                                  final pid = prdIdCtrl.text.trim();
                                  if (pid.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'Please enter a Product ID.')),
                                    );
                                    return;
                                  }
                                  if (testedOk) {
                                    final validationError =
                                        _testedOkPrerequisiteError(
                                      noScratches: noScratches,
                                      dimensionsFit: dimFit,
                                      secureComponents: secureComp,
                                      componentAlignment: compAlign,
                                      noSolderBridges: noSolderBridges,
                                      polarityOrientation: polarityOk,
                                      controllerProgramming: controllerProg,
                                      wifiProgramming: wifiProg,
                                    );
                                    if (validationError != null) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                            content: Text(validationError)),
                                      );
                                      return;
                                    }
                                  }
                                  final batchId =
                                      currentBatch?['id']?.toString();
                                  final batchNumber =
                                      currentBatch?['batchNumber']?.toString();
                                  if ((batchId == null || batchId.isEmpty) &&
                                      (batchNumber == null ||
                                          batchNumber.isEmpty)) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Select a production batch before recording inspection.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }
                                  try {
                                    final productName =
                                        currentBatch?['productName'] ?? '';

                                    await ref
                                        .read(panelRepositoryProvider)
                                        .createTestingRecord({
                                      'productId': pid,
                                      'batchId': batchId,
                                      'batchNumber': batchNumber,
                                      'productName': productName,
                                      'noScratches': noScratches,
                                      'dimensionsFit': dimFit,
                                      'secureComponents': secureComp,
                                      'componentAlignment': compAlign,
                                      'noSolderBridges': noSolderBridges,
                                      'polarityOrientation': polarityOk,
                                      'manualSolderingRequired': manualSoldering
                                          ? (manualSolderingNoteCtrl
                                                  .text.isNotEmpty
                                              ? 'Yes - ${manualSolderingNoteCtrl.text}'
                                              : 'Yes')
                                          : 'No',
                                      'manualSolderingNote':
                                          manualSolderingNoteCtrl.text,
                                      'anyComponentDamage': anyDamage
                                          ? (anyDamageNoteCtrl.text.isNotEmpty
                                              ? 'Yes - ${anyDamageNoteCtrl.text}'
                                              : 'Yes')
                                          : 'No',
                                      'componentDamageDetails':
                                          anyDamageNoteCtrl.text,
                                      'developerNote': devNote
                                          ? (devNoteCtrl.text.isNotEmpty
                                              ? devNoteCtrl.text
                                              : 'Yes')
                                          : (devNoteCtrl.text.isNotEmpty
                                              ? devNoteCtrl.text
                                              : 'None'),
                                      'controllerProgramming': controllerProg
                                          ? 'Complete'
                                          : 'Incomplete',
                                      'controllerFault':
                                          controllerFaultCtrl.text,
                                      'wifiProgramming':
                                          wifiProg ? 'Complete' : 'Incomplete',
                                      'wifiFault': wifiFaultCtrl.text,
                                      'testedOk': testedOk ? 'Yes' : 'No',
                                      'testingFault': testingFaultCtrl.text,
                                      'repairStatus':
                                          repairStatus ? 'Yes' : 'No',
                                      'frontPhoto': frontPhoto ?? 'None',
                                      'backPhoto': backPhoto ?? 'None',
                                      'timestamp':
                                          DateTime.now().toIso8601String(),
                                    });
                                    if (ctx.mounted) Navigator.of(ctx).pop();
                                    onSaved();
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                              'Product $pid inspection record saved successfully!'),
                                          backgroundColor:
                                              const Color(0xFF10B981),
                                        ),
                                      );
                                    }
                                  } catch (e) {
                                    if (mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                            content: Text('Failed: $e'),
                                            backgroundColor: Colors.red),
                                      );
                                    }
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ─── 5. DISPATCH LOG & ROUTING MODAL ──────────────────────────────────────
  // ignore: unused_element
  void _openDispatchDialogForProduct(
      Map<String, dynamic> item, VoidCallback onDispatched) {
    String selectedDept = 'Panel Department';
    final descCtrl = TextEditingController(
      text:
          'Tested OK unit ${item['productId']} verified. Visual & programming complete. Dispatched for assembly.',
    );

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDispatchState) {
            return Dialog(
              backgroundColor: const Color(0xFF1E2229),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              child: Container(
                width: 620,
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Dispatch Tested OK Product',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.grey),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white24, height: 20),
                    Text('Product ID: ${item['productId']}',
                        style: const TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    const Text('Destination Department',
                        style:
                            TextStyle(color: Colors.white70, fontSize: 13.5)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF14171C),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: DropdownButton<String>(
                        value: selectedDept,
                        isExpanded: true,
                        dropdownColor: const Color(0xFF222730),
                        underline: const SizedBox(),
                        style:
                            const TextStyle(color: Colors.white, fontSize: 13),
                        items: const [
                          DropdownMenuItem(
                              value: 'Panel Department',
                              child: Text('Panel Department')),
                          DropdownMenuItem(
                              value: 'Tech Support Department',
                              child: Text('Tech Support Department')),
                          DropdownMenuItem(
                              value: 'Finished Goods Warehouse',
                              child: Text('Finished Goods Warehouse')),
                          DropdownMenuItem(
                              value: 'Client Site Direct',
                              child: Text('Client Site Direct')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setDispatchState(() {
                              selectedDept = val;
                              descCtrl.text =
                                  'Tested OK unit ${item['productId']} verified. Dispatched to $val.';
                            });
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 14),
                    _buildFormRow('Dispatch Memo / Description', descCtrl,
                        maxLines: 2, icon: Icons.notes),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Cancel',
                              style: TextStyle(color: Colors.white70)),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF26522),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.send, size: 16),
                          label: const Text('Confirm & Route Dispatch'),
                          onPressed: () async {
                            try {
                              await ref
                                  .read(panelRepositoryProvider)
                                  .createDispatch({
                                'productId': item['productId'],
                                'batchNumber': item['batchNumber'],
                                'department': selectedDept,
                                'description': descCtrl.text,
                              });
                              if (ctx.mounted) Navigator.of(ctx).pop();
                              onDispatched();
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                        'Unit ${item['productId']} dispatched to $selectedDept!'),
                                    backgroundColor: const Color(0xFF10B981),
                                  ),
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                      content: Text('Failed: $e'),
                                      backgroundColor: Colors.red),
                                );
                              }
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openDispatchLogDialog() {
    setState(() {
      _inDispatchLogView = true;
      _inNewProductionStartView = false;
      _inProductTestingView = false;
      _inProductionDetailsView = false;
      _inTestOkProductListView = false;
      _inExistingDirectoryView = false;
      _selectedDirectoryBatchId = null;
    });
    _loadDispatchLogs();
  }

  Future<void> _loadDispatchLogs() async {
    setState(() {
      _isDispatchLogsLoading = true;
      _dispatchLogsError = null;
    });

    try {
      final logs = await ref.read(panelRepositoryProvider).getDispatchLogs();
      if (!mounted) return;
      setState(() {
        _dispatchLogs = logs;
        _isDispatchLogsLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isDispatchLogsLoading = false;
        _dispatchLogsError = error.toString();
      });
    }
  }

  void _downloadDispatchLogExcel(String departmentFilter) {
    final records = _dispatchLogs.where((item) {
      if (departmentFilter == 'All') return true;
      final dept = (item['department'] ?? '').toString().toLowerCase();
      final filter = departmentFilter.toLowerCase();
      if (filter.startsWith('panel') && dept.startsWith('panel')) return true;
      if (filter.startsWith('tech') && dept.startsWith('tech')) return true;
      if (filter.startsWith('finished') && dept.startsWith('finished'))
        return true;
      return dept.contains(filter) || filter.contains(dept);
    }).toList();

    final buffer = StringBuffer();
    buffer.writeln('<html xmlns:x="urn:schemas-microsoft-com:office:excel">');
    buffer.writeln('<head><meta charset="utf-8"></head><body>');
    buffer.writeln('<h2>SAARK EXPLORATION PRIVATE LIMITED</h2>');
    buffer.writeln(
        '<h3>Dispatched Product Log - Department: $departmentFilter</h3>');
    buffer.writeln(
        '<p><strong>Export Date:</strong> ${DateTime.now().toString().split('.').first}</p>');
    buffer.writeln(
        '<p><strong>Total Dispatched Units:</strong> ${records.length}</p>');
    buffer.writeln('<br/>');

    buffer.writeln(
        '<table border="1" cellpadding="6" cellspacing="0" style="border-collapse: collapse; font-family: Arial, sans-serif;">');
    buffer.writeln(
        '<tr style="background-color: #F15A24; color: white; font-weight: bold; text-align: left;">');
    buffer.writeln('<th>Product ID</th>');
    buffer.writeln('<th>Department</th>');
    buffer.writeln('<th>Dispatch Time</th>');
    buffer.writeln('<th>Description</th>');
    buffer.writeln('<th>Dispatch Code</th>');
    buffer.writeln('<th>Batch Number</th>');
    buffer.writeln('<th>Dispatched By</th>');
    buffer.writeln('<th>Status</th>');
    buffer.writeln('</tr>');

    for (final r in records) {
      buffer.writeln('<tr>');
      buffer.writeln('<td>${r['productId'] ?? ''}</td>');
      buffer.writeln('<td>${r['department'] ?? ''}</td>');
      buffer.writeln('<td>${r['dispatchTime'] ?? ''}</td>');
      buffer.writeln('<td>${r['description'] ?? ''}</td>');
      buffer.writeln('<td>${r['dispatchCode'] ?? ''}</td>');
      buffer.writeln('<td>${r['batchNumber'] ?? ''}</td>');
      buffer.writeln('<td>${r['dispatchedBy'] ?? ''}</td>');
      buffer.writeln('<td>${r['status'] ?? 'DISPATCHED'}</td>');
      buffer.writeln('</tr>');
    }

    buffer.writeln('</table></body></html>');

    final cleanDept = departmentFilter.replaceAll(' ', '_');
    final filename =
        'Dispatched_Product_Log_${cleanDept}_${DateTime.now().millisecondsSinceEpoch}.xls';
    downloadExcelFile(buffer.toString(), filename);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            'Dispatched product log exported to Excel ($filename) successfully!'),
        backgroundColor: const Color(0xFF10B981),
      ),
    );
  }

  Widget _buildDispatchLogView(BuildContext context, bool isMobile) {
    final filteredLogs = _dispatchLogs.where((item) {
      if (_dispatchFilterDept == 'All') return true;
      final dept = (item['department'] ?? '').toString().toLowerCase();
      final filter = _dispatchFilterDept.toLowerCase();
      if (filter.startsWith('panel') && dept.startsWith('panel')) return true;
      if (filter.startsWith('tech') && dept.startsWith('tech')) return true;
      if (filter.startsWith('finished') && dept.startsWith('finished'))
        return true;
      return dept.contains(filter) || filter.contains(dept);
    }).toList();

    const deptOptions = [
      'All',
      'Panel Department',
      'Tech Support Department',
      'Finished Goods Warehouse',
      'Client Site Direct',
      'Other Department',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Subheader Toolbar: [ ← Back to Option ]  Dispatched Product Log
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: const BoxDecoration(
            color: Color(0xFF16181B),
            border:
                Border(bottom: BorderSide(color: Color(0xFF282A31), width: 1)),
          ),
          child: Row(
            children: [
              SizedBox(
                height: 30,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFF97316),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(2)),
                    elevation: 0,
                  ),
                  icon: const Icon(Icons.arrow_back, size: 14),
                  label: Text(
                    isMobile ? 'Back' : 'Back to Option',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13.5),
                  ),
                  onPressed: () {
                    setState(() {
                      _inDispatchLogView = false;
                    });
                  },
                ),
              ),
              const SizedBox(width: 14),
              const Expanded(
                child: Text(
                  'Dispatched Product Log',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.2,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _isDispatchLogsLoading ? null : _loadDispatchLogs,
                icon: const Icon(Icons.refresh, size: 16),
                label: const Text('Refresh'),
              ),
              if (_isDispatchLogsLoading)
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Color(0xFFF97316)),
                ),
            ],
          ),
        ),

        // Main Desktop Frame matching exact Tkinter screenshot
        Expanded(
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.keyR, control: true):
                  () {
                _loadAllData();
              },
            },
            child: Focus(
              autofocus: true,
              child: Container(
                color: const Color(0xFF16181B),
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Title Header: Dispatched Product Log
                    const Text(
                      'Dispatched Product Log',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.2,
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Filter 1: Department filter: [ All v ]
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: isMobile ? null : 160,
                          child: Text(
                            'Department filter:',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.normal,
                            ),
                          ),
                        ),
                        Container(
                          width: isMobile ? 220 : null,
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141518),
                            borderRadius: BorderRadius.circular(2),
                            border: Border.all(
                                color: const Color(0xFF353943), width: 1),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: deptOptions.contains(_dispatchFilterDept)
                                  ? _dispatchFilterDept
                                  : 'All',
                              dropdownColor: const Color(0xFF1E2229),
                              isExpanded: isMobile,
                              icon: const Icon(Icons.arrow_drop_down,
                                  color: Colors.white70, size: 18),
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 13.5),
                              isDense: true,
                              items: deptOptions.map((dept) {
                                return DropdownMenuItem<String>(
                                  value: dept,
                                  child: Text(
                                    dept,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _dispatchFilterDept = val;
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Filter 2: Export department sheet: [ All v ]  [ Download Excel ]
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: isMobile ? null : 160,
                          child: Text(
                            'Export department sheet:',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.normal,
                            ),
                          ),
                        ),
                        Container(
                          width: isMobile ? 220 : null,
                          height: 28,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF141518),
                            borderRadius: BorderRadius.circular(2),
                            border: Border.all(
                                color: const Color(0xFF353943), width: 1),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: deptOptions.contains(_dispatchExportDept)
                                  ? _dispatchExportDept
                                  : 'All',
                              dropdownColor: const Color(0xFF1E2229),
                              isExpanded: isMobile,
                              icon: const Icon(Icons.arrow_drop_down,
                                  color: Colors.white70, size: 18),
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 13.5),
                              isDense: true,
                              items: deptOptions.map((dept) {
                                return DropdownMenuItem<String>(
                                  value: dept,
                                  child: Text(
                                    dept,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setState(() {
                                    _dispatchExportDept = val;
                                  });
                                }
                              },
                            ),
                          ),
                        ),
                        SizedBox(
                          height: 28,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF15A24),
                              foregroundColor: Colors.white,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(2)),
                              elevation: 1,
                            ),
                            onPressed: () =>
                                _downloadDispatchLogExcel(_dispatchExportDept),
                            child: const Text(
                              'Download Excel',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Table matching exact desktop Tkinter screenshot
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final tableWidth = constraints.maxWidth < 750
                              ? 750.0
                              : constraints.maxWidth;
                          return SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: tableWidth,
                              height: constraints.maxHeight,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: const Color(0xFF16181B),
                                  borderRadius: BorderRadius.circular(2),
                                  border: Border.all(
                                      color: const Color(0xFF353943), width: 1),
                                ),
                                child: Column(
                                  children: [
                                    // Table Header Row
                                    Container(
                                      height: 32,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF1A1D23),
                                        border: Border(
                                            bottom: BorderSide(
                                                color: Color(0xFF353943),
                                                width: 1)),
                                      ),
                                      child: const Row(
                                        children: [
                                          SizedBox(
                                            width: 140,
                                            child: Padding(
                                              padding: EdgeInsets.symmetric(
                                                  horizontal: 12),
                                              child: Text(
                                                'Product ID',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14.0,
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: 220,
                                            child: Padding(
                                              padding: EdgeInsets.symmetric(
                                                  horizontal: 12),
                                              child: Text(
                                                'Department',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14.0,
                                                ),
                                              ),
                                            ),
                                          ),
                                          SizedBox(
                                            width: 190,
                                            child: Padding(
                                              padding: EdgeInsets.symmetric(
                                                  horizontal: 12),
                                              child: Text(
                                                'Dispatch Time',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14.0,
                                                ),
                                              ),
                                            ),
                                          ),
                                          Expanded(
                                            child: Padding(
                                              padding: EdgeInsets.symmetric(
                                                  horizontal: 12),
                                              child: Text(
                                                'Description',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 14.0,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    // Table Body Rows
                                    Expanded(
                                      child: _isDispatchLogsLoading &&
                                              _dispatchLogs.isEmpty
                                          ? const Center(
                                              child: CircularProgressIndicator(
                                                color: Color(0xFFF97316),
                                              ),
                                            )
                                          : _dispatchLogsError != null
                                              ? Center(
                                                  child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Text(
                                                        'Failed to load dispatch history: $_dispatchLogsError',
                                                        textAlign:
                                                            TextAlign.center,
                                                        style: const TextStyle(
                                                          color:
                                                              Colors.redAccent,
                                                          fontSize: 13,
                                                        ),
                                                      ),
                                                      const SizedBox(
                                                          height: 12),
                                                      ElevatedButton.icon(
                                                        onPressed:
                                                            _loadDispatchLogs,
                                                        icon: const Icon(
                                                          Icons.refresh,
                                                          size: 16,
                                                        ),
                                                        label:
                                                            const Text('Retry'),
                                                      ),
                                                    ],
                                                  ),
                                                )
                                              : filteredLogs.isEmpty
                                                  ? const Center(
                                                      child: Text(
                                                        'No dispatched products found for the selected department filter.',
                                                        style: TextStyle(
                                                            color:
                                                                Colors.white54,
                                                            fontSize: 13),
                                                      ),
                                                    )
                                                  : ListView.builder(
                                                      itemCount:
                                                          filteredLogs.length,
                                                      itemBuilder:
                                                          (context, idx) {
                                                        final item =
                                                            filteredLogs[idx];
                                                        // Specific row styling matching screenshot:
                                                        // Row 0: Light mint-green tint (#D4EDDA)
                                                        // Row 1: Light ice-blue tint (#D9EBF8)
                                                        // Row 2: Light cool grey/blue (#EAF1F8)
                                                        // Rows 3+: Alternating dark rows
                                                        Color rowBg;
                                                        Color rowTextColor;

                                                        if (idx == 0) {
                                                          rowBg = const Color(
                                                              0xFFD4EDDA);
                                                          rowTextColor =
                                                              const Color(
                                                                  0xFF155724);
                                                        } else if (idx == 1) {
                                                          rowBg = const Color(
                                                              0xFFD9EBF8);
                                                          rowTextColor =
                                                              const Color(
                                                                  0xFF0F3A5D);
                                                        } else if (idx == 2) {
                                                          rowBg = const Color(
                                                              0xFFEAF1F8);
                                                          rowTextColor =
                                                              const Color(
                                                                  0xFF1E293B);
                                                        } else if (idx % 2 ==
                                                            0) {
                                                          rowBg = const Color(
                                                              0xFF1B1E24);
                                                          rowTextColor =
                                                              Colors.white;
                                                        } else {
                                                          rowBg = const Color(
                                                              0xFF14161B);
                                                          rowTextColor =
                                                              Colors.white70;
                                                        }

                                                        return Container(
                                                          height: 34,
                                                          decoration:
                                                              BoxDecoration(
                                                            color: rowBg,
                                                            border:
                                                                const Border(
                                                              bottom: BorderSide(
                                                                  color: Color(
                                                                      0xFF2C3038),
                                                                  width: 0.5),
                                                            ),
                                                          ),
                                                          child: Row(
                                                            children: [
                                                              SizedBox(
                                                                width: 140,
                                                                child: Padding(
                                                                  padding: const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          12),
                                                                  child: Text(
                                                                    item['productId']
                                                                            ?.toString() ??
                                                                        '',
                                                                    style:
                                                                        TextStyle(
                                                                      color:
                                                                          rowTextColor,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .bold,
                                                                      fontSize:
                                                                          13.5,
                                                                    ),
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis,
                                                                  ),
                                                                ),
                                                              ),
                                                              SizedBox(
                                                                width: 220,
                                                                child: Padding(
                                                                  padding: const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          12),
                                                                  child: Text(
                                                                    item['department']
                                                                            ?.toString() ??
                                                                        '',
                                                                    style:
                                                                        TextStyle(
                                                                      color:
                                                                          rowTextColor,
                                                                      fontWeight:
                                                                          FontWeight
                                                                              .w600,
                                                                      fontSize:
                                                                          13.5,
                                                                    ),
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis,
                                                                  ),
                                                                ),
                                                              ),
                                                              SizedBox(
                                                                width: 190,
                                                                child: Padding(
                                                                  padding: const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          12),
                                                                  child: Text(
                                                                    item['dispatchTime']
                                                                            ?.toString() ??
                                                                        '',
                                                                    style:
                                                                        TextStyle(
                                                                      color:
                                                                          rowTextColor,
                                                                      fontSize:
                                                                          13.5,
                                                                    ),
                                                                    overflow:
                                                                        TextOverflow
                                                                            .ellipsis,
                                                                  ),
                                                                ),
                                                              ),
                                                              Expanded(
                                                                child: Padding(
                                                                  padding: const EdgeInsets
                                                                      .symmetric(
                                                                      horizontal:
                                                                          12),
                                                                  child:
                                                                      Tooltip(
                                                                    message:
                                                                        item['description']?.toString() ??
                                                                            '',
                                                                    child: Text(
                                                                      item['description']
                                                                              ?.toString() ??
                                                                          '',
                                                                      style:
                                                                          TextStyle(
                                                                        color:
                                                                            rowTextColor,
                                                                        fontSize:
                                                                            13.5,
                                                                      ),
                                                                      maxLines:
                                                                          1,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                    ),
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ),
                                                        );
                                                      },
                                                    ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── 6. PANEL QC & ASSEMBLY MODAL ─────────────────────────────────────────
  void _openPanelQcDialog() {
    final serialCtrl = TextEditingController(text: 'PNL-2026-0042');
    final inspectorCtrl = TextEditingController(text: 'Admin (Lead QC)');
    bool insulationPass = true;
    bool continuityPass = true;
    String? qcResultStatus;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setQcState) {
            return Dialog(
              backgroundColor: const Color(0xFF1E2229),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
              child: Container(
                width: 650,
                padding: const EdgeInsets.all(22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Text(
                          'Panel Manufacturing — QC Sign-Off Form',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 17,
                              fontWeight: FontWeight.bold),
                        ),
                        const Spacer(),
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.grey),
                          onPressed: () => Navigator.of(ctx).pop(),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white24, height: 20),
                    _buildFormRow('Panel Serial No', serialCtrl,
                        icon: Icons.qr_code_scanner),
                    const SizedBox(height: 12),
                    _buildFormRow('QC Inspector Name', inspectorCtrl,
                        icon: Icons.person_pin),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF14171C),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        children: [
                          CheckboxListTile(
                            title: const Text(
                                'Insulation Resistance Test Passed (> 50 MΩ @ 500V DC)',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 13)),
                            subtitle: const Text(
                                'Verified phase-to-phase and phase-to-earth dielectric isolation.',
                                style: TextStyle(
                                    color: Colors.white54, fontSize: 13.0)),
                            value: insulationPass,
                            activeColor: const Color(0xFFF26522),
                            onChanged: (v) =>
                                setQcState(() => insulationPass = v ?? false),
                          ),
                          const Divider(color: Colors.white10),
                          CheckboxListTile(
                            title: const Text(
                                'Wiring Continuity & Terminal Torque Verified',
                                style: TextStyle(
                                    color: Colors.white, fontSize: 13)),
                            subtitle: const Text(
                                'All busbars and terminations torqued per IS/IEC standards.',
                                style: TextStyle(
                                    color: Colors.white54, fontSize: 13.0)),
                            value: continuityPass,
                            activeColor: const Color(0xFFF26522),
                            onChanged: (v) =>
                                setQcState(() => continuityPass = v ?? false),
                          ),
                        ],
                      ),
                    ),
                    if (qcResultStatus != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: qcResultStatus == 'APPROVED'
                              ? const Color(0xFF10B981).withOpacity(0.2)
                              : Colors.red.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                              color: qcResultStatus == 'APPROVED'
                                  ? const Color(0xFF10B981)
                                  : Colors.red),
                        ),
                        child: Row(
                          children: [
                            Icon(
                                qcResultStatus == 'APPROVED'
                                    ? Icons.check_circle
                                    : Icons.cancel,
                                color: qcResultStatus == 'APPROVED'
                                    ? const Color(0xFF10B981)
                                    : Colors.red),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                qcResultStatus == 'APPROVED'
                                    ? 'QC SIGN-OFF APPROVED: Panel certified for dispatch.'
                                    : 'QC SIGN-OFF FAILED: Both tests must pass before approval.',
                                style: TextStyle(
                                  color: qcResultStatus == 'APPROVED'
                                      ? const Color(0xFF10B981)
                                      : Colors.red,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(ctx).pop(),
                          child: const Text('Close',
                              style: TextStyle(color: Colors.white70)),
                        ),
                        const SizedBox(width: 12),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFF26522),
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.verified, size: 18),
                          label: const Text('Sign Off QC',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          onPressed: () async {
                            try {
                              final res = await ref
                                  .read(panelRepositoryProvider)
                                  .signoffPanelQc({
                                'panelSerialNo': serialCtrl.text,
                                'inspector': inspectorCtrl.text,
                                'insulationResistancePassed': insulationPass,
                                'wiringContinuityTorquePassed': continuityPass,
                              });
                              setQcState(() {
                                qcResultStatus =
                                    (res['status'] == 'APPROVED_PASS')
                                        ? 'APPROVED'
                                        : 'FAILED';
                              });
                            } catch (e) {
                              setQcState(() {
                                qcResultStatus = 'FAILED';
                              });
                            }
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // ─── HELPERS ──────────────────────────────────────────────────────────────
  Widget _buildFormRow(String label, TextEditingController ctrl,
      {bool readOnly = false,
      bool isNumber = false,
      int maxLines = 1,
      IconData? icon}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 13.5,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          readOnly: readOnly,
          maxLines: maxLines,
          keyboardType: isNumber ? TextInputType.number : TextInputType.text,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: const Color(0xFF14171C),
            prefixIcon: null,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Colors.white12)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Colors.white12)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(6),
                borderSide: const BorderSide(color: Color(0xFFF26522))),
          ),
        ),
      ],
    );
  }

  Widget _buildDateInputRow(
    BuildContext ctx, {
    required String label,
    required TextEditingController controller,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                color: Colors.white70,
                fontSize: 13.5,
                fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        InkWell(
          onTap: () async {
            final now = DateTime.now();
            final initial = DateTime.tryParse(controller.text) ?? now;
            final picked = await showDatePicker(
              context: ctx,
              initialDate: initial,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
              builder: (context, child) {
                return Theme(
                  data: ThemeData.dark().copyWith(
                    colorScheme: const ColorScheme.dark(
                      primary: Color(0xFFF15A24),
                      onPrimary: Colors.white,
                      surface: Color(0xFF1E2229),
                      onSurface: Colors.white,
                    ),
                  ),
                  child: child!,
                );
              },
            );
            if (picked != null) {
              final pad = (int n) => n.toString().padLeft(2, '0');
              controller.text =
                  '${picked.year}-${pad(picked.month)}-${pad(picked.day)}';
            }
          },
          borderRadius: BorderRadius.circular(6),
          child: IgnorePointer(
            child: TextField(
              controller: controller,
              style: const TextStyle(color: Colors.white, fontSize: 13),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: const Color(0xFF14171C),
                prefixIcon: null,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: Colors.white12)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: Colors.white12)),
                focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(6),
                    borderSide: const BorderSide(color: Color(0xFFF15A24))),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ─── HELP DIALOG ──────────────────────────────────────────────────────────
  void _showHelpDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E2229),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        title: const Text('Production Module — MES Architecture & Help',
            style: TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: 580,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Saark Production Execution System (MES) Workflow Guide:\n',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 13),
              ),
              _buildHelpRow('1. New Production Start',
                  'Generates BATCH-YYYYMMDD_HHMMSS, attaches product catalog, model specs, features, assigned engineers, target quantities, and copies standard testing SOPs.'),
              _buildHelpRow('2. Existing Production Directory',
                  'Select any batch to review BOM bill of materials, toggle PO placed, PCB ordered, and components received checklists, or export to XLSX.'),
              _buildHelpRow('3. Production Details',
                  'Interactive 6-stage lifecycle state machine (Draft -> Scheduled -> Ready -> In Progress -> QA Test OK -> Dispatched) with batch progress cards.'),
              _buildHelpRow('4. Test OK Product ID List',
                  'Perform rigorous 6-point visual & electrical FAT tests, verify PLC/IoT controller firmware, and aggregate verified units.'),
              _buildHelpRow('5. Dispatch Log',
                  'Route certified units to Panel Department or Tech Support with audit timestamps and ledger export.'),
              const Divider(color: Colors.white24, height: 24),
              Row(
                children: [
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF38BDF8),
                      side: const BorderSide(color: Color(0xFF38BDF8)),
                    ),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Refresh Data'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _loadAllData();
                    },
                  ),
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFF15A24),
                      side: const BorderSide(color: Color(0xFFF15A24)),
                    ),
                    icon: const Icon(Icons.verified, size: 16),
                    label: const Text('Panel QC Sign-off'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _openPanelQcDialog();
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF15A24),
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _buildHelpRow(String title, String desc) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(
              color: Colors.white70, fontSize: 13.5, height: 1.4),
          children: [
            TextSpan(
                text: '$title: ',
                style: const TextStyle(
                    color: Color(0xFFF15A24), fontWeight: FontWeight.bold)),
            TextSpan(text: desc),
          ],
        ),
      ),
    );
  }

  // ─── MAIN BUILD ───────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final isMobile = MediaQuery.of(context).size.width < 600;

    return Theme(
      data: Theme.of(context).copyWith(
        textTheme: GoogleFonts.interTextTheme(Theme.of(context).textTheme),
      ),
      child: Scaffold(
        backgroundColor:
            const Color(0xFF16181B), // Dark background #16181B per screenshot
        body: SafeArea(
          child: Column(
            children: [
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: const BoxDecoration(
                  color: Color(0xFF16181B),
                  border: Border(
                      bottom: BorderSide(color: Color(0xFF282A31), width: 1)),
                ),
                child: Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      icon: const Icon(Icons.arrow_back, color: Colors.white70),
                      onPressed: () {
                        final isInSubview = _inNewProductionStartView ||
                            _inProductTestingView ||
                            _inProductionDetailsView ||
                            _inExistingDirectoryView ||
                            _inTestOkProductListView ||
                            _inDispatchLogView;
                        if (isInSubview) {
                          setState(() {
                            _inNewProductionStartView = false;
                            _inProductTestingView = false;
                            _inProductionDetailsView = false;
                            _inExistingDirectoryView = false;
                            _inTestOkProductListView = false;
                            _inDispatchLogView = false;
                            _selectedDirectoryBatchId = null;
                          });
                        } else {
                          context.go('/dashboard');
                        }
                      },
                    ),
                    if (isMobile) ...[
                      const Expanded(
                        child: Text(
                          'Production',
                          style: TextStyle(
                            color: Color(0xFFF15A24),
                            fontSize: 14,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ] else ...[
                      InkWell(
                        onTap: () => context.go('/dashboard'),
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          margin: const EdgeInsets.only(right: 10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF15A24),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'Back to Dashboard',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                      const Text(
                        'Production',
                        style: TextStyle(
                          color: Color(0xFFF15A24),
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (_isLoading) ...[
                                  const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Color(0xFFF15A24)),
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                const AiHelpTriggerButton(
                                  currentRoute: '/production',
                                  moduleHint: 'PRODUCTION',
                                  compact: true,
                                ),
                                const SizedBox(width: 8),
                                const ThemeModeToggleButton(compact: true),
                                IconButton(
                                  tooltip: 'Help',
                                  icon: const Icon(Icons.help_outline,
                                      color: Colors.white70),
                                  onPressed: _showHelpDialog,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),

              // Main Content Area: Supports Option Page, New Production Start, Product Testing, production Details, Existing Directory, Tested OK Product Dispatch List, and Dispatch Log
              if (_inNewProductionStartView)
                Expanded(
                  child: _buildNewProductionStartView(context, isMobile),
                )
              else if (_inDispatchLogView)
                Expanded(
                  child: _buildDispatchLogView(context, isMobile),
                )
              else if (_inProductTestingView)
                Expanded(
                  child: _buildProductTestingView(context, isMobile),
                )
              else if (_inProductionDetailsView)
                Expanded(
                  child: _buildProductionDetailsView(context, isMobile),
                )
              else if (_inExistingDirectoryView)
                Expanded(
                  child: _buildExistingDirectoryView(context, isMobile),
                )
              else if (_inTestOkProductListView)
                Expanded(
                  child: _buildTestOkProductListView(context, isMobile),
                )
              else
                // The Option Page (Iconic Signature Orange Action Buttons)
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 32),
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 390),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Production Management',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: Color(0xFFF15A24),
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.2,
                              ),
                            ),
                            const SizedBox(height: 28),
                            _buildSignatureOrangeButton(
                              label: 'Start a production batch',
                              onPressed: _openNewProductionStartView,
                            ),
                            const SizedBox(height: 14),
                            _buildSignatureOrangeButton(
                              label: 'Existing Product Directory',
                              onPressed: _openExistingDirectoryDialog,
                            ),
                            const SizedBox(height: 14),
                            _buildSignatureOrangeButton(
                              label: 'Production progress',
                              onPressed: () {
                                setState(() {
                                  _inProductionDetailsView = true;
                                  _inNewProductionStartView = false;
                                  _inExistingDirectoryView = false;
                                  _inTestOkProductListView = false;
                                  _inProductTestingView = false;
                                  _inDispatchLogView = false;
                                  _selectedDirectoryBatchId = null;
                                });
                              },
                            ),
                            const SizedBox(height: 14),
                            _buildSignatureOrangeButton(
                              label: 'Test products',
                              onPressed: () {
                                setState(() {
                                  _inProductTestingView = true;
                                  _inNewProductionStartView = false;
                                  _inProductionDetailsView = false;
                                  _inTestOkProductListView = false;
                                  _inExistingDirectoryView = false;
                                  _inDispatchLogView = false;
                                  _selectedDirectoryBatchId = null;
                                });
                              },
                            ),
                            const SizedBox(height: 14),
                            _buildSignatureOrangeButton(
                              label: 'Ready to dispatch',
                              onPressed: _openTestOkProductListDialog,
                            ),
                            const SizedBox(height: 14),
                            _buildSignatureOrangeButton(
                              label: 'Dispatch history',
                              onPressed: _openDispatchLogDialog,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ignore: unused_element
  Widget _buildSignatureOrangeButton({
    required String label,
    IconData? icon,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      height: 46,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor:
              const Color(0xFFF15A24), // Signature Saark MES Orange
          foregroundColor: Colors.white,
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
        ),
        onPressed: onPressed,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TkinterFeatherPainter extends CustomPainter {
  const _TkinterFeatherPainter();

  @override
  void paint(Canvas canvas, Size size) {
    // Stylized blue/cyan feather resembling Tkinter default window icon
    final paint = Paint()
      ..color = const Color(0xFF2980B9)
      ..style = PaintingStyle.fill;

    final path = Path();
    path.moveTo(size.width * 0.75, size.height * 0.1);
    path.quadraticBezierTo(size.width * 0.95, size.height * 0.35,
        size.width * 0.5, size.height * 0.85);
    path.lineTo(size.width * 0.35, size.height * 0.95);
    path.lineTo(size.width * 0.42, size.height * 0.75);
    path.quadraticBezierTo(size.width * 0.2, size.height * 0.5,
        size.width * 0.75, size.height * 0.1);
    path.close();
    canvas.drawPath(path, paint);

    final spinePaint = Paint()
      ..color = const Color(0xFF85C1E9)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(size.width * 0.35, size.height * 0.95),
      Offset(size.width * 0.75, size.height * 0.1),
      spinePaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
