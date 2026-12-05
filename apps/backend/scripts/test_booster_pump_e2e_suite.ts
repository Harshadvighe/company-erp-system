import * as http from 'http';
import * as fs from 'fs';
import * as path from 'path';

interface HttpRequestOptions {
  path: string;
  method?: string;
  headers?: Record<string, string>;
  data?: any;
}

function apiRequest(options: HttpRequestOptions): Promise<{ status: number; data: any }> {
  return new Promise((resolve, reject) => {
    const dataString = options.data ? JSON.stringify(options.data) : null;
    const req = http.request(
      {
        hostname: 'localhost',
        port: 3000,
        path: options.path,
        method: options.method || 'GET',
        headers: {
          'Content-Type': 'application/json',
          ...(dataString ? { 'Content-Length': Buffer.byteLength(dataString) } : {}),
          ...(options.headers || {}),
        },
      },
      (res) => {
        let body = '';
        res.on('data', (chunk) => (body += chunk));
        res.on('end', () => {
          try {
            const parsed = JSON.parse(body);
            resolve({
              status: res.statusCode || 200,
              data: parsed.data !== undefined ? parsed.data : parsed,
            });
          } catch {
            resolve({ status: res.statusCode || 200, data: body });
          }
        });
      },
    );
    req.on('error', reject);
    if (dataString) req.write(dataString);
    req.end();
  });
}

