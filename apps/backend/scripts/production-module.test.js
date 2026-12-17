const assert = require('node:assert/strict');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { after, test } = require('node:test');
const { PanelManufacturingService } = require('../src/modules/panel-manufacturing/panel-manufacturing.service');

const originalStoragePath = process.env.STORAGE_LOCAL_BASE_PATH;

after(() => {
  if (originalStoragePath === undefined) {
    delete process.env.STORAGE_LOCAL_BASE_PATH;
  } else {
    process.env.STORAGE_LOCAL_BASE_PATH = originalStoragePath;
  }
});

function createService(t, prisma = {}) {
  const storagePath = fs.mkdtempSync(path.join(os.tmpdir(), 'saark-production-module-'));
  process.env.STORAGE_LOCAL_BASE_PATH = storagePath;
  t.after(() => fs.rmSync(storagePath, { recursive: true, force: true }));

  return new PanelManufacturingService(prisma, {
    nextPanelCode: async () => 'PANEL-TEST-0001',
  });
}

async function createProductionBatch(service, batchNumber) {
  return service.createBatch({
    batchNumber,
    productName: 'Test Control Panel',
    targetQuantity: 1,
  });
}

test('creates a panel specification with calculated BOM cost and final price', async (t) => {
  let createArgs;
  const service = createService(t, {
    panelSpecification: {
      create: async (args) => {
        createArgs = args;
        return { id: 'spec-1', ...args.data };
      },
    },
  });

  const result = await service.create({
    customerId: 'customer-1',
    labourCost: 12000,
    overheadCost: 6000,
    marginPercent: 20,
    bomItems: [
      { componentName: 'Drive', quantity: 2, unitPrice: 32000 },
      { componentName: 'Controller', quantity: 1, unitPrice: 18500 },
    ],
  });

  assert.equal(result.panelCode, 'PANEL-TEST-0001');
  assert.equal(createArgs.data.materialCost, 82500);
  assert.equal(createArgs.data.finalPrice, 120600);
  assert.equal(createArgs.data.bomItems.create.length, 2);
  assert.equal(createArgs.data.bomItems.create[0].totalPrice, 64000);
});

test('persists a production batch and updates its status and materials', async (t) => {
  const service = createService(t);
  const batch = await service.createBatch({
    batchNumber: 'BATCH-TEST-UNIT-001',
    productName: 'Test Control Panel',
    targetQuantity: 4,
    materials: [{ itemNumber: 1, componentName: 'MCCB', received: false }],
  }, 'Test Planner');

  assert.equal(batch.status, 'IN_PROGRESS');
  assert.equal(batch.createdBy, 'Test Planner');
  assert.equal(batch.materials.length, 1);

  const updatedBatch = await service.updateBatchStatus(
    batch.id,
    'QA_HOLD',
    'Test QC',
  );
  assert.equal(updatedBatch.status, 'QA_HOLD');
  assert.equal(updatedBatch.lastEditedBy, 'Test QC');

  const materials = [{ itemNumber: 1, componentName: 'MCCB', received: true }];
  const updatedMaterials = await service.updateBatchMaterials(
    batch.batchNumber,
    materials,
    'Test Storekeeper',
  );
  assert.deepEqual(updatedMaterials.materials, materials);

  const fetchedBatch = await service.getBatchById(batch.id);
  assert.equal(fetchedBatch.status, 'QA_HOLD');
  assert.deepEqual(fetchedBatch.materials, materials);
});

test('returns empty collections instead of seeding fictional production records', async (t) => {
  const service = createService(t);

  assert.deepEqual(await service.getBatches(), []);
  assert.deepEqual(await service.getTestingRecords(), []);
  assert.deepEqual(await service.getDispatchLogs(), []);
  assert.deepEqual(await service.getAssemblyJobs(), []);
});

test('links inspection programming and quality statuses to the saved product record', async (t) => {
  const service = createService(t);
  const batch = await createProductionBatch(
    service,
    'BATCH-TEST-STATUS-001',
  );
  const record = await service.createTestingRecord({
    productId: 'PRD-TEST-STATUS-001',
    batchId: batch.id,
    batchNumber: batch.batchNumber,
    noScratches: false,
    dimensionsFit: true,
    secureComponents: true,
    componentAlignment: true,
    noSolderBridges: true,
    polarityOrientation: true,
    controllerProgramming: 'Incomplete',
    wifiProgramming: 'Complete',
    testedOk: 'No',
    repairStatus: 'Yes',
  }, 'Quality Inspector');

  assert.equal(record.visualInspection, 'Failed');
  assert.equal(record.controllerProgramming, 'Incomplete');
  assert.equal(record.wifiProgramming, 'Complete');
  assert.equal(record.testedOk, 'No');
  assert.equal(record.repairStatus, 'Yes');
  assert.equal(record.productId, 'PRD-TEST-STATUS-001');
  assert.equal(record.batchId, batch.id);
  assert.equal(record.batchNumber, 'BATCH-TEST-STATUS-001');
});

