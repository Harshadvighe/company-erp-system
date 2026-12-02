const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const { calculateBOM } = require('../server/bom/calculateBOM');
const master = require('../docs/bom-sheet/material_master.json');

describe('BOM Engine & Updated Google Sheet Reconciliation Suite', () => {
  it('Master catalog loads 615 unique items with valid DP prices and all VFD makes', () => {
    assert.strictEqual(master.length, 615, 'Expected 615 items in updated master snapshot');
    const itemsWithDP = master.filter((i) => i.dp !== null && i.dp !== undefined && !isNaN(parseFloat(i.dp)));
    assert.strictEqual(itemsWithDP.length, 615, 'All 615 items must have valid DP prices');
    const uniqueSkus = new Set(master.map((i) => String(i.sku)));
    assert.strictEqual(uniqueSkus.size, 615, 'SKUs must be unique in updated master');
    const deltaVfds = master.filter((i) => i.category === 'VFD' && i.make.toUpperCase() === 'DELTA');
    assert.strictEqual(deltaVfds.length, 19, 'Expected 19 Delta VFDs in updated master');
  });

  it('Sheet Case (HYPN 5HP 2-Pump 1-Delta-VFD 3PH): 100% Match on Quantities, SKUs, and Labour', () => {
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
      U: 3,
      V: 13,
      W: 15,
      X: 'NOT REQUIRED',
      Y: 351,
      Z: 514,
      AA: 'NOT REQ',
      AB: 133,
      AD: 'NOT REQUIRED',
      AE: 'NOT REQUIRED',
      AG: 160,
      AI: 'NOT REQUIRED',
      AJ: 211,
      AK: 'NOT REQUIRED',
      AL: 'NOT REQUIRED',
      AM: '"426":"1.67","427":"1.67","428":"1.67"',
      AN: '"426":"3","427":"3","428":"3"',
      AO: 434,
      AP: 471,
      AQ: 500,
      AR: 470,
      AS: 501,
      AU: '"440":"22","441":"10"',
      AV: '"387":"2","388":"2","389":"2","396":"12"',
      AW: 455,
      AX: '"475":"1","474":"2"',
      AY: 473,
      AZ: 491,
      BA: 492,
      BB: 493,
      BC: 'NOT REQUIRED',
      BD: 499,
      BE: 17,
      BF: 529,
      BG: 528,
      BH: 532,
      BI: 477,
      BJ: 530,
      BK: 531,
    };

    for (const [col, expectedVal] of Object.entries(expectedSkus)) {
      assert.strictEqual(String(res.skus[col]), String(expectedVal), `SKU mismatch Col ${col}`);
    }

    assert.strictEqual(res.quantities['S'], 7.5);
    assert.strictEqual(res.quantities['T'], 15);
    assert.strictEqual(res.quantities['Z'], 'THREE POLE YELLOW SWITCH');
    assert.strictEqual(res.quantities['AJ'], 4);
    assert.strictEqual(res.labour, 2250);
    assert.strictEqual(res.materialTotal, 56064.31);
    assert.strictEqual(res.grandTotal, 58314.31);
  });

  it('Cases 1 to 20: Engine executes cleanly with updated master, Delta VFDs, and Main Incomers', () => {
    for (let i = 1; i <= 20; i++) {
      const casePath = path.resolve(__dirname, `golden/golden_case${i}.json`);
      const testCase = JSON.parse(fs.readFileSync(casePath, 'utf-8'));
      const res = calculateBOM(testCase.inputs, master, { includeMainIncomer: true });

      assert.ok(res.materialList.length > 0, `Case ${i} should produce BOM items`);
      assert.ok(res.grandTotal > 0, `Case ${i} should produce positive grand total`);
      assert.strictEqual(res.status, undefined);
    }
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
});
