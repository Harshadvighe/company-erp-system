const assert = require('node:assert/strict');
const { describe, it } = require('node:test');
const path = require('node:path');
const { CalculationEngineService } = require('../src/modules/panel-manufacturing/calculation-engine.service');
const { BomGeneratorService } = require('../src/modules/panel-manufacturing/bom-generator.service');
const master = require(path.resolve(__dirname, '../../../docs/bom-sheet/material_master.json'));

function createMockPrisma() {
  const products = master.map((it, idx) => ({
    id: `prod-${it.sku}-${idx}`,
    sku: String(it.sku),
    name: it.itemName,
    make: it.make,
    category: { name: it.category },
    subCategory1: it.subCategory1 || '',
    subCategory2: it.subCategory2 || '',
    subCategory3: it.subCategory3 || '',
    subCategory4: it.subCategory4 !== undefined && it.subCategory4 !== null ? String(it.subCategory4) : '',
    subCategory5: it.subCategory5 || '',
    subCategory6: it.subCategory6 || '',
    subCategory7: it.subCategory7 || '',
    subCategory8: it.subCategory8 || '',
    capacity: it.capacity !== undefined && it.capacity !== null ? String(it.capacity) : '',
    dealerPrice: Number(it.dp) || 0,
    sellingPrice: Number(it.dp) || 0,
    purchasePrice: Number(it.dp) || 0,
    currentStock: 10,
    status: 'ACTIVE',
    unit: { name: 'Nos' },
    stockItems: [{ reservedQuantity: 0 }],
  }));

  return {
    product: {
      findMany: async () => products,
    },
  };
}

describe('CalculationEngineService + BomGeneratorService Verification', () => {
  const calcEngine = new CalculationEngineService();

  it('selects SVFD controllers (SKU 1 <=3HP, SKU 2 >3HP) and MVFD controllers (SKU 3 <15HP, SKU 4 >=15HP, SKU 5 >=25HP)', async () => {
    const bomGen = new BomGeneratorService(createMockPrisma());

    const scenarios = [
      { hp: 3, vfdQty: 1, pumpQty: 2, expectedSku: '1' },
      { hp: 5, vfdQty: 1, pumpQty: 2, expectedSku: '2' },
      { hp: 10, vfdQty: 2, pumpQty: 2, expectedSku: '3' },
      { hp: 15, vfdQty: 2, pumpQty: 2, expectedSku: '4' },
      { hp: 25, vfdQty: 2, pumpQty: 2, expectedSku: '5' },
    ];

    for (const s of scenarios) {
      const calc = calcEngine.calculate({
        productType: 'HYPN',
        pumpType: 'Vertical Inline Pump',
        switchgearMake: 'Schneider',
        panelCategory: 'DOMESTIC',
        vfdMake: 'Delta',
        pumpPhase: '3PH',
        pumpHp: s.hp,
        pumpQty: s.pumpQty,
        vfdQty: s.vfdQty,
        starterType: 'Automatic Selector',
      });
      const bom = await bomGen.generateBOM(calc, 15, 5000);
      const ctrl = bom.items.find((it) => it.category === 'CONTROLLER');
      assert.ok(ctrl, `Controller item missing for HP=${s.hp}, VFD=${s.vfdQty}`);
      assert.equal(ctrl.matchStatus, 'MATCHED', `Controller unmatched for HP=${s.hp}`);
      assert.equal(String(ctrl.sku), s.expectedSku, `Expected SKU ${s.expectedSku} for HP=${s.hp}, VFD=${s.vfdQty}, got ${ctrl.sku}`);
      assert.ok(bom.summary.totalMaterialCost > 0, 'Material cost should be positive');
      const expectedQuote = Math.round((bom.summary.totalMaterialCost + bom.summary.labourCost + 5000) * 1.15);
      assert.equal(bom.summary.recommendedQuotationPrice, expectedQuote, 'Quotation formula mismatch');
    }
  });

  it('selects DLC controllers (SKU 9 Regular, SKU 10 Dewatering, SKU 11 Thermal) and explicit controllerSku overrides', async () => {
    const bomGen = new BomGeneratorService(createMockPrisma());

    const dlcRegular = await bomGen.generateBOM(calcEngine.calculate({
      productType: 'HYPN',
      pumpType: 'Vertical Inline Pump',
      pumpHp: 5,
      pumpQty: 2,
      vfdQty: 0,
      thermalProtection: 'NO',
      humidityProtection: 'NO',
    }));
    assert.equal(String(dlcRegular.items.find((it) => it.category === 'CONTROLLER')?.sku), '9');

    const dlcDewater = await bomGen.generateBOM(calcEngine.calculate({
      productType: 'DEWATERING',
      pumpType: 'Dewatering Pump',
      pumpHp: 5,
      pumpQty: 2,
      vfdQty: 0,
    }));
    assert.equal(String(dlcDewater.items.find((it) => it.category === 'CONTROLLER')?.sku), '10');

    const dlcThermal = await bomGen.generateBOM(calcEngine.calculate({
      productType: 'DEWATERING',
      pumpType: 'Dewatering Pump',
      pumpHp: 5,
      pumpQty: 2,
      vfdQty: 0,
      thermalProtection: 'YES',
    }));
    assert.equal(String(dlcThermal.items.find((it) => it.category === 'CONTROLLER')?.sku), '11');

    const explicitStp = await bomGen.generateBOM(calcEngine.calculate({
      productType: 'STP',
      pumpHp: 15,
      pumpQty: 2,
      vfdQty: 1,
      controllerSku: '6',
    }));
    assert.equal(explicitStp.items.find((it) => it.category === 'CONTROLLER')?.sku, '6');

    const explicitForcedDlc = await bomGen.generateBOM(calcEngine.calculate({
      productType: 'HYPN',
      pumpHp: 5,
      pumpQty: 2,
      vfdQty: 1,
      controllerSku: '10',
    }));
    assert.equal(explicitForcedDlc.items.find((it) => it.category === 'CONTROLLER')?.sku, '10');
    assert.equal(explicitForcedDlc.items.some((it) => it.ruleApplied === 'Relay Card HMI Manual Protection'), false);
  });

  it('computes shortage flags accurately when stock is below required BOM quantity', async () => {
    const prisma = createMockPrisma();
    const lowStockBomGen = new BomGeneratorService({
      product: {
        findMany: async () => {
          const all = await prisma.product.findMany();
          return all.map((p) => ({ ...p, currentStock: 0 }));
        },
      },
    });
    const bom = await lowStockBomGen.generateBOM(calcEngine.calculate({
      pumpHp: 5,
      pumpQty: 2,
      vfdQty: 1,
      pumpPhase: '3PH',
    }));
    assert.equal(bom.summary.hasShortage, true);
    assert.ok(bom.summary.totalShortageUnits > 0);
  });
});