test('requires a real batch and passing inspection/programming before Tested OK', async (t) => {
  const service = createService(t);

  await assert.rejects(
    service.createTestingRecord({
      productId: 'PRD-TEST-NO-BATCH',
      testedOk: 'No',
    }),
    /A production batch is required for inspection/,
  );

  const batch = await createProductionBatch(service, 'BATCH-TEST-GATE-001');
  await assert.rejects(
    service.createTestingRecord({
      productId: 'PRD-TEST-FAILED-GATE',
      batchId: batch.id,
      testedOk: 'Yes',
      noScratches: false,
      dimensionsFit: true,
      secureComponents: true,
      componentAlignment: true,
      noSolderBridges: true,
      polarityOrientation: true,
      controllerProgramming: 'Complete',
      wifiProgramming: 'Complete',
    }),
    /All visual checks and both programming checks must pass/,
  );
  await assert.rejects(
    service.createTestingRecord({
      productId: 'PRD-TEST-INCOMPLETE-PROGRAMMING',
      batchId: batch.id,
      testedOk: 'Yes',
      noScratches: true,
      dimensionsFit: true,
      secureComponents: true,
      componentAlignment: true,
      noSolderBridges: true,
      polarityOrientation: true,
      controllerProgramming: 'Incomplete',
      wifiProgramming: 'Complete',
    }),
    /All visual checks and both programming checks must pass/,
  );

  const defaultRecord = await service.createTestingRecord({
    productId: 'PRD-TEST-DEFAULTS',
    batchId: batch.id,
  });
  assert.equal(defaultRecord.visualInspection, 'Failed');
  assert.equal(defaultRecord.controllerProgramming, 'Incomplete');
  assert.equal(defaultRecord.wifiProgramming, 'Incomplete');
  assert.equal(defaultRecord.testedOk, 'No');
  assert.deepEqual(await service.getTestedOkProducts(), []);
});

test('requires a product ID and updates matching IDs case-insensitively', async (t) => {
  const service = createService(t);
  const batch = await createProductionBatch(service, 'BATCH-CASE-001');

  await assert.rejects(
    service.createTestingRecord({ productId: '   ' }),
    /Product ID is required for inspection/,
  );

  const created = await service.createTestingRecord({
    productId: 'prd-test-case-001',
    batchId: batch.id,
    batchNumber: batch.batchNumber,
  });
  const updated = await service.createTestingRecord({
    productId: 'PRD-TEST-CASE-001',
    batchId: batch.id,
    batchNumber: batch.batchNumber,
    testedOk: 'No',
  });

  assert.equal(created.productId, 'PRD-TEST-CASE-001');
  assert.equal(updated.productId, 'PRD-TEST-CASE-001');
  assert.equal(updated.id, created.id);
  assert.equal((await service.getTestingRecords()).length, 1);
});

