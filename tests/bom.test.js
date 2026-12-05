const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const { calculateBOM } = require('../server/bom/calculateBOM');
const master = require('../docs/bom-sheet/material_master.json');

const backendEnginePath = path.resolve(
  __dirname,
  '../apps/backend/dist/modules/panel-manufacturing/bom-engine/calculateBOM.js',
);
const calculateBOMBackend = fs.existsSync(backendEnginePath)
  ? require(backendEnginePath).calculateBOM
  : null;

describe('BOM Engine & Updated Google Sheet Reconciliation Suite', () => {
  it('Master catalog loads 619 unique items with valid DP prices and all VFD makes', () => {
    assert.strictEqual(master.length, 619, 'Expected 619 items in updated master snapshot');
    const itemsWithDP = master.filter((i) => i.dp !== null && i.dp !== undefined && !isNaN(parseFloat(i.dp)));
    assert.strictEqual(itemsWithDP.length, 619, 'All 619 items must have valid DP prices');
    const uniqueSkus = new Set(master.map((i) => String(i.sku)));
    assert.strictEqual(uniqueSkus.size, 619, 'SKUs must be unique in updated master');
    const deltaVfds = master.filter((i) => i.category === 'VFD' && i.make.toUpperCase() === 'DELTA');
    assert.strictEqual(deltaVfds.length, 19, 'Expected 19 Delta VFDs in updated master');
  });

  it('PDF Case (2-Pump 7.5HP 1-Delta-VFD 3PH DOL): Exact Match on Material 70477.76, Labour 2000, Grand 72477.76 (54 items)', () => {
    const res = calculateBOM(
      {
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
      master,
      { includeMainIncomer: true },
    );

    assert.strictEqual(res.materialList.length, 54);
    assert.strictEqual(res.skus['U'], 2);
    assert.strictEqual(res.skus['Y'], 359);
    assert.strictEqual(res.skus['AG'], 163);
    assert.strictEqual(res.skus['AT'], 567);
    assert.strictEqual(res.skus['BE'], 17);
    assert.strictEqual(res.skus['BG'], 527);
    assert.strictEqual(res.labour, 2000);
    assert.strictEqual(res.materialTotal, 70477.76);
    assert.strictEqual(res.grandTotal, 72477.76);
    if (calculateBOMBackend) {
      const resTs = calculateBOMBackend(
        {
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
        master,
        { includeMainIncomer: true },
      );
      assert.strictEqual(resTs.grandTotal, res.grandTotal);
    }
  });

  it('Sheet Case (HYPN 5HP 2-Pump 1-Delta-VFD 3PH): 100% Match on Quantities, SKUs (SVFD SKU 2), and Labour', () => {
    const res = calculateBOM(
      {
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
      master,
    );

    const expectedSkus = {
      U: 2,
      V: 13,
      W: 15,
      X: 'NOT REQUIRED',
      Y: 358,
      Z: 'NOT REQUIRED',
      AA: 'NOT REQ',
      AB: 133,
      AD: 'NOT REQUIRED',
      AE: 'NOT REQUIRED',
      AG: 161,
      AI: 'NOT REQUIRED',
      AJ: 211,
      AK: 'NOT REQUIRED',
      AL: 'NOT REQUIRED',
      AM: '"418":"8","419":"8","420":"8","421":"8"',
      AN: 'NOT REQUIRED',
      AO: '"430":"5","431":"5","432":"8","433":"8","434":"70","435":"1"',
      AP: 471,
      AQ: 500,
      AR: 470,
      AS: 501,
      AT: 567,
      AU: '"438":"100","439":"50","445":"70","446":"35"',
      AV: '"387":"3","388":"3","389":"3","390":"1","386":"1","396":"12","398":"5","399":"3"',
      AW: 455,
      AX: 474,
      AY: 473,
      AZ: 491,
      BA: 492,
      BB: 493,
      BC: 'NOT REQUIRED',
      BD: 499,
      BE: 17,
      BF: 529,
      BG: 527,
      BH: 532,
      BI: 477,
      BJ: 530,
      BK: 531,
      BM: '"487":"2","484":"20","627":"4","628":"30","629":"25","630":"2"',
    };

    for (const [col, expectedVal] of Object.entries(expectedSkus)) {
      assert.strictEqual(String(res.skus[col]), String(expectedVal), `SKU mismatch Col ${col}`);
    }

    assert.strictEqual(res.quantities['S'], 7.5);
    assert.strictEqual(res.quantities['T'], 15);
    assert.strictEqual(res.quantities['Z'], 'THREE POLE YELLOW SWITCH');
    assert.strictEqual(res.quantities['AJ'], 4);
    assert.strictEqual(res.labour, 2000);
    assert.strictEqual(res.materialTotal, 65759.76);
    assert.strictEqual(res.grandTotal, 67759.76);
  });

  it('Cases 1 to 20: Exact match on Material Total, Labour, Grand Total, Line Arithmetic, and TS/JS Parity', () => {
    for (let i = 1; i <= 20; i++) {
      const casePath = path.resolve(__dirname, `golden/golden_case${i}.json`);
      const testCase = JSON.parse(fs.readFileSync(casePath, 'utf-8'));
      const res = calculateBOM(testCase.inputs, master, { includeMainIncomer: true });

      assert.ok(res.materialList.length > 0, `Case ${i} should produce BOM items`);
      assert.strictEqual(res.labour, testCase.expected.labour, `Case ${i} labour mismatch`);
      assert.strictEqual(res.materialTotal, testCase.expected.materialTotalDP, `Case ${i} materialTotal mismatch`);
      assert.strictEqual(res.grandTotal, testCase.expected.grandTotalDP, `Case ${i} grandTotal mismatch`);

      // Verify line-item arithmetic matches materialTotal and grandTotal
      const lineSum = Math.round(
        res.materialList.reduce((acc, it) => {
          const lineExp = Math.round(it.quantity * it.unitPrice * 100) / 100;
          assert.strictEqual(it.totalPrice, lineExp, `Case ${i} line total mismatch for SKU ${it.sku}`);
          return acc + it.totalPrice;
        }, 0) * 100,
      ) / 100;
      assert.strictEqual(lineSum, res.materialTotal, `Case ${i} line sum != materialTotal`);
      assert.strictEqual(Math.round((res.materialTotal + res.labour) * 100) / 100, res.grandTotal, `Case ${i} grand != mat + labour`);

      // Verify key SKUs match reconciled golden snapshot
      for (const [col, expSku] of Object.entries(testCase.expected.skus)) {
        assert.strictEqual(String(res.skus[col]), String(expSku), `Case ${i} SKU mismatch Col ${col}`);
      }

      // Verify TS compiled backend engine produces identical output
      if (calculateBOMBackend) {
        const resTs = calculateBOMBackend(testCase.inputs, master, { includeMainIncomer: true });
        assert.strictEqual(resTs.materialTotal, res.materialTotal, `Case ${i} TS/JS materialTotal parity`);
        assert.strictEqual(resTs.labour, res.labour, `Case ${i} TS/JS labour parity`);
        assert.strictEqual(resTs.grandTotal, res.grandTotal, `Case ${i} TS/JS grandTotal parity`);
      }
    }
  });

  it('DLC mode (0 VFD) with explicit pump_current computes total current across all pumps (never 0A)', () => {
    const res = calculateBOM(
      {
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
      master,
      { includeMainIncomer: true },
    );
    assert.strictEqual(res.quantities['U'], 'DLC');
    assert.strictEqual(res.quantities['T'], 120);
    assert.strictEqual(res.quantities['Z'], 'THREE POLE MCCB');
    assert.strictEqual(res.quantities['AC'], 'YES');
    assert.strictEqual(res.skus['Z'], 30); // 125A 3P MCCB
  });

  it('Switchgear make L&T / SIMENS / Siemens falls back cleanly without dropping breakers/contactors/OLR', () => {
    for (const sw of ['L&T', 'SIMENS', 'Siemens']) {
      const res = calculateBOM(
        {
          product_type: 'HYPN',
          pump_model: 'Booster Pump',
          switchgear_make: sw,
          panel_class: 'INDUSTRIAL',
          vfd_make: 'Delta',
          phase: '3PH',
          pump_hp: 10,
          num_pumps: 2,
          starter_type: 'DOL',
          num_vfd: 1,
          olr_required: 'YES',
        },
        master,
        { includeMainIncomer: true, debug: true },
      );
      assert.notStrictEqual(res.skus['AB'], 'NOT FOUND', `${sw}: Control MCB must resolve`);
      assert.notStrictEqual(res.skus['AG'], 'NOT FOUND', `${sw}: Pump MCB must resolve`);
      assert.notStrictEqual(res.skus['AJ'], 'NOT FOUND', `${sw}: Contactors must resolve`);
      assert.notStrictEqual(res.skus['AK'], 'NOT FOUND', `${sw}: OLR must resolve`);
    }
  });

  it('Respects custom output_wire_multiplier and Automatic Selector threshold', () => {
    const base = calculateBOM(
      { pump_hp: 5, num_pumps: 2, num_vfd: 1, starter_type: 'Automatic Selector', output_wire_multiplier: 9 },
      master,
    );
    const custom = calculateBOM(
      { pump_hp: 5, num_pumps: 2, num_vfd: 1, starter_type: 'Automatic Selector', output_wire_multiplier: 12 },
      master,
    );
    assert.strictEqual(base.quantities['AH'], 'DOL');
    assert.strictEqual(base.quantities['AN'], 18);
    assert.strictEqual(custom.quantities['AN'], 24);
    assert.ok(custom.materialTotal > base.materialTotal, 'Higher output_wire_multiplier should increase material cost');

    const sd = calculateBOM({ pump_hp: 10, num_pumps: 2, num_vfd: 1, starter_type: 'Automatic Selector' }, master);
    assert.strictEqual(sd.quantities['AH'], 'STARDELTA');
  });

  it('Controller Selection: SVFD/MVFD thresholds (<=3, >=4, <15, >=15, >=25), auto Dewatering DLC, and explicit overrides', () => {
    // 0. SVFD (1 VFD) & MVFD (>1 VFD) thresholds per price list.xlsx SUB Category Type 3
    assert.strictEqual(calculateBOM({ pump_hp: 3, num_pumps: 2, num_vfd: 1 }, master).skus['U'], 1, '1 VFD <=3HP -> SKU 1 (SVFD)');
    assert.strictEqual(calculateBOM({ pump_hp: 5, num_pumps: 2, num_vfd: 1 }, master).skus['U'], 2, '1 VFD >=4HP -> SKU 2 (SVFD)');
    assert.strictEqual(calculateBOM({ pump_hp: 12.5, num_pumps: 2, num_vfd: 2 }, master).skus['U'], 3, '>1 VFD <15HP -> SKU 3 (MVFD)');
    assert.strictEqual(calculateBOM({ pump_hp: 15, num_pumps: 2, num_vfd: 2 }, master).skus['U'], 4, '>1 VFD >=15HP -> SKU 4 (MVFD)');
    assert.strictEqual(calculateBOM({ pump_hp: 25, num_pumps: 2, num_vfd: 2 }, master).skus['U'], 5, '>1 VFD >=25HP -> SKU 5 (MVFD)');

    // 1. Auto Dewatering DLC
    const dewat = calculateBOM(
      { product_type: 'DEWATRING', pump_model: 'Dewatering Pump', pump_hp: 5, num_pumps: 2, num_vfd: 0 },
      master,
    );
    assert.strictEqual(dewat.quantities['U'], 'DLC');
    assert.strictEqual(dewat.skus['U'], 10);

    // 2. Explicit HMI CONTROLLER STP (SKU 6)
    const stpHmi = calculateBOM(
      { product_type: 'STP', pump_hp: 20, num_pumps: 2, num_vfd: 1, controller_sku: '6' },
      master,
    );
    assert.strictEqual(stpHmi.quantities['U'], 'HMI');
    assert.strictEqual(stpHmi.skus['U'], 6);
    assert.strictEqual(stpHmi.skus['V'], 13);
    assert.strictEqual(stpHmi.skus['W'], 15);

    // 3. Explicit DLC controller override (SKU 10 or 12) switches power supply / relay card / incomer family to DLC
    const forcedDlc = calculateBOM(
      { product_type: 'HYPN', pump_hp: 5, num_pumps: 2, num_vfd: 1, controller_sku: '12' },
      master,
    );
    assert.strictEqual(forcedDlc.quantities['U'], 'DLC');
    assert.strictEqual(forcedDlc.skus['U'], 12);
    assert.strictEqual(forcedDlc.skus['V'], 14);
    assert.strictEqual(forcedDlc.skus['W'], 'NOT REQUIRED');
    assert.strictEqual(forcedDlc.quantities['Z'], 'NOT REQUIRED');

    // 4. Explicit HMI CONTROLLER DIESEL (SKU 7) & AI-PCU01 (SKU 8)
    const diesel = calculateBOM({ pump_hp: 10, num_pumps: 2, num_vfd: 1, controller_sku: '7' }, master);
    assert.strictEqual(diesel.quantities['U'], 'HMI');
    assert.strictEqual(diesel.skus['U'], 7);
    const aipcu = calculateBOM({ pump_hp: 5, num_pumps: 1, num_vfd: 1, controller_sku: '8' }, master);
    assert.strictEqual(aipcu.quantities['U'], 'HMI');
    assert.strictEqual(aipcu.skus['U'], 8);

    // 5. All 12 SAARK controllers resolve cleanly & fallback warns on unknown SKU
    for (let skuNum = 1; skuNum <= 12; skuNum++) {
      const explicitRes = calculateBOM(
        { pump_hp: 5, num_pumps: 2, num_vfd: 1, controller_sku: String(skuNum) },
        master,
      );
      assert.strictEqual(explicitRes.skus['U'], skuNum, `Controller SKU ${skuNum} must resolve cleanly`);
      const expectedFamily = skuNum >= 9 ? 'DLC' : 'HMI';
      assert.strictEqual(explicitRes.quantities['U'], expectedFamily, `SKU ${skuNum} family mismatch`);
      if (calculateBOMBackend) {
        const tsRes = calculateBOMBackend(
          { pump_hp: 5, num_pumps: 2, num_vfd: 1, controller_sku: String(skuNum) },
          master,
        );
        assert.strictEqual(tsRes.grandTotal, explicitRes.grandTotal, `TS/JS parity on controller SKU ${skuNum}`);
      }
    }

    const badCtrl = calculateBOM(
      { pump_hp: 5, num_pumps: 2, num_vfd: 1, controller_sku: '9999' },
      master,
      { debug: true },
    );
    assert.strictEqual(badCtrl.skus['U'], 2, 'Unknown controller_sku falls back to automatic SVFD SKU 2');
    assert.ok(badCtrl.debug.warnings.some((w) => w.includes('9999')), 'Warning logged for unknown controller SKU');
  });

  it('Matrix check: VFD makes, 1PH vs 3PH, Multi-VFD bypass=YES, OLR/Indicator, and Enclosures keep TS/JS parity and clean arithmetic', () => {
    const matrix = [
      { label: 'Delta 1PH 2HP 2P 1VFD', phase: '1PH', vfd_make: 'Delta', pump_hp: 2, num_pumps: 2, num_vfd: 1, panel_class: 'DOMESTIC' },
      { label: 'Danfoss 3PH 10HP 2P 2VFD Bypass=YES OLR=YES', phase: '3PH', vfd_make: 'Danfoss', pump_hp: 10, num_pumps: 2, num_vfd: 2, panel_class: 'INDUSTRIAL', multivfd_bypass: 'YES', olr_required: 'YES', indicator_required: 'YES', panel_type: 'OUTDOOR' },
      { label: 'Schneider 3PH 15HP 3P 2VFD RITAL STARDELTA', phase: '3PH', vfd_make: 'Schneider', pump_hp: 15, num_pumps: 3, num_vfd: 2, panel_class: 'INDUSTRIAL', starter_type: 'STARDELTA', panel_type: 'RITAL', indicator_required: 'YES' },
      { label: 'Schneider 3PH 7.5HP 2P 1VFD', phase: '3PH', vfd_make: 'Schneider', pump_hp: 7.5, num_pumps: 2, num_vfd: 1, panel_class: 'DOMESTIC' },
      { label: 'CG Emotron 3PH 5HP 2P 1VFD', phase: '3PH', vfd_make: 'CG', pump_hp: 5, num_pumps: 2, num_vfd: 1, panel_class: 'DOMESTIC' },
      { label: 'Emotron 3PH 20HP 2P 2VFD', phase: '3PH', vfd_make: 'Emotron', pump_hp: 20, num_pumps: 2, num_vfd: 2, panel_class: 'INDUSTRIAL' },
    ];

    for (const cfg of matrix) {
      const res = calculateBOM(cfg, master, { includeMainIncomer: true });
      assert.ok(res.materialList.length > 0, `${cfg.label}: BOM non-empty`);
      assert.notStrictEqual(res.skus['Y'], 'NOT FOUND', `${cfg.label}: VFD must resolve`);
      const lineSum = Math.round(
        res.materialList.reduce((acc, it) => acc + it.totalPrice, 0) * 100,
      ) / 100;
      assert.strictEqual(lineSum, res.materialTotal, `${cfg.label}: line sum != materialTotal`);
      assert.strictEqual(Math.round((res.materialTotal + res.labour) * 100) / 100, res.grandTotal, `${cfg.label}: grand != mat + labour`);
      if (calculateBOMBackend) {
        const resTs = calculateBOMBackend(cfg, master, { includeMainIncomer: true });
        assert.strictEqual(resTs.grandTotal, res.grandTotal, `${cfg.label}: TS/JS grandTotal parity`);
        assert.strictEqual(resTs.materialTotal, res.materialTotal, `${cfg.label}: TS/JS materialTotal parity`);
        assert.strictEqual(resTs.labour, res.labour, `${cfg.label}: TS/JS labour parity`);
      }
    }

    // Uncataloged VFD make (e.g., Fuji / ABB / INVT) must emit a clear warning rather than failing silently
    const missingVfd = calculateBOM(
      { phase: '3PH', vfd_make: 'Fuji', pump_hp: 5, num_pumps: 2, num_vfd: 1 },
      master,
      { debug: true },
    );
    assert.strictEqual(missingVfd.skus['Y'], 'NOT FOUND');
    assert.ok(
      missingVfd.debug.warnings.some((w) => w.includes('Y5 VFD') && w.includes('Fuji')),
      'Uncataloged VFD make emits clear Y5 VFD warning',
    );
  });

  it('Proves category/make filters resolve updated SKUs cleanly without row-range dependence', () => {
    const hmi = master.find((it) => String(it.sku) === '3');
    assert.ok(hmi && hmi.category.toUpperCase().includes('CONTROLLER'), 'SKU 3 is CONTROLLER');
    const ps = master.find((it) => String(it.sku) === '13');
    assert.ok(ps && ps.category.toUpperCase().includes('POWER SUPPLY'), 'SKU 13 is POWER SUPPLY');
    const rc = master.find((it) => String(it.sku) === '15');
    assert.ok(rc && rc.category.toUpperCase().includes('SWITCH'), 'SKU 15 is Relay Card');
    const vfd5 = master.find((it) => String(it.sku) === '351');
    assert.ok(vfd5 && vfd5.category === 'VFD' && vfd5.make === 'DELTA', 'SKU 351 is 5HP Delta VFD');
    const sw16 = master.find((it) => String(it.sku) === '514');
    assert.ok(sw16 && sw16.make === 'Salzer', 'SKU 514 is Salzer 16A 3P switch');
    const wire25 = master.find((it) => String(it.sku) === '426');
    assert.ok(wire25 && wire25.category.toUpperCase().includes('WIRE') && wire25.make.toUpperCase().includes('POLYCAB'), 'SKU 426 is 2.5 sqmm Polycab wire');
  });

  it('Dynamic content transitions: effective wire gauge summary, >250A 36kA MCCB fallback, and catalog sweep', () => {
    // 1. Derived wire gauge reflects actual 6 sqmm minimum power wire instead of stale 4 sqmm
    const pdfRes = calculateBOM(
      {
        product_type: 'HYPN',
        pump_model: 'Submersible Pump',
        switchgear_make: 'Schneider',
        panel_class: 'DOMESTIC',
        vfd_make: 'Delta',
        phase: '3PH',
        pump_current: 15,
        pump_hp: 7.5,
        num_pumps: 2,
        num_vfd: 1,
        starter_type: 'DOL',
        indicator_required: 'NO',
        thermal_protection: 'YES',
      },
      master,
      { includeMainIncomer: true, debug: true },
    );
    assert.strictEqual(pdfRes.debug.intermediateValues.inputWireSqmm, 6);
    assert.strictEqual(pdfRes.debug.intermediateValues.outputWireSqmm, 6);

    // 2. High-current >250A panel falls back from 25KA to 36KA MCCB cleanly (no NOT FOUND / APP-INCOMER)
    const highAmp = calculateBOM(
      {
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
      },
      master,
      { includeMainIncomer: true, debug: true },
    );
    assert.notStrictEqual(highAmp.skus['Z'], 'NOT FOUND', '300A+ panel must resolve 36kA MCCB instead of NOT FOUND');
    assert.ok(
      highAmp.materialList.every((it) => it.sku !== 'APP-INCOMER' && it.unitPrice > 0),
      'High-amp MCCB resolves with catalog price',
    );
    if (calculateBOMBackend) {
      const highAmpTs = calculateBOMBackend(
        {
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
        },
        master,
        { includeMainIncomer: true, debug: true },
      );
      assert.strictEqual(highAmpTs.grandTotal, highAmp.grandTotal, 'High-amp TS/JS parity');
    }

    // 3. Sweep all standard catalog HP ratings (1..40 HP) x pumps x VFDs x makes x starters
    const stdHps = [1, 2, 3, 5, 7.5, 10, 15, 20, 25, 30, 40];
    let verifiedCount = 0;
    for (const hp of stdHps) {
      for (const pumps of [1, 2, 3]) {
        for (const vfd of [0, 1]) {
          for (const make of ['Schneider', 'L&T', 'SIMENS']) {
            const r = calculateBOM(
              {
                product_type: 'HYPN',
                switchgear_make: make,
                panel_class: hp >= 25 ? 'INDUSTRIAL' : 'DOMESTIC',
                vfd_make: 'Delta',
                phase: '3PH',
                pump_hp: hp,
                num_pumps: pumps,
                num_vfd: vfd,
                starter_type: 'Automatic Selector',
                olr_required: 'YES',
                indicator_required: 'YES',
              },
              master,
              { includeMainIncomer: true },
            );
            verifiedCount++;
            assert.ok(
              r.materialList.every((it) => it.sku !== 'NOT FOUND' && it.unitPrice > 0 && !Number.isNaN(it.totalPrice)),
              `HP=${hp} Pumps=${pumps} VFD=${vfd} Make=${make}: every BOM item must resolve cleanly`,
            );
            assert.ok(r.labour > 0 && r.grandTotal > r.materialTotal, `HP=${hp}: labour and grandTotal positive`);
          }
        }
      }
    }
    assert.strictEqual(verifiedCount, 198);
  });
});
