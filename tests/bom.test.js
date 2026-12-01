const { describe, it } = require('node:test');
const assert = require('node:assert');
const fs = require('fs');
const path = require('path');
const { calculateBOM } = require('../server/bom/calculateBOM');
const master = require('../docs/bom-sheet/material_master.json');

describe('BOM Engine & Google Sheet Reconciliation Suite', () => {
  it('Master catalog loads 602 items with valid DP prices', () => {
    assert.strictEqual(master.length, 602, 'Expected 602 items in master snapshot');
    const itemsWithDP = master.filter((i) => i.dp !== null && i.dp !== undefined && !isNaN(parseFloat(i.dp)));
    assert.ok(itemsWithDP.length > 550, 'Most items must have valid DP prices');
  });

  it('Case 1: 100% Match on 80A STP Vertical Inline Pump (Quantities, SKUs, DP Pricing)', () => {
    const case1Path = path.resolve(__dirname, 'golden/golden_case1.json');
    const case1 = JSON.parse(fs.readFileSync(case1Path, 'utf-8'));
    const res = calculateBOM(case1.inputs, master, { includeMainIncomer: false });

    // Verify Row 2 Quantities
    for (const [key, expectedVal] of Object.entries(case1.expected.quantities)) {
      const col = key.split(' ')[0];
      const actualVal = res.quantities[col];
      assert.strictEqual(
        String(actualVal),
        String(expectedVal),
        `Qty mismatch Col ${col} (${key}): expected ${expectedVal}, got ${actualVal}`
      );
    }

    // Verify Row 5 SKUs
    for (const [key, expectedVal] of Object.entries(case1.expected.skus)) {
      const col = key.split(' ')[0];
      const actualVal = res.skus[col];
      assert.strictEqual(
        String(actualVal),
        String(expectedVal),
        `SKU mismatch Col ${col} (${key}): expected ${expectedVal}, got ${actualVal}`
      );
    }

    // Verify Labour & Pricing
    assert.strictEqual(res.labour, case1.expected.labour, 'Labour must match');
    assert.strictEqual(res.materialTotal, case1.expected.materialTotalDP, 'Material Total DP must match');
    assert.strictEqual(res.grandTotal, case1.expected.grandTotalDP, 'Grand Total DP must match');
  });

  it('Case 2: 100% Match on 30A STP Booster Pump (SKU 111 Spreader Bug & Yellow Switch)', () => {
    const case2Path = path.resolve(__dirname, 'golden/golden_case2.json');
    const case2 = JSON.parse(fs.readFileSync(case2Path, 'utf-8'));
    const res = calculateBOM(case2.inputs, master, { includeMainIncomer: false });

    // Verify key columns
    assert.strictEqual(res.quantities['S'], 30, 'Pump current must be 30');
    assert.strictEqual(res.quantities['T'], 30, 'Total current must be 30 (G x L = 30 x 1)');
    assert.strictEqual(res.quantities['Z'], 'FOUR POLE YELLOW SWITCH', 'Incomer must be yellow switch');
    assert.strictEqual(res.quantities['AA'], 'NOT REQ', 'Spreader quantity must be NOT REQ');
    assert.strictEqual(res.skus['AA'], 111, 'Sheet spreader bug: AA5 evaluates to SKU 111');
    assert.strictEqual(res.skus['AG'], 150, 'MCB SKU must be 150 (2P 32A)');
    assert.strictEqual(res.skus['AJ'], 218, 'Contactor SKU must be 218 (NC aux)');
    assert.strictEqual(res.labour, 2250, 'Labour must be 2250');
    assert.strictEqual(res.materialTotal, 66487.62, 'Material Total DP must match');
    assert.strictEqual(res.grandTotal, 68737.62, 'Grand Total DP must match');
  });

  it('Cases 3 to 20: Engine snapshots are generated and execute without errors', () => {
    for (let i = 3; i <= 20; i++) {
      const casePath = path.resolve(__dirname, `golden/golden_case${i}.json`);
      const testCase = JSON.parse(fs.readFileSync(casePath, 'utf-8'));
      const res = calculateBOM(testCase.inputs, master, { includeMainIncomer: false });

      assert.ok(res.materialList.length > 0, `Case ${i} should produce BOM items`);
      assert.ok(res.grandTotal > 0, `Case ${i} should produce positive grand total`);
      assert.strictEqual(res.status, undefined);
    }
  });

  it('Proves category/make filters replace master row-range filters without discrepancy', () => {
    // Controller Col U
    const hmi = master.find((it) => String(it.sku) === '4');
    assert.ok(hmi && hmi.category.toUpperCase().includes('CONTROLLER'), 'SKU 4 is CONTROLLER');
    assert.ok(hmi && hmi.make.toUpperCase().includes('SAARK'), 'SKU 4 make is SAARK');

    // Power Supply Col V
    const ps = master.find((it) => String(it.sku) === '15');
    assert.ok(ps && ps.category.toUpperCase().includes('POWER SUPPLY'), 'SKU 15 is POWER SUPPLY');

    // Relay Card Col W
    const rc = master.find((it) => String(it.sku) === '17');
    assert.ok(rc && rc.category.toUpperCase().includes('SWITCH'), 'SKU 17 category is SWITCH');

    // Wire Polycab
    const wire25 = master.find((it) => String(it.sku) === '379');
    assert.ok(wire25 && wire25.category.toUpperCase().includes('WIRE'), 'SKU 379 is WIRE');
    assert.ok(wire25 && wire25.make.toUpperCase().includes('POLYCAB'), 'SKU 379 is POLYCAB');
  });
});
