import * as assert from 'assert';
import * as fs from 'fs';
import * as path from 'path';
import { BoosterPumpCalculatorService } from '../src/modules/panel-manufacturing/booster-pump-calculator.service';

async function main() {
  const dummyPrisma: any = {};
  const dummySequence: any = {};
  const dummyCalcEngine: any = {};
  const dummyBomGen: any = {};
  const service = new BoosterPumpCalculatorService(
    dummyPrisma,
    dummySequence,
    dummyCalcEngine,
    dummyBomGen,
  );

  let passed = 0;
  const goldenDir = path.resolve(__dirname, '../../../tests/golden');

  for (let i = 1; i <= 20; i++) {
    const tc = JSON.parse(fs.readFileSync(path.join(goldenDir, `golden_case${i}.json`), 'utf-8'));
    const res = await service.calculate(tc.inputs);

    assert.strictEqual(res.pricing.laborCost, tc.expected.labour, `Case ${i} labour mismatch`);
    assert.strictEqual(res.pricing.totalMaterialCost, tc.expected.materialTotalDP, `Case ${i} materialTotal mismatch`);
    assert.strictEqual(res.pricing.basePanelCost, tc.expected.grandTotalDP, `Case ${i} basePanelCost mismatch`);
    assert.strictEqual(res.pricing.grandTotal, tc.expected.grandTotalDP, `Case ${i} grandTotal mismatch`);

    const lineSum = Math.round(
      res.bom.reduce((sum, item) => {
        const expectedLine = Math.round(item.quantity * item.unitPrice * 100) / 100;
        assert.strictEqual(item.totalPrice, expectedLine, `Case ${i} SKU ${item.sku} line total mismatch`);
        return sum + item.totalPrice;
      }, 0) * 100,
    ) / 100;
    assert.strictEqual(lineSum, res.pricing.totalMaterialCost, `Case ${i} BOM line sum mismatch`);
    passed++;
  }

  // Margin +15% and -5% precision check
  const tc3 = JSON.parse(fs.readFileSync(path.join(goldenDir, 'golden_case3.json'), 'utf-8'));
  const m15 = await service.calculate({ ...tc3.inputs, customer_margin_percent: 15 });
  const expAdj15 = Math.round(((m15.pricing.basePanelCost * 15) / 100) * 100) / 100;
  assert.strictEqual(m15.pricing.customerAdjustmentAmount, expAdj15);
  assert.strictEqual(m15.pricing.grandTotal, Math.round((m15.pricing.basePanelCost + expAdj15) * 100) / 100);

  const mMinus5 = await service.calculate({ ...tc3.inputs, customer_margin_percent: -5 });
  const expAdjMinus5 = Math.round(((mMinus5.pricing.basePanelCost * -5) / 100) * 100) / 100;
  assert.strictEqual(mMinus5.pricing.customerAdjustmentAmount, expAdjMinus5);
  assert.strictEqual(mMinus5.pricing.grandTotal, Math.round((mMinus5.pricing.basePanelCost + expAdjMinus5) * 100) / 100);

  // Controller selection options & overrides
  const ctrlOpts = service.getControllerOptions();
  assert.strictEqual(ctrlOpts.length, 12, `Expected 12 controllers in master, got ${ctrlOpts.length}`);

  const stpCtrl = await service.calculate({ ...tc3.inputs, controller_sku: '6' });
  assert.strictEqual(stpCtrl.derived.controllerSku, '6');
  assert.strictEqual(stpCtrl.derived.controllerType, 'HMI');
  assert.strictEqual(stpCtrl.derived.controllerName, 'HMI CONTROLLER STP');

  const dewatCtrl = await service.calculate({ ...tc3.inputs, num_vfd: 0, controller_sku: '10' });
  assert.strictEqual(dewatCtrl.derived.controllerSku, '10');
  assert.strictEqual(dewatCtrl.derived.controllerType, 'DLC');
  assert.strictEqual(dewatCtrl.derived.controllerName, 'DLC02 DEWATERING');

  // All 12 explicit controller SKUs + SVFD/MVFD boundary thresholds
  for (let skuNum = 1; skuNum <= 12; skuNum++) {
    const r = await service.calculate({ ...tc3.inputs, controller_sku: String(skuNum) });
    assert.strictEqual(r.derived.controllerSku, String(skuNum));
    assert.strictEqual(r.derived.controllerType, skuNum >= 9 ? 'DLC' : 'HMI');
  }
  const svfdLe3 = await service.calculate({ pump_hp: 3, num_pumps: 2, num_vfd: 1, vfd_make: 'Delta' });
  assert.strictEqual(svfdLe3.derived.controllerSku, '1');
  const svfdGt3 = await service.calculate({ pump_hp: 3.5, num_pumps: 2, num_vfd: 1, vfd_make: 'Delta' });
  assert.strictEqual(svfdGt3.derived.controllerSku, '2');
  const mvfdLt15 = await service.calculate({ pump_hp: 10, num_pumps: 2, num_vfd: 2, vfd_make: 'Delta' });
  assert.strictEqual(mvfdLt15.derived.controllerSku, '3');
  const mvfdGe15 = await service.calculate({ pump_hp: 15, num_pumps: 2, num_vfd: 2, vfd_make: 'Delta' });
  assert.strictEqual(mvfdGe15.derived.controllerSku, '4');
  const mvfdGe25 = await service.calculate({ pump_hp: 25, num_pumps: 2, num_vfd: 2, vfd_make: 'Delta' });
  assert.strictEqual(mvfdGe25.derived.controllerSku, '5');

  console.log(`SUCCESS: All ${passed} golden cases + margin adjustments + 12 controller SKUs & thresholds verified cleanly via BoosterPumpCalculatorService.`);
}

main().catch((err) => {
  console.error('FAILED:', err);
  process.exit(1);
});