test('ready-to-dispatch returns only tested products and dispatch updates the source record', async (t) => {
  const service = createService(t);
  const batch = await createProductionBatch(service, 'BATCH-READY-001');
  const readyRecord = await service.createTestingRecord({
    productId: 'PRD-READY-001',
    batchId: batch.id,
    batchNumber: batch.batchNumber,
    noScratches: true,
    dimensionsFit: true,
    secureComponents: true,
    componentAlignment: true,
    noSolderBridges: true,
    polarityOrientation: true,
    controllerProgramming: 'Complete',
    wifiProgramming: 'Complete',
    testedOk: 'Yes',
  }, 'Quality Inspector');
  await service.createTestingRecord({
    productId: 'PRD-FAILED-001',
    batchId: batch.id,
    batchNumber: batch.batchNumber,
    noScratches: false,
    dimensionsFit: true,
    secureComponents: true,
    componentAlignment: true,
    noSolderBridges: true,
    polarityOrientation: true,
    controllerProgramming: 'Complete',
    wifiProgramming: 'Complete',
    testedOk: 'No',
  }, 'Quality Inspector');
  await service.createTestingRecord({
    productId: 'PRD-PROGRAMMING-INCOMPLETE-001',
    batchId: batch.id,
    batchNumber: batch.batchNumber,
    noScratches: true,
    dimensionsFit: true,
    secureComponents: true,
    componentAlignment: true,
    noSolderBridges: true,
    polarityOrientation: true,
    controllerProgramming: 'Incomplete',
    wifiProgramming: 'Complete',
    testedOk: 'No',
  }, 'Quality Inspector');

  const testingLogPath = path.join(
    process.env.STORAGE_LOCAL_BASE_PATH,
    'production',
    'testing_logs.json',
  );
  const persistedRecords = JSON.parse(fs.readFileSync(testingLogPath, 'utf8'));
  persistedRecords.find(
    (record) => record.productId === 'PRD-FAILED-001',
  ).testedOk = 'Yes';
  persistedRecords.find(
    (record) => record.productId === 'PRD-PROGRAMMING-INCOMPLETE-001',
  ).testedOk = 'Yes';
  fs.writeFileSync(testingLogPath, JSON.stringify(persistedRecords, null, 2));

  assert.deepEqual(
    (await service.getTestedOkProducts()).map((record) => record.productId),
    ['PRD-READY-001'],
  );
  await assert.rejects(
    service.createDispatch({ productId: 'PRD-FAILED-001' }),
    /All visual checks and both programming checks must pass/,
  );
  await assert.rejects(
    service.createDispatch({ productId: 'PRD-PROGRAMMING-INCOMPLETE-001' }),
    /All visual checks and both programming checks must pass/,
  );

  const dispatch = await service.createDispatch({
    productId: 'PRD-READY-001',
    batchNumber: 'BATCH-UNTRUSTED',
    department: 'Panel Department',
  }, 'Dispatch Operator');

  assert.equal(dispatch.productId, readyRecord.productId);
  assert.equal(dispatch.batchNumber, readyRecord.batchNumber);
  assert.equal(dispatch.productName, readyRecord.productName);
  assert.equal(dispatch.dispatchedBy, 'Dispatch Operator');
  assert.equal((await service.getDispatchLogs()).length, 1);
  assert.deepEqual(await service.getTestedOkProducts(), []);

  const updatedRecord = (await service.getTestingRecords()).find(
    (record) => record.productId === 'PRD-READY-001',
  );
  assert.equal(updatedRecord.dispatched, true);
  assert.equal(updatedRecord.dispatchedTo, 'Panel Department');

  const updatedAfterDispatch = await service.createTestingRecord({
    productId: 'PRD-READY-001',
    batchId: batch.id,
    batchNumber: batch.batchNumber,
    noScratches: true,
    dimensionsFit: true,
    secureComponents: true,
    componentAlignment: true,
    noSolderBridges: true,
    polarityOrientation: true,
    controllerProgramming: 'Complete',
    wifiProgramming: 'Complete',
    testedOk: 'Yes',
  }, 'Quality Inspector');
  assert.equal(updatedAfterDispatch.dispatched, true);
  assert.equal(updatedAfterDispatch.dispatchedTo, 'Panel Department');
  assert.deepEqual(await service.getTestedOkProducts(), []);

  await assert.rejects(
    service.createDispatch({ productId: 'PRD-READY-001' }),
    /already been dispatched/,
  );
  await assert.rejects(
    service.createDispatch({ productId: 'PRD-FAILED-001' }),
    /All visual checks and both programming checks must pass/,
  );
  await assert.rejects(
    service.createDispatch({ productId: 'PRD-PROGRAMMING-INCOMPLETE-001' }),
    /All visual checks and both programming checks must pass/,
  );
  assert.equal((await service.getDispatchLogs()).length, 1);
});

test('does not assign fictional people or notes to a new batch', async (t) => {
  const service = createService(t);
  const batch = await service.createBatch({
    batchNumber: 'BATCH-TEST-OPTIONAL-FIELDS',
    productName: 'Test Control Panel',
    targetQuantity: 1,
  });

  assert.equal(batch.assignedPersonnel, '');
  assert.equal(batch.notes, '');
});

test('returns not found for a missing production batch', async (t) => {
  const service = createService(t);

  await assert.rejects(
    service.getBatchById('missing-batch'),
    (error) => error.status === 404,
  );
});
