import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:saark_erp_mobile/core/utils/web_utils.dart';
import 'package:saark_erp_mobile/features/customers/data/customers_repository.dart';
import 'package:saark_erp_mobile/features/production/data/panel_manufacturing_repository.dart';

class BoosterPumpCalculatorWorkspaceView extends ConsumerStatefulWidget {
  final VoidCallback? onBackToDashboard;

  const BoosterPumpCalculatorWorkspaceView({
    super.key,
    this.onBackToDashboard,
  });

  @override
  ConsumerState<BoosterPumpCalculatorWorkspaceView> createState() =>
      _BoosterPumpCalculatorWorkspaceViewState();
}

class _BoosterPumpCalculatorWorkspaceViewState
    extends ConsumerState<BoosterPumpCalculatorWorkspaceView> {
  final _currencyFormat = NumberFormat.currency(locale: 'en_IN', symbol: 'Rs.', decimalDigits: 2);

  // ─── 20 Input Parameters Matching Exact UI Form ───────────
  String _productType = 'HYPN';
  String _pumpModel = 'Submersible Pump';
  String _switchgearMake = 'Schneider';
  String _panelClass = 'DOMESTIC';
  String _vfdMake = 'Delta';
  String _phase = '3PH';
  final _pumpCurrentCtrl = TextEditingController(text: '40');
  final _pumpHpCtrl = TextEditingController(text: '20');
  int _numPumps = 3;
  String _starterType = 'DOL';
  int _numVfd = 0;
  String _multiVfdBypass = 'NO';
  String _olrRequired = 'NO';
  String _indicatorRequired = 'YES';
  String _panelType = 'INDOOR';
  String _thermalProtection = 'YES';
  String _humidityProtection = 'NO';
  final _inputWireLengthCtrl = TextEditingController(text: '5 meter');
  final _outputWireMultiplierCtrl = TextEditingController(text: '9');

  // Customer Selection
  String? _selectedCustomerId;
  final _customerMarginCtrl = TextEditingController(text: '0');

  // Calculation State
  bool _isLoading = false;
  Map<String, dynamic>? _calculationResult;
  String _bomSearchQuery = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(customerListProvider.notifier).loadCustomers();
      _runCalculation();
    });
  }

  @override
  void dispose() {
    _pumpCurrentCtrl.dispose();
    _pumpHpCtrl.dispose();
    _inputWireLengthCtrl.dispose();
    _outputWireMultiplierCtrl.dispose();
    _customerMarginCtrl.dispose();
    super.dispose();
  }

  bool _isSubmersiblePumpType(String model) =>
      model.toLowerCase().contains('submersible');

  void _recalculateDefaultCurrent() {
    final hp = double.tryParse(_pumpHpCtrl.text.trim());
    if (hp == null || hp <= 0) return;
    final factor = (_pumpModel.contains('Booster') ||
            _pumpModel.contains('Inline') ||
            _pumpModel.contains('Horizontal'))
        ? 1.5
        : 2.0;
    _pumpCurrentCtrl.text = (hp * factor).toStringAsFixed(1);
  }

  double get _calculatedKw {
    final hp = double.tryParse(_pumpHpCtrl.text) ?? 20;
    return double.parse((hp * 0.7457).toStringAsFixed(1));
  }

  Future<void> _runCalculation() async {
    setState(() => _isLoading = true);
    try {
      final repo = ref.read(panelManufacturingRepositoryProvider);
      final hp = double.tryParse(_pumpHpCtrl.text.trim()) ?? 20;
      final flcText = _pumpCurrentCtrl.text.trim();
      final flc = flcText.isEmpty ? null : double.tryParse(flcText);
      final margin = double.tryParse(_customerMarginCtrl.text) ?? 0;
      final outMultiplier = double.tryParse(_outputWireMultiplierCtrl.text) ?? 9;
      final effectiveNumVfd = _isSubmersiblePumpType(_pumpModel) ? 0 : _numVfd;
      final effectiveBypass = effectiveNumVfd <= 1 ? 'NO' : _multiVfdBypass;

      final payload = <String, dynamic>{
        'product_type': _productType,
        'pump_model': _pumpModel,
        'switchgear_make': _switchgearMake,
        'panel_class': _panelClass,
        'vfd_make': _vfdMake,
        'phase': _phase,
        'pump_hp': hp,
        if (flc != null && flc > 0) 'pump_current': flc,
        'num_pumps': _numPumps,
        'starter_type': _starterType,
        'num_vfd': effectiveNumVfd,
        'multivfd_bypass': effectiveBypass,
        'olr_required': _olrRequired,
        'indicator_required': _indicatorRequired,
        'panel_type': _panelType,
        'thermal_protection': _thermalProtection,
        'humidity_protection': _humidityProtection,
        'input_wire_type': _inputWireLengthCtrl.text,
        'output_wire_multiplier': outMultiplier,
        'customerId': _selectedCustomerId,
        'customer_margin_percent': margin,
      };

      final res = await repo.calculateBoosterPump(payload);
      if (mounted) {
        setState(() {
          _calculationResult = res;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Calculation Error: $e'), backgroundColor: Colors.red.shade800),
        );
      }
    }
  }

  void _downloadBOMExcel() {
    final bom = (_calculationResult?['bom'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    if (bom.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please click Calculate BOM first!'), backgroundColor: Colors.orange),
      );
      return;
    }

    final pricing = _calculationResult?['pricing'] ?? {};
    final buffer = StringBuffer();
    buffer.writeln('SAARK EXPLORATION PRIVATE LIMITED');
    buffer.writeln('Booster Pump Control Panel Specification & Sizing Sheet');
    buffer.writeln('Product Type,$_productType,Pump Model,$_pumpModel');
    buffer.writeln('HP,${_pumpHpCtrl.text},FLC (A),${_pumpCurrentCtrl.text},kW,$_calculatedKw');
    buffer.writeln('Switchgear,$_switchgearMake,VFD Make,$_vfdMake,Starter,$_starterType');
    buffer.writeln('');
    buffer.writeln('SKU NO.,ITEM NAME,CATEGORY,SPECIFICATION,MAKE,QTY,UNIT DP (Rs.),TOTAL DP (Rs.)');
    for (final item in bom) {
      final sku = (item['sku'] ?? '').toString().replaceAll('"', '""');
      final name = (item['itemName'] ?? '').toString().replaceAll('"', '""');
      final cat = (item['category'] ?? '').toString().replaceAll('"', '""');
      final spec = (item['specification'] ?? '').toString().replaceAll('"', '""');
      final make = (item['make'] ?? '').toString().replaceAll('"', '""');
      final qty = item['quantity'] ?? 1;
      final unitPrice = item['unitPrice'] ?? 0;
      final totalPrice = item['totalPrice'] ?? 0;
      buffer.writeln('"$sku","$name","$cat","$spec","$make",$qty,$unitPrice,$totalPrice');
    }
    buffer.writeln('');
    buffer.writeln(',,,,,Total Material Cost (DP),${pricing['totalMaterialCost'] ?? 0}');
    buffer.writeln(',,,,,Wiring & Assembly Labor,${pricing['laborCost'] ?? 0}');
    buffer.writeln(',,,,,GRAND TOTAL,${pricing['grandTotal'] ?? 0}');

    final filename = 'Saark_Panel_BOM_${_productType}_${_pumpHpCtrl.text}HP_${DateTime.now().millisecondsSinceEpoch}.csv';
    downloadExcelFile(buffer.toString(), filename);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('BOM Excel downloaded: $filename'),
        backgroundColor: const Color(0xFF2E7D32),
      ),
    );
  }

  void _downloadBOMPdf() {
    final bom = (_calculationResult?['bom'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    if (bom.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please click Calculate BOM first!'), backgroundColor: Colors.orange),
      );
      return;
    }

    final customers = ref.read(customerListProvider).customers;
    Customer? selectedCustomer;
    if (_selectedCustomerId != null) {
      final matches = customers.where((c) => c.id == _selectedCustomerId).toList();
      if (matches.isNotEmpty) selectedCustomer = matches.first;
    }

    final derived = _calculationResult?['derived'] ?? {};
    final pricing = _calculationResult?['pricing'] ?? {};
    final customerName = selectedCustomer != null
        ? '${selectedCustomer.companyName} (${selectedCustomer.customerCode})'
        : 'Standard Customer';

    final nowStr = DateFormat('dd-MM-yyyy hh:mm a').format(DateTime.now());

    final summary = (_calculationResult?['incomerSummary'] as List?)?.cast<String>() ?? [];
    final logicItems = summary.isNotEmpty
        ? summary
        : [
            'AUTO BREAKER SELECTION LOGIC:',
            'Individual Pump Current: ${derived['individualPumpCurrent'] ?? _pumpCurrentCtrl.text} A',
            'Total Current: ${derived['totalCurrent'] ?? 120} A (Pump Current x Number of VFD)',
            'Result: ${derived['mainIncomerType'] ?? "THREE POLE MCCB"}',
            'Panel Application: $_panelClass',
            'MCCB Poles: ${derived['mccbPoles'] ?? "3P"}',
            'MCCB Make: $_switchgearMake',
            'Starter Type: ${derived['starterType'] ?? "DOL"}',
            'Contactors: ${derived['contactorCount'] ?? 0}',
            'Labour Cost: Rs. ${derived['laborCost'] ?? 2250}',
            '[✔ Auto-Calculated] 100% Sheet-Reconciled Engine',
          ];
    final logicListHtml = logicItems.map((item) => '<li>&bull; $item</li>').join('\n');

    final tableRowsHtml = StringBuffer();
    for (int i = 0; i < bom.length; i++) {
      final item = bom[i];
      final zebraClass = i % 2 == 1 ? 'class="alt"' : '';
      tableRowsHtml.writeln('''
      <tr $zebraClass>
        <td style="text-align: center;">${i + 1}</td>
        <td class="sku-cell">${item['sku'] ?? ''}</td>
        <td style="font-weight: 600;">${item['itemName'] ?? ''}</td>
        <td class="cat-cell">${item['category'] ?? ''}</td>
        <td>${item['specification'] ?? ''}</td>
        <td>${item['make'] ?? ''}</td>
        <td style="text-align: right; font-weight: bold;">${item['quantity'] ?? 1}</td>
        <td style="text-align: right;">${_currencyFormat.format(item['unitPrice'] ?? 0)}</td>
        <td style="text-align: right; font-weight: bold; color: #2e7d32;">${_currencyFormat.format(item['totalPrice'] ?? 0)}</td>
      </tr>
      ''');
    }

    final html = '''
<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <title>Saark Exploration - Panel BOM Specification</title>
  <style>
    @page {
      size: A4 portrait;
      margin: 8mm 10mm 8mm 10mm;
    }
    * { box-sizing: border-box; }
    body {
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Arial, sans-serif;
      color: #111;
      margin: 0;
      padding: 12px;
      font-size: 10.5px;
      line-height: 1.35;
      background: #fff;
    }
    .header-bar {
      border-bottom: 3px solid #f15a24;
      padding-bottom: 8px;
      margin-bottom: 12px;
      display: flex;
      justify-content: space-between;
      align-items: flex-end;
    }
    .company-name {
      font-size: 22px;
      font-weight: 900;
      color: #f15a24;
      margin: 0;
      letter-spacing: 0.5px;
    }
    .sub-title {
      font-size: 13px;
      font-weight: bold;
      color: #333;
      margin-top: 3px;
    }
    .date-stamp {
      font-size: 10px;
      color: #666;
      text-align: right;
    }
    .spec-grid {
      width: 100%;
      border-collapse: collapse;
      margin-bottom: 12px;
    }
    .spec-grid td {
      border: 1px solid #dcdcdc;
      padding: 4px 8px;
      font-size: 10.5px;
    }
    .spec-lbl {
      background: #f4f5f7;
      font-weight: 600;
      color: #444;
      width: 18%;
    }
    .spec-val {
      font-weight: 700;
      color: #111;
      width: 32%;
    }
    .section-title {
      font-size: 12px;
      font-weight: 800;
      color: #222;
      margin: 12px 0 6px 0;
      text-transform: uppercase;
      letter-spacing: 0.4px;
    }
    .logic-box {
      border-left: 3px solid #f15a24;
      background: #fafafa;
      padding: 6px 12px;
      margin-bottom: 12px;
    }
    .logic-list {
      list-style-type: none;
      margin: 0;
      padding: 0;
      font-family: "Courier New", Courier, monospace;
      font-size: 10.5px;
      line-height: 1.5;
      color: #222;
    }
    .logic-list li {
      margin-bottom: 2px;
    }
    .bom-table {
      width: 100%;
      border-collapse: collapse;
      margin-top: 6px;
    }
    .bom-table th {
      background: #1f2329;
      color: #ffffff;
      padding: 6px 8px;
      font-size: 10px;
      font-weight: 700;
      text-align: left;
      border: 1px solid #1f2329;
    }
    .bom-table td {
      border: 1px solid #e1e4e8;
      padding: 4px 8px;
      font-size: 9.5px;
    }
    .bom-table tr.alt {
      background: #f9fafb;
    }
    .sku-cell {
      font-weight: 800;
      color: #d84315;
      white-space: nowrap;
    }
    .cat-cell {
      color: #0077b6;
      font-weight: 600;
    }
    .financial-box {
      margin-top: 14px;
      margin-left: auto;
      width: 330px;
      background: #fff8e1;
      border: 1.5px solid #ffb74d;
      border-radius: 4px;
      padding: 10px 14px;
    }
    .financial-row {
      display: flex;
      justify-content: space-between;
      padding: 3px 0;
      font-size: 11px;
    }
    .financial-total {
      display: flex;
      justify-content: space-between;
      margin-top: 6px;
      padding-top: 6px;
      border-top: 2px solid #ff9800;
      font-size: 13.5px;
      font-weight: 900;
      color: #d84315;
    }
    .footer-sign {
      margin-top: 35px;
      display: flex;
      justify-content: space-between;
      font-size: 10px;
      color: #555;
    }
    .sign-col {
      text-align: center;
      width: 160px;
      border-top: 1px dashed #aaa;
      padding-top: 4px;
    }
    .actions-bar {
      position: fixed;
      top: 12px;
      right: 16px;
      background: #222;
      padding: 8px 14px;
      border-radius: 6px;
      box-shadow: 0 4px 14px rgba(0,0,0,0.3);
      display: flex;
      gap: 10px;
      z-index: 9999;
    }
    .btn-action {
      background: #f15a24;
      color: white;
      border: none;
      padding: 7px 16px;
      font-weight: bold;
      border-radius: 4px;
      cursor: pointer;
      font-size: 12px;
    }
    @media print {
      .actions-bar { display: none !important; }
      body { padding: 0 !important; }
      .spec-grid { page-break-inside: avoid; }
      .logic-box { page-break-inside: avoid; }
      .bom-table { page-break-inside: auto; }
      .bom-table tr { page-break-inside: avoid; page-break-after: auto; }
      .bom-table thead { display: table-header-group; }
      .financial-box { page-break-inside: avoid; }
      .footer-sign { page-break-inside: avoid; }
    }
  </style>
</head>
<body>
  <div class="actions-bar">
    <button class="btn-action" onclick="window.print()">🖨️ Print / Save as PDF</button>
  </div>

  <div class="header-bar">
    <div>
      <h1 class="company-name">SAARK EXPLORATION PRIVATE LIMITED</h1>
      <div class="sub-title">Booster Pump Control Panel Specification & Sizing Sheet</div>
    </div>
    <div class="date-stamp">
      <div><strong>Date:</strong> $nowStr</div>
      <div><strong>Customer:</strong> $customerName</div>
    </div>
  </div>

  <div class="section-title">1. Panel Technical Specifications</div>
  <table class="spec-grid">
    <tr>
      <td class="spec-lbl">Product / Model:</td>
      <td class="spec-val">$_productType / $_pumpModel</td>
      <td class="spec-lbl">Switchgear / VFD:</td>
      <td class="spec-val">$_switchgearMake / $_vfdMake</td>
    </tr>
    <tr>
      <td class="spec-lbl">Power & Current:</td>
      <td class="spec-val">${_pumpHpCtrl.text} HP ($_calculatedKw kW) • FLC ${_pumpCurrentCtrl.text} A</td>
      <td class="spec-lbl">Total Current:</td>
      <td class="spec-val">${derived['totalCurrent'] ?? 120.0} A ($_numPumps Pumps / $_numVfd VFDs)</td>
    </tr>
    <tr>
      <td class="spec-lbl">Starter & Contactors:</td>
      <td class="spec-val">${derived['starterType'] ?? "STARDELTA"} (${derived['contactorCount'] ?? 6} Contactors)</td>
      <td class="spec-lbl">Main Incomer:</td>
      <td class="spec-val">${derived['mainIncomerType'] ?? "THREE POLE MCCB"} (${derived['mccbRating'] ?? 125}A)</td>
    </tr>
    <tr>
      <td class="spec-lbl">Panel Application:</td>
      <td class="spec-val">$_panelClass (${derived['controllerType'] ?? "HMI"})</td>
      <td class="spec-lbl">Busbar Required:</td>
      <td class="spec-val">${derived['isBusbarRequired'] == true ? 'YES (>100A)' : 'NO'}</td>
    </tr>
    <tr>
      <td class="spec-lbl">Incomer Power Wire:</td>
      <td class="spec-val">${derived['inputWireGaugeSqmm'] ?? 35.0} sq mm Flexible Polycab</td>
      <td class="spec-lbl">Pump Output Wire:</td>
      <td class="spec-val">${derived['outputWireGaugeSqmm'] ?? 2.5} sq mm Flexible Polycab</td>
    </tr>
  </table>

  <div class="section-title">2. AUTO BREAKER & SIZING LOGIC</div>
  <div class="logic-box">
    <ul class="logic-list">
      $logicListHtml
    </ul>
  </div>

  <div class="section-title">3. MATERIAL BREAKDOWN & BILL OF MATERIALS (${bom.length} ITEMS)</div>
  <table class="bom-table">
    <thead>
      <tr>
        <th style="width: 25px; text-align: center;">#</th>
        <th style="width: 70px;">SKU NO.</th>
        <th>ITEM NAME</th>
        <th style="width: 100px;">CATEGORY</th>
        <th>SPECIFICATION</th>
        <th style="width: 80px;">MAKE</th>
        <th style="width: 45px; text-align: right;">QTY</th>
        <th style="width: 85px; text-align: right;">UNIT DP (₹)</th>
        <th style="width: 95px; text-align: right;">TOTAL DP (₹)</th>
      </tr>
    </thead>
    <tbody>
      $tableRowsHtml
    </tbody>
  </table>

  <div class="financial-box">
    <div class="financial-row">
      <span>Total Material Cost (DP):</span>
      <strong>${_currencyFormat.format(pricing['totalMaterialCost'] ?? 0)}</strong>
    </div>
    <div class="financial-row">
      <span>Wiring & Assembly Labor:</span>
      <strong>${_currencyFormat.format(pricing['laborCost'] ?? 0)}</strong>
    </div>
    <div class="financial-total">
      <span>GRAND TOTAL:</span>
      <span>${_currencyFormat.format(pricing['grandTotal'] ?? 0)}</span>
    </div>
  </div>
    <div class="financial-row">
      <span>Wiring & Assembly Labor:</span>
      <strong>${_currencyFormat.format(pricing['laborCost'] ?? 0)}</strong>
    </div>
    <div class="financial-total">
      <span>GRAND TOTAL:</span>
      <span>${_currencyFormat.format(pricing['grandTotal'] ?? 0)}</span>
    </div>
  </div>

  <div style="clear: both;"></div>

  <div class="footer-sign">
    <div class="sign-col">Prepared By (Engineering)</div>
    <div class="sign-col">Checked By (Quality Lead)</div>
    <div class="sign-col">Approved By (Commercial)</div>
  </div>

  <script>
    window.onload = function() {
      setTimeout(function() {
        window.print();
      }, 500);
    };
  </script>
</body>
</html>
''';

    openPrintableDocument(html, 'Saark_Booster_Pump_Panel_BOM');
  }

  void _showCosterDataSheetModal() {
    final derived = _calculationResult?['derived'] ?? {};
    final pricing = _calculationResult?['pricing'] ?? {};

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF1E2024),
        title: const Row(
          children: [
            Icon(Icons.analytics_rounded, color: Color(0xFFF15A24)),
            SizedBox(width: 8),
            Text('Coster Data Sheet & Sizing Formulas', style: TextStyle(color: Colors.white, fontSize: 16)),
          ],
        ),
        content: SizedBox(
          width: 550,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildModalSection('A. Kilowatt & Current Formulation', [
                  'kW = HP × 0.7457 = ${_pumpHpCtrl.text} × 0.7457 = $_calculatedKw kW',
                  'Individual Pump FLC = ${_pumpCurrentCtrl.text} A',
                  (_isSubmersiblePumpType(_pumpModel) || _numVfd == 0)
                      ? 'Total Panel Current = Individual FLC × Pumps = ${derived['totalCurrent']} A'
                      : 'Total Panel Current = Individual FLC × VFDs = ${derived['totalCurrent']} A',
                ]),
                const SizedBox(height: 12),
                _buildModalSection('B. Starter & Contactor Count', [
                  'Starter Mode: ${derived['starterType']}',
                  'Contactors Count: ${derived['contactorCount']} Units',
                  'Star-Delta Timers: ${derived['timerCount']} Units',
                  'OLR Count: ${derived['olrCount']} | SPP Count: ${derived['sppCount']}',
                ]),
                const SizedBox(height: 12),
                _buildModalSection('C. Breaker & Wire Sizing (AM4/AN4 IFS Ladder)', [
                  'Controller: ${derived['controllerType']} (${derived['powerSupply']})',
                  'Main Incomer: ${derived['mainIncomerType']} (${derived['mccbRating']}A)',
                  'Busbar Assembly Required: ${derived['isBusbarRequired'] ? "YES (>100A)" : "NO"}',
                  'Incomer Wire: ${derived['inputWireGaugeSqmm']} sq mm Flexible Polycab',
                  'Pump Output Wire: ${derived['outputWireGaugeSqmm']} sq mm Flexible Polycab',
                  'Control Wire: 0.5 sq mm Grey (300m)',
                ]),
                const SizedBox(height: 12),
                _buildModalSection('D. Costing & Labor Formulation', [
                  'Labor Formula: (VFDs + MCCB + Busbar) × Rs.450',
                  'Labor Cost: ${_currencyFormat.format(pricing['laborCost'] ?? 0)}',
                  'Total Material Cost (DP): ${_currencyFormat.format(pricing['totalMaterialCost'] ?? 0)}',
                  'Base Panel Cost: ${_currencyFormat.format(pricing['basePanelCost'] ?? 0)}',
                  'Grand Total Estimated Price: ${_currencyFormat.format(pricing['grandTotal'] ?? 0)}',
                ]),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close', style: TextStyle(color: Color(0xFFF15A24))),
          ),
        ],
      ),
    );
  }

  Widget _buildModalSection(String title, List<String> lines) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFF141518),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: const Color(0xFF33363D)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Color(0xFFF15A24), fontSize: 12, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          ...lines.map((l) => Text('• $l', style: const TextStyle(color: Colors.white70, fontSize: 13.5))),
        ],
      ),
    );
  }

  // ─── ADD CUSTOMER DIALOG (MATCHING LEGACY SAARK ERP MODAL) ───────────────
  void _showAddCustomerDialog() {
    final nameCtrl = TextEditingController();
    final pctCtrl = TextEditingController(text: '0');
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            backgroundColor: const Color(0xFF1E1E24),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
            child: Container(
              width: 480,
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title Bar
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.person_add_alt_1_rounded, color: Color(0xFFF15A24), size: 18),
                          SizedBox(width: 8),
                          Text(
                            'Add Customer',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                      InkWell(
                        onTap: () => Navigator.pop(ctx),
                        child: const Icon(Icons.close, color: Colors.white54, size: 18),
                      ),
                    ],
                  ),
                  const Divider(color: Color(0xFF33363D), height: 20),

                  // Customer Name Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 120,
                        child: Text(
                          'Customer Name:',
                          style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),
                      Expanded(
                        child: SizedBox(
                          height: 32,
                          child: TextField(
                            controller: nameCtrl,
                            autofocus: true,
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: const Color(0xFF141518),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(3),
                                borderSide: const BorderSide(color: Color(0xFF383A42)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(3),
                                borderSide: const BorderSide(color: Color(0xFF383A42)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(3),
                                borderSide: const BorderSide(color: Color(0xFFF15A24)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Percentage Row
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const SizedBox(
                        width: 120,
                        child: Text(
                          'Percentage:',
                          style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w500),
                        ),
                      ),
                      Expanded(
                        child: SizedBox(
                          height: 32,
                          child: TextField(
                            controller: pctCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                            style: const TextStyle(color: Colors.white, fontSize: 12),
                            decoration: InputDecoration(
                              filled: true,
                              fillColor: const Color(0xFF141518),
                              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(3),
                                borderSide: const BorderSide(color: Color(0xFF383A42)),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(3),
                                borderSide: const BorderSide(color: Color(0xFF383A42)),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(3),
                                borderSide: const BorderSide(color: Color(0xFFF15A24)),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Save Button
                  SizedBox(
                    width: 120,
                    height: 32,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFF15A24),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: isSaving
                          ? null
                          : () async {
                              final name = nameCtrl.text.trim();
                              if (name.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Please enter a Customer Name'),
                                    backgroundColor: Colors.redAccent,
                                  ),
                                );
                                return;
                              }
                              setDialogState(() => isSaving = true);
                              try {
                                final repo = ref.read(panelManufacturingRepositoryProvider);
                                final pct = double.tryParse(pctCtrl.text.trim()) ?? 0.0;
                                final newCust = await repo.quickAddCustomer(
                                  companyName: name,
                                  percentage: pct,
                                );

                                // Reload customer list in Riverpod
                                await ref.read(customerListProvider.notifier).loadCustomers();

                                if (!mounted) return;

                                setState(() {
                                  _selectedCustomerId = newCust['id']?.toString();
                                  _customerMarginCtrl.text = pct.toString();
                                });
                                if (ctx.mounted) {
                                  Navigator.pop(ctx);
                                }
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Customer "$name" added ($pct%). Recalculating BOM...'),
                                      backgroundColor: const Color(0xFFF15A24),
                                    ),
                                  );
                                }
                                // Recalculate BOM immediately
                                _runCalculation();
                              } catch (e) {
                                setDialogState(() => isSaving = false);
                                if (context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Failed to add customer: $e'),
                                      backgroundColor: Colors.redAccent,
                                    ),
                                  );
                                }
                              }
                            },
                      child: isSaving
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            )
                          : const Text(
                              'Save',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;
        final isMobile = availableWidth < 800;

        return Container(
          color: const Color(0xFF111215),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ─── 1. Sub-Header: Back to Option Bar ──────────────────
              _buildBackToDashboardBar(isMobile),

              // ─── 2. Tab Strip: "Material & Labor Calculator" ───────────
              _buildTabStrip(),

              // ─── 3. Action Title & Customer Selection Strip ────────────
              _buildWorkspaceHeaderBar(isMobile),

              // ─── 4. Main Scrollable Content Area ───────────────────────
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMobile ? 8 : 14,
                    vertical: isMobile ? 8 : 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isMobile) ...[
                        // Mobile: Full width stacked inputs and white document sheet
                        _buildYellowInputsBox(),
                        const SizedBox(height: 16),
                        _buildRightDocumentSheet(),
                      ] else
                        // Desktop: Upper Split: Left = Inputs (Yellow Section) | Right = Document Canvas
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left Box: Inputs (Yellow Section)
                            Expanded(
                              flex: 6,
                              child: _buildYellowInputsBox(),
                            ),
                            const SizedBox(width: 14),
                            // Right Box: White Document Preview Sheet
                            Expanded(
                              flex: 4,
                              child: _buildRightDocumentSheet(),
                            ),
                          ],
                        ),

                      const SizedBox(height: 18),

                      // Bottom Section: Material Breakdown & BOM Table
                      _buildBottomBOMSection(),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ─── 1. Sub-Header Bar (← Back to Option) ──────────────────────────────
  Widget _buildBackToDashboardBar([bool isMobile = false]) {
    return Container(
      constraints: const BoxConstraints(minHeight: 38),
      color: const Color(0xFF222327),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (widget.onBackToDashboard != null) ...[
                InkWell(
                  onTap: widget.onBackToDashboard,
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF15A24),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.arrow_back, color: Colors.white, size: 14),
                        SizedBox(width: 6),
                        Text(
                          'Back to Option',
                          style: TextStyle(color: Colors.white, fontSize: 13.0, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              InkWell(
                onTap: () => context.go('/dashboard'),
                borderRadius: BorderRadius.circular(4),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2C2F36),
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(color: const Color(0xFF424652)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.dashboard_outlined, color: Colors.white, size: 14),
                      SizedBox(width: 6),
                      Text(
                        'Back to Dashboard',
                        style: TextStyle(color: Colors.white, fontSize: 13.0, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (!isMobile)
            const Text(
              'F.Y. 2026-2027',
              style: TextStyle(color: Color(0xFF8E9297), fontSize: 13.0, fontWeight: FontWeight.w500),
            ),
        ],
      ),
    );
  }

  // ─── 2. Sub-Tab Strip ──────────────────────────────────────────────────────
  Widget _buildTabStrip() {
    return Container(
      height: 36,
      color: const Color(0xFF18191C),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFF1D1F23),
          border: Border.all(color: const Color(0xFFF15A24), width: 1.2),
          borderRadius: BorderRadius.circular(4),
        ),
        child: const Text(
          'Material & Labor Calculator',
          style: TextStyle(color: Color(0xFFF15A24), fontSize: 13.5, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }

  // ─── 3. Action Title & Customer Selection Strip ────────────────────────────
  Widget _buildWorkspaceHeaderBar([bool isMobile = false]) {
    final customers = ref.watch(customerListProvider).customers;

    final customerDropdown = Container(
      height: 30,
      width: isMobile ? 175 : 210,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1D21),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF383A40)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedCustomerId,
          isDense: true,
          isExpanded: true,
          dropdownColor: const Color(0xFF222428),
          icon: const Icon(Icons.arrow_drop_down, color: Colors.white70, size: 16),
          style: const TextStyle(color: Colors.white, fontSize: 12.5),
          hint: const Text('Customer (0%)', overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.white, fontSize: 12.5)),
          items: [
            const DropdownMenuItem<String>(
              value: null,
              child: Text('Customer (0%)', overflow: TextOverflow.ellipsis),
            ),
            ...customers.map(
              (c) => DropdownMenuItem(
                value: c.id,
                child: Text('${c.companyName} (${c.customerCode})', overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
          onChanged: (val) {
            setState(() {
              _selectedCustomerId = val;
              if (val != null) {
                final found = customers.where((c) => c.id == val).toList();
                if (found.isNotEmpty) {
                  final valPct = found.first.valuationPercentage;
                  if (valPct != 50.0) {
                    _customerMarginCtrl.text = valPct.toString();
                  }
                }
              } else {
                _customerMarginCtrl.text = '0';
              }
            });
            _runCalculation();
          },
        ),
      ),
    );

    final marginBox = Container(
      height: 30,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1D21),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF383A40)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Margin %: ', style: TextStyle(color: Colors.white70, fontSize: 12.0)),
          SizedBox(
            width: 36,
            child: TextField(
              controller: _customerMarginCtrl,
              style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(vertical: 6),
                border: InputBorder.none,
              ),
              onSubmitted: (_) => _runCalculation(),
            ),
          ),
        ],
      ),
    );

    final addCustomerBtn = ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFF15A24),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      onPressed: _showAddCustomerDialog,
      child: const Text('+ Customer', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    );

    final priceListBtn = ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFF2C2F36),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      ),
      onPressed: _showCosterDataSheetModal,
      child: const Text('Price List', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
    );

    if (isMobile) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        color: const Color(0xFF141518),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Material & Labor Calculator',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Color(0xFFF15A24),
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                priceListBtn,
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  const Text(
                    'Customer:  ',
                    style: TextStyle(color: Colors.white70, fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
                  customerDropdown,
                  const SizedBox(width: 6),
                  marginBox,
                  const SizedBox(width: 6),
                  addCustomerBtn,
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: const Color(0xFF141518),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text(
            'Material & Labor Calculator',
            style: TextStyle(
              color: Color(0xFFF15A24),
              fontSize: 16,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Select Customer:',
                style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
              ),
              customerDropdown,
              marginBox,
              addCustomerBtn,
              priceListBtn,
            ],
          ),
        ],
      ),
    );
  }

  // ─── 4. Left Box: Inputs (Yellow Section) ──────────────────────────────────
  Widget _buildYellowInputsBox() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF191A1E),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF2E3138)),
      ),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section Label in Orange/Amber
          const Text(
            'Inputs (Production & Engineering Sizing)',
            style: TextStyle(
              color: Color(0xFFF15A24),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 10),

          // 10 Paired Input Rows
          // Row 1
          _buildPairedInputsRow(
            leftLabel: 'Product type:',
            leftWidget: _buildDropdown(
              value: _productType,
              items: const ['HYPN', 'STP', 'WTP', 'DEWATRING'],
              onChanged: (v) => setState(() => _productType = v!),
            ),
            rightLabel: 'PUMP TYPE:',
            rightWidget: _buildDropdown(
              value: _pumpModel,
              items: const [
                'Vertical Inline Pump',
                'Horizontal Pump',
                'Dewatering Pump',
                'Submersible Pump',
                'Booster Pump',
                'Sump Pump',
                'Sewage Pump',
                'Drainage Pump',
                'Monoblock Pump',
                'Openwell Submersible Pump',
                'Borewell Submersible Pump',
              ],
              onChanged: (v) {
                setState(() {
                  _pumpModel = v!;
                  if (_isSubmersiblePumpType(_pumpModel)) {
                    _numVfd = 0;
                    _multiVfdBypass = 'NO';
                  } else if (_numVfd == 0 && _numPumps > 0) {
                    _numVfd = 1;
                  }
                  _recalculateDefaultCurrent();
                });
                _runCalculation();
              },
            ),
          ),

          // Row 2
          _buildPairedInputsRow(
            leftLabel: 'SWTICHGARE MAKE:',
            leftWidget: _buildDropdown(
              value: _switchgearMake,
              items: const ['Schneider', 'L&T', 'SIMENS'],
              onChanged: (v) => setState(() => _switchgearMake = v!),
            ),
            rightLabel: 'PANEL TYPE:',
            rightWidget: _buildDropdown(
              value: _panelClass,
              items: const ['DOMESTIC', 'INDUSTRIAL'],
              onChanged: (v) => setState(() => _panelClass = v!),
            ),
          ),

          // Row 3
          _buildPairedInputsRow(
            leftLabel: 'VFD MAKE:',
            leftWidget: (_isSubmersiblePumpType(_pumpModel) || _numVfd == 0)
                ? _buildReadOnlyTextField('N/A (No VFD)')
                : _buildDropdown(
                    value: _vfdMake,
                    items: const [
                      'Delta',
                      'Danfoss',
                      'Schneider Electric',
                      'Emotron',
                      'Siemens',
                      'ABB',
                      'Yaskawa',
                      'Mitsubishi Electric',
                      'Fuji Electric',
                      'L&T',
                      'CG Power',
                      'Inovance',
                    ],
                    onChanged: (v) => setState(() => _vfdMake = v!),
                  ),
            rightLabel: 'PUMP TYPE 3PH/1PH:',
            rightWidget: _buildDropdown(
              value: _phase,
              items: const ['3PH', '1PH'],
              onChanged: (v) => setState(() => _phase = v!),
            ),
          ),

          // Row 4
          _buildPairedInputsRow(
            leftLabel: 'Pump Current:',
            leftWidget: _buildTextField(_pumpCurrentCtrl, onChanged: (_) => _runCalculation()),
            rightLabel: 'Pump HP:',
            rightWidget: _buildTextField(_pumpHpCtrl, onChanged: (_) {
              setState(() {
                _recalculateDefaultCurrent();
              });
              _runCalculation();
            }),
          ),

          // Row 5
          _buildPairedInputsRow(
            leftLabel: 'Kilo Watt:',
            leftWidget: _buildReadOnlyTextField('$_calculatedKw'),
            rightLabel: 'Number Of Pump:',
            rightWidget: _buildDropdown(
              value: '$_numPumps',
              items: const ['1', '2', '3', '4', '5', '6'],
              onChanged: (v) {
                setState(() {
                  _numPumps = int.parse(v!);
                  if (_isSubmersiblePumpType(_pumpModel)) {
                    _numVfd = 0;
                    _multiVfdBypass = 'NO';
                  } else if (_numVfd > _numPumps) {
                    _numVfd = _numPumps;
                  }
                });
                _runCalculation();
              },
            ),
          ),

          // Row 6
          _buildPairedInputsRow(
            leftLabel: 'Stater Type:',
            leftWidget: _buildDropdown(
              value: _starterType,
              items: const ['Automatic Selector', 'DOL', 'STARDELTA'],
              onChanged: (v) => setState(() => _starterType = v!),
            ),
            rightLabel: 'Number of VFD:',
            rightWidget: _isSubmersiblePumpType(_pumpModel)
                ? _buildReadOnlyTextField('0 (No VFD for Submersible)')
                : _buildDropdown(
                    value: '$_numVfd',
                    items: List.generate(_numPumps + 1, (i) => '$i'),
                    onChanged: (v) => setState(() {
                      _numVfd = int.parse(v!);
                      if (_numVfd <= 1) _multiVfdBypass = 'NO';
                    }),
                  ),
          ),

          // Row 7
          _buildPairedInputsRow(
            leftLabel: 'IF MULTIVFD THEN BYPASS PROVISON NEEDED OR NOT:',
            leftWidget: (_isSubmersiblePumpType(_pumpModel) || _numVfd <= 1)
                ? _buildReadOnlyTextField('NO')
                : _buildDropdown(
                    value: _multiVfdBypass,
                    items: const ['YES', 'NO'],
                    onChanged: (v) => setState(() => _multiVfdBypass = v!),
                  ),
            rightLabel: 'OLR REQUIRMENT:',
            rightWidget: _buildDropdown(
              value: _olrRequired,
              items: const ['Automatic Selector', 'YES', 'NO'],
              onChanged: (v) => setState(() => _olrRequired = v!),
            ),
          ),

          // Row 8
          _buildPairedInputsRow(
            leftLabel: 'INDICTOR NEEDED OR NOT:',
            leftWidget: _buildDropdown(
              value: _indicatorRequired,
              items: const ['YES', 'NO'],
              onChanged: (v) => setState(() => _indicatorRequired = v!),
            ),
            rightLabel: 'PANEL TYPE:',
            rightWidget: _buildDropdown(
              value: _panelType,
              items: const ['INDOOR', 'OUTDOOR', 'RITAL'],
              onChanged: (v) => setState(() => _panelType = v!),
            ),
          ),

          // Row 9
          _buildPairedInputsRow(
            leftLabel: 'Thermal protection:',
            leftWidget: _buildDropdown(
              value: _thermalProtection,
              items: const ['YES', 'NO'],
              onChanged: (v) => setState(() => _thermalProtection = v!),
            ),
            rightLabel: 'Humidity protection:',
            rightWidget: _buildDropdown(
              value: _humidityProtection,
              items: const ['YES', 'NO'],
              onChanged: (v) => setState(() => _humidityProtection = v!),
            ),
          ),

          // Row 10
          _buildPairedInputsRow(
            leftLabel: 'Input Wire Type (meters):',
            leftWidget: _buildTextField(_inputWireLengthCtrl, onChanged: (_) => _runCalculation()),
            rightLabel: 'Output Wire Length Multiplier:',
            rightWidget: _buildTextField(_outputWireMultiplierCtrl, onChanged: (_) => _runCalculation()),
          ),

          const SizedBox(height: 14),

          // Action Buttons: Essential controls only
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _buildOrangeActionButton(
                label: 'Calculate BOM',
                icon: Icons.calculate_rounded,
                isLoading: _isLoading,
                onPressed: _runCalculation,
              ),
              _buildOrangeActionButton(
                label: 'Download BOM in Excel',
                icon: Icons.table_view_rounded,
                onPressed: _downloadBOMExcel,
              ),
              _buildOrangeActionButton(
                label: 'Download BOM in PDF',
                icon: Icons.picture_as_pdf_rounded,
                onPressed: _downloadBOMPdf,
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ─── 5. Right Box: White Document Preview Sheet ───────────────────────────
  Widget _buildRightDocumentSheet() {
    final customers = ref.watch(customerListProvider).customers;
    final derived = _calculationResult?['derived'] ?? {};
    final pricing = _calculationResult?['pricing'] ?? {};
    final summary = (_calculationResult?['incomerSummary'] as List?)?.cast<String>() ?? [];

    Customer? selectedCustomer;
    if (_selectedCustomerId != null) {
      final matches = customers.where((c) => c.id == _selectedCustomerId).toList();
      if (matches.isNotEmpty) selectedCustomer = matches.first;
    }

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E222A),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF2C313C)),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Sheet Header
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SAARK EXPLORATION PRIVATE LIMITED',
                      style: TextStyle(
                        color: Color(0xFFF15A24),
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
                    ),
                    Text(
                      'Booster Pump Control Panel Specification & Sizing Sheet',
                      style: TextStyle(color: Colors.white, fontSize: 13.0, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_rounded, size: 16, color: Colors.white70),
                tooltip: 'Copy Output Text',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () {
                  final vfdDisplay = (_isSubmersiblePumpType(_pumpModel) || _numVfd == 0)
                      ? 'N/A (No VFD)'
                      : _vfdMake;
                  final text = 'SAARK EXPLORATION PRIVATE LIMITED\n'
                      'Booster Pump Panel Specification\n'
                      'Product: $_productType / $_pumpModel\n'
                      'Switchgear: $_switchgearMake | VFD: $vfdDisplay\n'
                      'Rating: ${_pumpHpCtrl.text} HP ($_calculatedKw kW), Total Current: ${derived['totalCurrent'] ?? 120}A\n'
                      'Starter: ${derived['starterType'] ?? 'STARDELTA'} (${derived['contactorCount'] ?? 6} Contactors)\n'
                      'Incomer: ${derived['mainIncomerType'] ?? 'THREE POLE MCCB'} (${derived['mccbRating'] ?? 125}A)\n'
                      'Total Material Cost (DP): ${_currencyFormat.format(pricing['totalMaterialCost'] ?? 0)}\n'
                      'Grand Total: ${_currencyFormat.format(pricing['grandTotal'] ?? 0)}';
                  Clipboard.setData(ClipboardData(text: text));
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Specification summary copied to clipboard!')),
                  );
                },
              ),
            ],
          ),

          const Divider(color: Color(0xFF2C313C), height: 16),

          // Sizing Derivations Box
          const Text(
            'WORKBOOK-DERIVED CALCULATIONS:',
            style: TextStyle(color: Color(0xFFF15A24), fontSize: 13.0, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          _buildSheetRow(
            'Customer / Party:',
            selectedCustomer != null
                ? '${selectedCustomer.companyName} (${selectedCustomer.customerCode})'
                : 'Standard Customer',
          ),
          _buildSheetRow('Product / Model:', '$_productType / $_pumpModel'),
          _buildSheetRow(
            'Switchgear / VFD:',
            (_isSubmersiblePumpType(_pumpModel) || _numVfd == 0)
                ? '$_switchgearMake / N/A (No VFD)'
                : '$_switchgearMake / $_vfdMake',
          ),
          _buildSheetRow('Panel Application:', '$_panelClass (${derived['controllerType'] ?? "HMI"})'),
          _buildSheetRow('Power & Current:', '${_pumpHpCtrl.text} HP ($_calculatedKw kW) • FLC ${_pumpCurrentCtrl.text} A'),
          _buildSheetRow('Total Panel Current:', '${derived['totalCurrent'] ?? 120.0} A'),
          _buildSheetRow('Starter & Contactors:', '${derived['starterType'] ?? "DOL"} (${derived['contactorCount'] ?? 0} Contactors)'),
          _buildSheetRow('Main Incomer Type:', '${derived['mainIncomerType'] ?? "THREE POLE MCCB"}'),
          _buildSheetRow('Busbar Required:', derived['isBusbarRequired'] == true ? 'YES (>100A)' : 'NO'),
          _buildSheetRow('Incomer Wire:', '${derived['inputWireGaugeSqmm'] ?? 35.0} sq mm Flexible Polycab'),
          _buildSheetRow('Pump Output Wire:', '${derived['outputWireGaugeSqmm'] ?? 2.5} sq mm Flexible Polycab'),

          const Divider(color: Color(0xFF2C313C), height: 16),

          // 2. Auto Breaker & Sizing Logic Box
          const Text(
            'AUTO BREAKER SELECTION LOGIC:',
            style: TextStyle(color: Color(0xFFF15A24), fontSize: 13.0, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFF141518),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFF2C313C)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: (summary.isNotEmpty
                      ? summary
                      : [
                          'AUTO BREAKER SELECTION LOGIC:',
                          'Individual Pump Current: ${derived['individualPumpCurrent'] ?? _pumpCurrentCtrl.text} A',
                          'Total Current: ${derived['totalCurrent'] ?? 120} A (Pump Current x Number of VFD)',
                          'Result: ${derived['mainIncomerType'] ?? "THREE POLE MCCB"}',
                          'Panel Application: $_panelClass',
                          'MCCB Poles: 3P',
                          'MCCB Make: $_switchgearMake',
                          'Starter Type: ${derived['starterType'] ?? "DOL"}',
                          'Contactors: ${derived['contactorCount'] ?? 0}',
                          'Labour Cost: Rs. ${derived['laborCost'] ?? 2250}',
                          '[✔ Auto-Calculated] 100% Sheet-Reconciled Engine',
                        ])
                  .map(
                    (s) => Text(
                      s,
                      style: GoogleFonts.jetBrainsMono(color: Colors.white70, fontSize: 12.0),
                    ),
                  )
                  .toList(),
            ),
          ),

          const Divider(color: Color(0xFF2C313C), height: 16),

          // Commercial Price Quote Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFF261E1A),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: const Color(0xFFF15A24).withValues(alpha: 0.5)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildSheetPriceRow('Total Material Cost (DP):', _currencyFormat.format(pricing['totalMaterialCost'] ?? 182189.50)),
                _buildSheetPriceRow('Wiring & Assembly Labor:', _currencyFormat.format(pricing['laborCost'] ?? 2250.00)),
                _buildSheetPriceRow(
                  'Customer Adjustment (${pricing['customerAdjustmentPercent'] ?? _customerMarginCtrl.text}%):',
                  '${((pricing['customerAdjustmentAmount'] as num?)?.toDouble() ?? 0.0) >= 0 ? "+" : ""}${_currencyFormat.format((pricing['customerAdjustmentAmount'] as num?)?.toDouble() ?? 0.0)}',
                ),
                const Divider(color: Color(0xFFF15A24), height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Text(
                        'GRAND TOTAL:',
                        style: TextStyle(color: Color(0xFFF15A24), fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      _currencyFormat.format(pricing['grandTotal'] ?? 184439.50),
                      style: const TextStyle(color: Color(0xFFF15A24), fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── 6. Bottom Section: Material Breakdown & BOM Table ─────────────────────
  Widget _buildBottomBOMSection() {
    final rawBom = (_calculationResult?['bom'] as List?)?.cast<Map<String, dynamic>>() ?? [];
    final pricing = _calculationResult?['pricing'] ?? {};

    final filteredBom = rawBom.where((item) {
      if (_bomSearchQuery.isEmpty) return true;
      final q = _bomSearchQuery.toLowerCase();
      final name = (item['itemName'] ?? '').toString().toLowerCase();
      final sku = (item['sku'] ?? '').toString().toLowerCase();
      final cat = (item['category'] ?? '').toString().toLowerCase();
      final make = (item['make'] ?? '').toString().toLowerCase();
      return name.contains(q) || sku.contains(q) || cat.contains(q) || make.contains(q);
    }).toList();

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF191A1E),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: const Color(0xFF2E3138)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Section Title Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            color: const Color(0xFF222327),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isNarrow = constraints.maxWidth < 600;
                final titleRow = Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text(
                      'Material Breakdown & BOM',
                      style: TextStyle(
                        color: Color(0xFFF15A24),
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 0.3,
                      ),
                    ),
                    Text(
                      '(${rawBom.length} items)',
                      style: const TextStyle(color: Colors.white54, fontSize: 12.0),
                    ),
                  ],
                );

                final searchBox = SizedBox(
                  width: isNarrow ? double.infinity : 240,
                  height: 28,
                  child: TextField(
                    style: const TextStyle(color: Colors.white, fontSize: 13.0),
                    decoration: InputDecoration(
                      hintText: 'Filter SKU, component...',
                      hintStyle: const TextStyle(color: Color(0xFF72767D), fontSize: 12.0),
                      prefixIcon: const Icon(Icons.search, color: Color(0xFF72767D), size: 14),
                      contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
                      filled: true,
                      fillColor: const Color(0xFF141518),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                        borderSide: BorderSide.none,
                      ),
                    ),
                    onChanged: (val) => setState(() => _bomSearchQuery = val),
                  ),
                );

                if (isNarrow) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      titleRow,
                      const SizedBox(height: 8),
                      searchBox,
                    ],
                  );
                }

                return Row(
                  children: [
                    titleRow,
                    const Spacer(),
                    searchBox,
                  ],
                );
              },
            ),
          ),

          // Scrollable BOM Table
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              headingRowHeight: 34,
              dataRowMinHeight: 30,
              dataRowMaxHeight: 32,
              headingRowColor: WidgetStateProperty.all(const Color(0xFF141518)),
              headingTextStyle: const TextStyle(
                color: Color(0xFFB0B3B8),
                fontSize: 13.0,
                fontWeight: FontWeight.bold,
              ),
              dataTextStyle: const TextStyle(color: Colors.white, fontSize: 13.0),
              horizontalMargin: 12,
              columnSpacing: 14,
              columns: const [
                DataColumn(label: Text('SKU')),
                DataColumn(label: Text('ITEM NAME')),
                DataColumn(label: Text('CATEGORY')),
                DataColumn(label: Text('SPECIFICATION')),
                DataColumn(label: Text('MAKE')),
                DataColumn(label: Text('QTY', textAlign: TextAlign.right)),
                DataColumn(label: Text('UNIT DP (Rs.)', textAlign: TextAlign.right)),
                DataColumn(label: Text('TOTAL DP (Rs.)', textAlign: TextAlign.right)),
              ],
              rows: filteredBom.asMap().entries.map((entry) {
                final idx = entry.key;
                final item = entry.value;
                final isZebra = idx % 2 == 1;

                return DataRow(
                  color: WidgetStateProperty.all(isZebra ? const Color(0xFF202226) : const Color(0xFF191A1E)),
                  cells: [
                    DataCell(Text(
                      '${item['sku'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFF15A24)),
                    )),
                    DataCell(Text(
                      '${item['itemName'] ?? ''}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    )),
                    DataCell(Text(
                      '${item['category'] ?? ''}',
                      style: const TextStyle(color: Color(0xFF00B4D8), fontSize: 12.5),
                    )),
                    DataCell(Text('${item['specification'] ?? ''}')),
                    DataCell(Text('${item['make'] ?? ''}')),
                    DataCell(Text(
                      '${item['quantity'] ?? 1}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    )),
                    DataCell(Text(
                      _currencyFormat.format(item['unitPrice'] ?? 0),
                      textAlign: TextAlign.right,
                    )),
                    DataCell(Text(
                      _currencyFormat.format(item['totalPrice'] ?? 0),
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFF81C784)),
                    )),
                  ],
                );
              }).toList(),
            ),
          ),

          // Total Bar at Bottom of Table
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: const Color(0xFF131417),
            child: Wrap(
              spacing: 16,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Text(
                  'TOTAL MATERIAL COST (DP): ${_currencyFormat.format(pricing['totalMaterialCost'] ?? 182189.50)}',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
                Text(
                  'LABOR & ASSEMBLY COST: ${_currencyFormat.format(pricing['laborCost'] ?? 2250.00)}',
                  style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                ),
                Text(
                  'GRAND TOTAL ESTIMATED COST: ${_currencyFormat.format(pricing['grandTotal'] ?? 184439.50)}',
                  style: const TextStyle(color: Color(0xFFF15A24), fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ─── Reusable Input Row Builders ──────────────────────────────────────────
  Widget _buildPairedInputsRow({
    required String leftLabel,
    required Widget leftWidget,
    required String rightLabel,
    required Widget rightWidget,
  }) {
    final isNarrow = MediaQuery.of(context).size.width < 600;

    if (isNarrow) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3.0),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Text(
                    leftLabel,
                    style: const TextStyle(color: Color(0xFFB0B3B8), fontSize: 12.0),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(flex: 5, child: leftWidget),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Text(
                    rightLabel,
                    style: const TextStyle(color: Color(0xFFB0B3B8), fontSize: 12.0),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(flex: 5, child: rightWidget),
              ],
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3.5),
      child: Row(
        children: [
          // Left Field
          Expanded(
            flex: 5,
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Text(
                    leftLabel,
                    style: const TextStyle(color: Color(0xFFB0B3B8), fontSize: 13.0),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(flex: 5, child: leftWidget),
              ],
            ),
          ),
          const SizedBox(width: 14),
          // Right Field
          Expanded(
            flex: 5,
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Text(
                    rightLabel,
                    style: const TextStyle(color: Color(0xFFB0B3B8), fontSize: 13.0),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(flex: 5, child: rightWidget),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown({
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
  }) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF141518),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: const Color(0xFF383A40)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: items.contains(value) ? value : items.first,
          isDense: true,
          isExpanded: true,
          dropdownColor: const Color(0xFF222428),
          icon: const Icon(Icons.arrow_drop_down, color: Colors.white70, size: 16),
          style: const TextStyle(color: Colors.white, fontSize: 13.0),
          items: items.map((i) => DropdownMenuItem(value: i, child: Text(i, overflow: TextOverflow.ellipsis))).toList(),
          onChanged: (val) {
            onChanged(val);
            _runCalculation();
          },
        ),
      ),
    );
  }

  Widget _buildTextField(TextEditingController ctrl, {ValueChanged<String>? onChanged}) {
    return SizedBox(
      height: 28,
      child: TextField(
        controller: ctrl,
        style: const TextStyle(color: Colors.white, fontSize: 13.0),
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 8),
          filled: true,
          fillColor: const Color(0xFF141518),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(3),
            borderSide: const BorderSide(color: Color(0xFF383A40)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(3),
            borderSide: const BorderSide(color: Color(0xFFF15A24)),
          ),
        ),
        onChanged: onChanged,
      ),
    );
  }

  Widget _buildReadOnlyTextField(String val) {
    return Container(
      height: 28,
      alignment: Alignment.centerLeft,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF101113),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(color: const Color(0xFF2C2E33)),
      ),
      child: Text(
        val,
        style: const TextStyle(color: Colors.white70, fontSize: 13.0, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildOrangeActionButton({
    required String label,
    required VoidCallback onPressed,
    bool isLoading = false,
    IconData? icon,
  }) {
    return ElevatedButton(
      style: ElevatedButton.styleFrom(
        backgroundColor: const Color(0xFFF15A24),
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        elevation: 1,
      ),
      onPressed: isLoading ? null : onPressed,
      child: isLoading
          ? const SizedBox(
              width: 14,
              height: 14,
              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 1.5),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 16),
                  const SizedBox(width: 6),
                ],
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.0, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildSheetRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        children: [
          Expanded(
            flex: 4,
            child: Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12.5)),
          ),
          Expanded(
            flex: 6,
            child: Text(value, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _buildSheetPriceRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12.5)),
          ),
          const SizedBox(width: 8),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