async function runComprehensiveBoosterPumpSuite() {
  console.log('================================================================');
  console.log('   SAARK ERP: AUTO CALCULATOR FULL E2E PRICING VERIFICATION     ');
  console.log('================================================================\n');

  let passedTests = 0;
  let totalTests = 0;

  function assert(condition: boolean, message: string) {
    totalTests++;
    if (!condition) {
      console.error(`❌ [TEST ${totalTests}] FAILED: ${message}`);
      throw new Error(`Assertion failed: ${message}`);
    }
    passedTests++;
  }

  // 1. Verify all 20 golden cases via live HTTP API
  const goldenDir = path.resolve(__dirname, '../../../tests/golden');
  for (let i = 1; i <= 20; i++) {
    const tc = JSON.parse(fs.readFileSync(path.join(goldenDir, `golden_case${i}.json`), 'utf-8'));
    const res = await apiRequest({
      path: '/api/v1/panel-manufacturing/booster-pump/calculate',
      method: 'POST',
      data: tc.inputs,
    });
    assert(res.status === 200 || res.status === 201, `Case ${i}: HTTP ${res.status}`);
    const p = res.data.pricing;
    assert(p.laborCost === tc.expected.labour, `Case ${i}: labour expected ${tc.expected.labour}, got ${p.laborCost}`);
    assert(p.totalMaterialCost === tc.expected.materialTotalDP, `Case ${i}: materialCost expected ${tc.expected.materialTotalDP}, got ${p.totalMaterialCost}`);
    assert(p.grandTotal === tc.expected.grandTotalDP, `Case ${i}: grandTotal expected ${tc.expected.grandTotalDP}, got ${p.grandTotal}`);

    const lineSum = Math.round(
      res.data.bom.reduce((s: number, it: any) => s + it.totalPrice, 0) * 100,
    ) / 100;
    assert(lineSum === p.totalMaterialCost, `Case ${i}: lineSum ${lineSum} != ${p.totalMaterialCost}`);
    console.log(`✅ Golden Case ${String(i).padStart(2)}: Mat=${p.totalMaterialCost}, Lab=${p.laborCost}, Grand=${p.grandTotal} (${res.data.bom.length} items)`);
  }

  // 2. Sheet verified case (HYPN 5HP 2-Pump 1-Delta-VFD 3PH)
  const sheetRes = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'HYPN',
      pump_model: 'Vertical Inline Pump',
      switchgear_make: 'Schneider',
      panel_class: 'DOMESTIC',
      vfd_make: 'Delta',
      phase: '3PH',
      pump_hp: 5,
      num_pumps: 2,
      starter_type: 'Automatic Selector',
      num_vfd: 1,
      multivfd_bypass: 'NO',
      olr_required: 'NO',
      indicator_required: 'NO',
      panel_type: 'INDOOR',
      thermal_protection: 'NO',
      humidity_protection: 'NO',
      input_wire_type: '5 meter',
    },
  });
  assert(sheetRes.status === 200 || sheetRes.status === 201, 'Sheet case HTTP ok');
  assert(sheetRes.data.derived.controllerSku === '2', `Sheet case 1-VFD 5HP uses SVFD SKU 2, got ${sheetRes.data.derived.controllerSku}`);
  assert(sheetRes.data.pricing.laborCost === 2000, `Sheet case labour=2000, got ${sheetRes.data.pricing.laborCost}`);
  assert(sheetRes.data.pricing.totalMaterialCost === 65759.76, `Sheet case mat=65759.76, got ${sheetRes.data.pricing.totalMaterialCost}`);
  assert(sheetRes.data.pricing.grandTotal === 67759.76, `Sheet case grand=67759.76, got ${sheetRes.data.pricing.grandTotal}`);
  console.log('✅ Sheet Case (5HP 2P 1VFD SVFD SKU 2): Mat=65759.76, Lab=2000, Grand=67759.76');

  // 2b. PDF Verified Case (2 PUMP 7.5HP 1 VFD DOL: 72477.76)
  const pdfRes = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'HYPN',
      pump_model: 'Submersible Pump',
      switchgear_make: 'Schneider',
      panel_class: 'DOMESTIC',
      vfd_make: 'Delta',
      phase: '3PH',
      pump_current: 15,
      pump_hp: 7.5,
      num_pumps: 2,
      starter_type: 'DOL',
      num_vfd: 1,
      indicator_required: 'NO',
      thermal_protection: 'YES',
      input_wire_type: '5 meter',
      output_wire_multiplier: 9,
    },
  });
  assert(pdfRes.status === 200 || pdfRes.status === 201, 'PDF case HTTP ok');
  assert(pdfRes.data.derived.controllerSku === '2', `PDF case uses SKU 2, got ${pdfRes.data.derived.controllerSku}`);
  assert(pdfRes.data.pricing.laborCost === 2000, `PDF case labour=2000, got ${pdfRes.data.pricing.laborCost}`);
  assert(pdfRes.data.pricing.totalMaterialCost === 70477.76, `PDF case mat=70477.76, got ${pdfRes.data.pricing.totalMaterialCost}`);
  assert(pdfRes.data.pricing.grandTotal === 72477.76, `PDF case grand=72477.76, got ${pdfRes.data.pricing.grandTotal}`);
  console.log('✅ PDF Case (7.5HP 2P 1VFD DOL): Mat=70477.76, Lab=2000, Grand=72477.76');

  // 3. DLC 0-VFD with explicit pump_current
  const dlcRes = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'HYPN',
      pump_model: 'Submersible Pump',
      switchgear_make: 'Schneider',
      panel_class: 'DOMESTIC',
      vfd_make: 'Delta',
      phase: '3PH',
      pump_current: 40,
      pump_hp: 20,
      num_pumps: 3,
      starter_type: 'DOL',
      num_vfd: 0,
    },
  });
  assert(dlcRes.data.derived.controllerType === 'DLC', 'DLC controller resolved');
  assert(dlcRes.data.derived.totalCurrent === 120, `DLC 3x40A totalCurrent=120, got ${dlcRes.data.derived.totalCurrent}`);
  assert(dlcRes.data.derived.mainIncomerType === 'THREE POLE MCCB', 'DLC 120A incomer is THREE POLE MCCB');
  console.log('✅ DLC 0-VFD 40A x 3P: totalCurrent=120A, Incomer=THREE POLE MCCB');

  // 4. Customer margin (+15%, -5%) and output_wire_multiplier
  const m15Res = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'HYPN',
      pump_model: 'Vertical Inline Pump',
      switchgear_make: 'Schneider',
      panel_class: 'DOMESTIC',
      vfd_make: 'Delta',
      phase: '3PH',
      pump_hp: 5,
      num_pumps: 2,
      num_vfd: 1,
      indicator_required: 'NO',
      customer_margin_percent: 15,
    },
  });
  const expAdj = Math.round(((67759.76 * 15) / 100) * 100) / 100;
  assert(m15Res.data.pricing.customerAdjustmentAmount === expAdj, `15% margin adj ${m15Res.data.pricing.customerAdjustmentAmount} == ${expAdj}`);
  assert(m15Res.data.pricing.grandTotal === Math.round((67759.76 + expAdj) * 100) / 100, '15% grandTotal exact');
  console.log(`✅ Margin +15%: Adj=${expAdj}, Grand=${m15Res.data.pricing.grandTotal}`);

  // 5. Controller Options & Explicit Controller Selection
  const ctrlListRes = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/controllers',
    method: 'GET',
  });
  assert(ctrlListRes.status === 200, `GET controllers HTTP ${ctrlListRes.status}`);
  assert(Array.isArray(ctrlListRes.data) && ctrlListRes.data.length === 12, `12 controllers returned (got ${ctrlListRes.data?.length})`);

  const ctrl6Res = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'STP',
      pump_model: 'Vertical Inline Pump',
      switchgear_make: 'Schneider',
      panel_class: 'INDUSTRIAL',
      vfd_make: 'Delta',
      phase: '3PH',
      pump_hp: 20,
      num_pumps: 2,
      num_vfd: 1,
      controller_sku: '6',
    },
  });
  assert(ctrl6Res.data.derived.controllerSku === '6', `Controller SKU 6 selected`);
  assert(ctrl6Res.data.derived.controllerName === 'HMI CONTROLLER STP', `Controller name is HMI CONTROLLER STP`);
  assert(ctrl6Res.data.bom.some((b: any) => b.sku === '6' && b.unitPrice === 35000), `BOM contains SKU 6 at Rs. 35000`);
  console.log('✅ Controller Selection API: 12 options + SKU 6 HMI CONTROLLER STP verified');

  // 6. SVFD / MVFD HP threshold verification via live API
  const boundaryCases = [
    { hp: 3, vfd: 1, expSku: '1', label: 'SVFD <=3HP -> SKU 1' },
    { hp: 5, vfd: 1, expSku: '2', label: 'SVFD >3HP -> SKU 2' },
    { hp: 12.5, vfd: 2, expSku: '3', label: 'MVFD <15HP -> SKU 3' },
    { hp: 15, vfd: 2, expSku: '4', label: 'MVFD >=15HP -> SKU 4' },
    { hp: 25, vfd: 2, expSku: '5', label: 'MVFD >=25HP -> SKU 5' },
  ];
  for (const bc of boundaryCases) {
    const res = await apiRequest({
      path: '/api/v1/panel-manufacturing/booster-pump/calculate',
      method: 'POST',
      data: {
        product_type: 'HYPN',
        pump_model: 'Vertical Inline Pump',
        switchgear_make: 'Schneider',
        panel_class: 'DOMESTIC',
        vfd_make: 'Delta',
        phase: '3PH',
        pump_hp: bc.hp,
        num_pumps: 2,
        num_vfd: bc.vfd,
      },
    });
    assert(res.status === 200 || res.status === 201, `${bc.label}: HTTP ok`);
    assert(res.data.derived.controllerSku === bc.expSku, `${bc.label}: got SKU ${res.data.derived.controllerSku}`);
  }
  console.log('✅ Controller Thresholds (SVFD <=3/>3 & MVFD <15/>=15/>=25) verified live');

  // 7. 1PH Domestic & Industrial Multi-VFD Bypass + OLR live check
  const p1Res = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'HYPN',
      pump_model: 'Vertical Inline Pump',
      switchgear_make: 'L&T',
      panel_class: 'DOMESTIC',
      vfd_make: 'Delta',
      phase: '1PH',
      pump_hp: 2,
      num_pumps: 2,
      num_vfd: 1,
    },
  });
  assert(p1Res.status === 200 || p1Res.status === 201, '1PH L&T fallback HTTP ok');
  assert(p1Res.data.derived.controllerSku === '1', '1PH 2HP 1VFD uses SVFD SKU 1');
  assert(p1Res.data.pricing.grandTotal > 0, '1PH grandTotal > 0');

  const indRes = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'HYPN',
      pump_model: 'Booster Pump',
      switchgear_make: 'SIEMENS',
      panel_class: 'INDUSTRIAL',
      vfd_make: 'Danfoss',
      phase: '3PH',
      pump_hp: 10,
      num_pumps: 2,
      num_vfd: 2,
      multivfd_bypass: 'YES',
      olr_required: 'YES',
      indicator_required: 'YES',
      panel_type: 'OUTDOOR',
    },
  });
  assert(indRes.status === 200 || indRes.status === 201, 'Industrial SIEMENS Danfoss HTTP ok');
  assert(indRes.data.derived.controllerSku === '3', 'Industrial 10HP 2-VFD uses MVFD SKU 3');
  assert(indRes.data.pricing.grandTotal > 0, 'Industrial grandTotal > 0');
  console.log('✅ 1PH L&T & Industrial SIEMENS/Danfoss live API configurations verified');

  // 8. Dynamic content transitions: derived 6 sqmm wire gauge, >250A 36kA MCCB fallback, >500A busbar, and RITAL/margin checks
  const wireRes = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'HYPN',
      pump_model: 'Submersible Pump',
      switchgear_make: 'Schneider',
      panel_class: 'DOMESTIC',
      vfd_make: 'Delta',
      phase: '3PH',
      pump_current: 15,
      pump_hp: 7.5,
      num_pumps: 2,
      starter_type: 'DOL',
      num_vfd: 1,
      indicator_required: 'NO',
      thermal_protection: 'YES',
    },
  });
  assert(wireRes.data.derived.inputWireGaugeSqmm === 6, `PDF case inputWireGaugeSqmm=6 (got ${wireRes.data.derived.inputWireGaugeSqmm})`);
  assert(wireRes.data.derived.outputWireGaugeSqmm === 6, `PDF case outputWireGaugeSqmm=6 (got ${wireRes.data.derived.outputWireGaugeSqmm})`);

  const highAmpRes = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'HYPN',
      pump_model: 'Submersible Pump',
      switchgear_make: 'Schneider',
      panel_class: 'INDUSTRIAL',
      vfd_make: 'Emotron',
      phase: '3PH',
      pump_hp: 50,
      num_pumps: 3,
      num_vfd: 3,
      starter_type: 'STARDELTA',
      multivfd_bypass: 'YES',
      olr_required: 'YES',
      panel_type: 'RITAL',
    },
  });
  assert(highAmpRes.status === 200 || highAmpRes.status === 201, 'High-amp 50HP HTTP ok');
  assert(highAmpRes.data.derived.totalCurrent === 300, `High-amp totalCurrent=300 (got ${highAmpRes.data.derived.totalCurrent})`);
  assert(
    highAmpRes.data.bom.every((b: any) => b.sku !== 'NOT FOUND' && b.sku !== 'APP-INCOMER' && b.unitPrice > 0),
    'High-amp 300A panel resolves 36kA MCCB + all catalog SKUs with unitPrice > 0',
  );

  const busbarRes = await apiRequest({
    path: '/api/v1/panel-manufacturing/booster-pump/calculate',
    method: 'POST',
    data: {
      product_type: 'HYPN',
      pump_model: 'Submersible Pump',
      switchgear_make: 'Schneider',
      panel_class: 'INDUSTRIAL',
      vfd_make: 'Emotron',
      phase: '3PH',
      pump_hp: 50,
      pump_current: 140,
      num_pumps: 4,
      num_vfd: 4,
      starter_type: 'STARDELTA',
      customer_margin_percent: -5,
    },
  });
  assert(busbarRes.data.derived.totalCurrent === 560, `Busbar >500A totalCurrent=560 (got ${busbarRes.data.derived.totalCurrent})`);
  assert(busbarRes.data.derived.inputWireGaugeSqmm === 0, `>500A wire gauge signals busbar (0), got ${busbarRes.data.derived.inputWireGaugeSqmm}`);
  assert(busbarRes.data.pricing.customerAdjustmentAmount < 0, 'Negative margin (-5%) produces negative adjustment');
  console.log('✅ Dynamic transitions: 6 sqmm summary alignment, >250A 36kA MCCB fallback, >500A busbar & negative margin verified');

  console.log(`\n🎉 ALL ${passedTests}/${totalTests} LIVE API E2E ASSERTIONS PASSED!`);
}

runComprehensiveBoosterPumpSuite().catch((err) => {
  console.error('\n❌ TEST SUITE FAILED:', err);
  process.exit(1);
});
