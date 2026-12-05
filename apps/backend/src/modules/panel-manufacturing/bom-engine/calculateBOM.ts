/**
 * calculateBOM — Single Authoritative BOM & Labor Calculation Engine
 * 
 * Replicates 100% of the Google Sheet "auto panel BOQ and Price calcul"
 * Source of truth: docs/bom-sheet/AUTO_PRICE_CALCULATOR_4.xlsx & docs/bom-sheet/LOGIC_SPEC.md
 */

// Wire size lookup table based on current (AM4 and AN4)
const WIRE_SIZING_TABLE = [
  { maxCurrent: 22, sqmm: 2.5 },
  { maxCurrent: 30, sqmm: 4.0 },
  { maxCurrent: 44, sqmm: 6.0 },
  { maxCurrent: 55, sqmm: 10.0 },
  { maxCurrent: 70, sqmm: 16.0 },
  { maxCurrent: 95, sqmm: 25.0 },
  { maxCurrent: 120, sqmm: 35.0 },
  { maxCurrent: 150, sqmm: 50.0 },
  { maxCurrent: 185, sqmm: 70.0 },
  { maxCurrent: 230, sqmm: 95.0 },
  { maxCurrent: 270, sqmm: 120.0 },
  { maxCurrent: 310, sqmm: 150.0 },
  { maxCurrent: 360, sqmm: 185.0 },
  { maxCurrent: 430, sqmm: 240.0 },
  { maxCurrent: 500, sqmm: 300.0 },
];

function getWireSize(current) {
  for (const entry of WIRE_SIZING_TABLE) {
    if (current <= entry.maxCurrent) {
      return entry.sqmm;
    }
  }
  return 'Busbar Required';
}

function calculateBOM(inputs: any, master: any[], options: any = {}) {
  const includeMainIncomer = options.includeMainIncomer !== undefined ? !!options.includeMainIncomer : true;
  const debugMode = !!options.debug;
  const debugInfo = { intermediateValues: {}, lookupDecisions: [], warnings: [] };

  // 1. Normalize Inputs
  function getIn(sheetKey, altKeys, defaultVal = '') {
    if (inputs[sheetKey] !== undefined && inputs[sheetKey] !== null) {
      return String(inputs[sheetKey]).trim();
    }
    const keys = Array.isArray(altKeys) ? altKeys : [altKeys];
    for (const k of keys) {
      if (inputs[k] !== undefined && inputs[k] !== null) {
        return String(inputs[k]).trim();
      }
    }
    return defaultVal;
  }

  function getNum(sheetKey, altKeys, defaultVal = 0.0) {
    if (inputs[sheetKey] !== undefined && inputs[sheetKey] !== null && String(inputs[sheetKey]).trim() !== '') {
      const parsed = parseFloat(inputs[sheetKey]);
      return isNaN(parsed) ? defaultVal : parsed;
    }
    const keys = Array.isArray(altKeys) ? altKeys : [altKeys];
    for (const k of keys) {
      if (inputs[k] !== undefined && inputs[k] !== null && String(inputs[k]).trim() !== '') {
        const parsed = parseFloat(inputs[k]);
        return isNaN(parsed) ? defaultVal : parsed;
      }
    }
    return defaultVal;
  }

  const prodType = getIn('A Product type', ['productType', 'product_type'], 'HYPN').toUpperCase();
  const pumpType = getIn('B PUMP TYPE', ['pumpType', 'pump_type', 'pump_model', 'pumpModel'], 'Booster Pump');
  const makeSw = getIn('C SWTICHGARE MAKE', ['switchgearMake', 'switchgear_make'], 'Schneider');
  // D PANEL TYPE (Application: DOMESTIC or INDUSTRIAL)
  let panelType = getIn('D PANEL TYPE', ['panelClass', 'panel_class', 'panelCategory'], '').toUpperCase();
  if (!panelType || (panelType !== 'DOMESTIC' && panelType !== 'INDUSTRIAL')) {
    const rawClass = String(inputs.panel_class || inputs.panelClass || inputs.panelCategory || '').toUpperCase();
    if (rawClass === 'DOMESTIC' || rawClass === 'INDUSTRIAL') {
      panelType = rawClass;
    } else {
      const rawType = String(inputs.panelType || inputs.panel_type || '').toUpperCase();
      if (rawType === 'DOMESTIC' || rawType === 'INDUSTRIAL') {
        panelType = rawType;
      } else {
        panelType = 'DOMESTIC';
      }
    }
  }
  const vfdMake = getIn('E VFD MAKE', ['vfdMake', 'vfd_make'], 'Delta');
  const pumpPhase = getIn('F PUMP TYPE 3PH/1PH', ['pumpPhase', 'phase', 'pump_type_phase'], '3PH').toUpperCase();

  const rawG = ['G Pump Current', 'pumpCurrent', 'pump_current'].reduce((acc, k) => (acc !== undefined && acc !== null ? acc : inputs[k]), undefined);
  const hasG = rawG !== undefined && rawG !== null && String(rawG).trim() !== '';
  const pumpCurrentG = hasG ? parseFloat(rawG) : null;

  const hp = getNum('H Pump HP', ['pumpHp', 'pump_hp'], 20.0);
  const kw = Math.round(hp * 0.7457 * 10) / 10;
  const pumpsJ = getNum('J Number Of Pump', ['numberOfPumps', 'num_pumps', 'pumpQty'], 3.0);
  const starterK = getIn('K Stater Type', ['starterType', 'starter_type'], 'Automatic Selector');
  const vfdL = getNum('L Number of VFD', ['numberOfVfd', 'num_vfd', 'vfdQty'], 3.0);
  const bypassM = getIn('M IF MULTIVFD THEN BYPASS PROVISON NEEDED OR NOT', ['bypassProvision', 'multivfd_bypass'], 'NO').toUpperCase();
  const olrN = getIn('N OLR REQUIRMENT', ['olrRequirement', 'olr_required'], 'NO').toUpperCase();
  const indicatorO = getIn('O INDICTOR NEEDED OR NOT', ['indicatorRequirement', 'indicator_required'], 'NO').toUpperCase();

  // P PANEL TYPE (Enclosure: INDOOR, OUTDOOR, RITAL)
  let enclosureP = getIn('P PANEL TYPE', ['enclosureType', 'indoorOutdoor'], '').toUpperCase();
  if (!enclosureP || (enclosureP !== 'INDOOR' && enclosureP !== 'OUTDOOR' && enclosureP !== 'RITAL')) {
    const rawType = String(inputs.panel_type || inputs.panelType || '').toUpperCase();
    if (rawType === 'INDOOR' || rawType === 'OUTDOOR' || rawType === 'RITAL') {
      enclosureP = rawType;
    } else {
      enclosureP = 'INDOOR';
    }
  }
  const thermalQ = getIn('Q Thermal protection', ['thermalProtection', 'thermal_protection'], 'NO').toUpperCase();
  const humidityR = getIn('R Humidity protection', ['humidityProtection', 'humidity_protection'], 'NO').toUpperCase();
  const wireInAm = getIn('AM Input wire', ['inputWireType', 'input_wire_type'], '5 meter');
  const controllerSkuInput = getIn('controller_sku', ['controllerSku', 'controller_selection', 'controllerSelection'], '').toUpperCase();
  const controllerTypeInput = getIn('controller_type', ['controllerType'], '').toUpperCase();

  const explicitCtrlSku =
    controllerSkuInput && controllerSkuInput !== 'AUTO' ? controllerSkuInput : '';
  const explicitCtrlItem = explicitCtrlSku
    ? master.find((it) => (
        it.category?.trim().toUpperCase() === 'CONTROLLER' &&
        String(it.sku || '').trim().toUpperCase() === explicitCtrlSku
      )) || null
    : null;

  // Row 7 Make & Sizing Constants
  const makes = {
    C7: makeSw,
    AL7: 'MULTISPAN',
    AM7: 'POLYCAB',
    AN7: 'POLYCAB',
    AO7: 'POLYCAB',
    AP7: 'A',
    AR7: 'A',
    AY7: 'A',
    AU7: 'S',
    AV7: 'CONNECTWELL',
    AW7: 'CONNECTWELL',
    AZ7: 'TNI',
    BA7: 'TNI',
    BB7: 'TNI',
    BD7: 'Mrugesh Engravers',
    BE7: 'SAARK',
    BG7: '25',
    AJ7: 'M7',
    AJ9: 'NC',
    Z7: '25KA',
    AG9: '25KA',
    AE7: 'Z TYPE INSULATOR',
  };

  // 2. Quantity Formulas (Row 2)
  const lowerPt = pumpType.toLowerCase();
  const isInlineOrBooster = lowerPt.includes('vertical inline') || lowerPt.includes('horizontal') || lowerPt.includes('booster');

  // Col S: Individual pump current
  const S = hasG ? pumpCurrentG : (isInlineOrBooster ? hp * 1.5 : hp * 2.0);

  // Col T: Total current (= G * L for VFD panels, or G * J for 0-VFD DLC panels, else H * factor * J)
  const T = hasG ? pumpCurrentG * (vfdL > 0 ? vfdL : pumpsJ) : (isInlineOrBooster ? hp * 1.5 * pumpsJ : hp * 2.0 * pumpsJ);

  // Col U: Controller (explicit SKU/type overrides automatic VFD>0 ? HMI : DLC rule)
  let U: 'HMI' | 'DLC';
  if (explicitCtrlItem) {
    const sub1 = String(explicitCtrlItem.subCategory1 || '').trim().toUpperCase();
    const itemName = String(explicitCtrlItem.itemName || '').trim().toUpperCase();
    U = (sub1.includes('DLC') || itemName.includes('DLC')) ? 'DLC' : 'HMI';
  } else if (controllerTypeInput === 'HMI' || controllerTypeInput === 'DLC') {
    U = controllerTypeInput;
  } else {
    U = vfdL > 0 ? 'HMI' : 'DLC';
  }

  // Col V, W, X
  const V = U === 'HMI' ? 'HMI POWER SUPPLY' : 'DLC POWER SUPPLY';
  const W = U === 'HMI' ? 'HMI RELAY CARD' : 'DLC RELAY CARD';
  const X = U === 'HMI' ? 'HMI' : 'DLC';

  // Col Y: Number of VFD
  const Y = Math.round(vfdL);

  // Col Z: Main Incomer Type
  let Z = '';
  if (U === 'DLC') {
    if (T > 63) {
      Z = panelType === 'DOMESTIC' ? 'THREE POLE MCCB' : 'FOUR POLE MCCB';
    } else {
      Z = 'NOT REQUIRED';
    }
  } else {
    if (panelType === 'DOMESTIC') {
      Z = T <= 63 ? 'THREE POLE YELLOW SWITCH' : 'THREE POLE MCCB';
    } else {
      Z = T <= 63 ? 'FOUR POLE YELLOW SWITCH' : 'FOUR POLE MCCB';
    }
  }

  // Col AA: Spreader
  let AA = 'NOT REQ';
  if (Z === 'FOUR POLE MCCB' || Z === 'THREE POLE MCCB') {
    AA = Z;
  }

  // Col AB: Control MCB
  const AB = U;

  // Col AC: Busbar Req
  const AC = T > 100 ? 'YES' : 'NO';
  const AD = null;
  const AE = null;

  // Col AG: Number of MCB/MCCB per pump
  let AG = Math.round(pumpsJ);
  if (U !== 'DLC') {
    AG = vfdL < 2 ? Math.round(pumpsJ + 1) : Math.round(pumpsJ);
  }

  // Col AH: Starter Type
  let AH = starterK.toUpperCase();
  if (AH.includes('AUTOMATIC')) {
    AH = hp > 7.5 ? 'STARDELTA' : 'DOL';
  }

  // Col AJ: Contactors
  let AJ = 0;
  if (U === 'DLC' && AH === 'DOL') {
    AJ = Math.round(pumpsJ);
  } else if (U === 'DLC' && AH === 'STARDELTA') {
    AJ = Math.round(pumpsJ * 3);
  } else if (U === 'HMI' && vfdL > 1 && bypassM === 'NO') {
    AJ = 0;
  } else if (U === 'HMI' && AH === 'DOL') {
    AJ = Math.round(pumpsJ * 2);
  } else if (U === 'HMI' && AH === 'STARDELTA') {
    AJ = Math.round(pumpsJ * 5);
  }

  // Col AI: SD Timer
  const AI = AJ > 0 && AH === 'STARDELTA' ? Math.round(pumpsJ) : 0;

  // Col AK: OLR
  let AK = 0;
  if (AJ > 0 && panelType === 'INDUSTRIAL' && (olrN === 'YES' || olrN.includes('AUTOMATIC'))) {
    AK = Math.round(pumpsJ);
  }

  // Col AL: SPP
  let AL = 0;
  if (AJ > 0 && panelType === 'INDUSTRIAL' && (olrN === 'YES' || olrN.includes('AUTOMATIC'))) {
    AL = 1;
  }

  // Col AM: Input wire length
  const matchLen = wireInAm.match(/([0-9.]+)/);
  const totWireInLen = matchLen ? parseFloat(matchLen[1]) : 0.0;

  // Col AN: Output wire length (meters = pumps * output_wire_multiplier, default 9)
  const outWireMult = getNum('output_wire_multiplier', ['outputWireMultiplier'], 9.0);
  const AN = Math.round(pumpsJ * outWireMult);

  // Col AO: Control wire length (0.5 sqmm)
  const AO = U === 'HMI' ? AJ * 20 : AJ * 13;

  // Col AP: Air Filter
  const AP = vfdL > 1 ? 4 : (vfdL > 0 ? 2 : 0);

  // Col AQ: Door Limit Switch (no SKU in sheet)
  const AQ = U === 'HMI' ? 1 : 0;

  // Col AR: Fan
  const AR = vfdL > 1 ? 2 : (vfdL === 1 ? 1 : 0);

  // Col AS: Tube light (no SKU in sheet)
  const AS = U === 'HMI' ? 1 : 0;

  // Col AU: Lugs for input
  const AU = AJ * 8;

  // Col AV: CTS Power Output
  const AV = AH === 'DOL' ? Math.round(pumpsJ * 3) : (AH === 'STARDELTA' ? Math.round(pumpsJ * 6) : 0);

  // Col AW: Endlock end plate
  const AW = Math.round(2 + pumpsJ * 2 + pumpsJ + 6);

  // Col AX: Cable tray
  const AX = hp > 7.5 ? Math.round(pumpsJ * 2 + 2) : Math.round(3 + pumpsJ);

  // Col AY: Din rail
  const AY = hp > 7.5 ? Math.round(pumpsJ * 2) : Math.round(pumpsJ + 1);

  // Col AZ, BA, BB
  const AZ = Math.round(pumpsJ);
  const BA = Math.round(AZ * 2);
  const BB = Math.round(AZ * 1);

  // Col BC: Indicators
  const is3Ph = pumpPhase.includes('3');
  const BC = indicatorO === 'YES' ? Math.round(pumpsJ + AK + (is3Ph ? 3 : 0)) : 0;

  // Col BD: Aluminium indicator plate
  const BD = Math.round(BC + pumpsJ);

  // Col BE: CT Coil
  const BE = Math.round(pumpsJ);

  // Col BF, BG: Door key & lock
  const BF = 1.0;
  const BG = 2;

  // Col BH: Cascade / Gasket
  const BH = 3.0;

  // Col BI: Ferrule
  const BI = hp > 7.5 ? Math.round(pumpsJ * 3) : Math.max(2, Math.round(pumpsJ * 2));

  // Col BJ, BK
  const BJ = 2.0;
  const BK = 1.0;

  // Col BL: Labour Cost
  const isMccbIncomer = (Z === 'THREE POLE MCCB' || Z === 'FOUR POLE MCCB') ? 1 : 0;
  const isBusbarReq = AC === 'YES' ? 1 : 0;
  const labourPoints = vfdL + isMccbIncomer + isBusbarReq + AJ;
  const BL = Math.round(labourPoints * 400);

  // Row 4 Helpers
  const AG7 = S >= 60 ? 'MCCB' : 'MCB';
  const AM4Sqmm = getWireSize(T);
  const AN4Sqmm = getWireSize(AH === 'STARDELTA' ? S / 2.0 : S);
  const effectivePowerSqmm = AM4Sqmm === 'Busbar Required'
    ? 'Busbar Required'
    : Math.max(6, typeof AM4Sqmm === 'number' ? AM4Sqmm : 6, typeof AN4Sqmm === 'number' ? AN4Sqmm : 6);
  const effectiveOutWireSqmm = AN4Sqmm === 'Busbar Required'
    ? 'Busbar Required'
    : Math.max(6, typeof AN4Sqmm === 'number' ? AN4Sqmm : 6);
  const AV4Ctrl = U === 'HMI' ? Math.round(8 + 2 * pumpsJ) : Math.round(5 + 2 * pumpsJ);
  const BE4 = U === 'HMI' ? '3 POLE' : '2 POLE';

  const quantities = {
    S, T, U, V, W, X, Y, Z, AA, AB, AC, AD, AE,
    AG, AH, AI, AJ, AK, AL, AM: wireInAm, AN, AO, AP,
    AQ, AR, AS, AU, AV, AW, AX, AY, AZ, BA, BB, BC,
    BD, BE, BF, BG, BH, BI, BJ, BK, BL,
  };

  debugInfo.intermediateValues = {
    individualPumpCurrent: S,
    totalCurrent: T,
    controllerType: U,
    incomerType: Z,
    spreaderCell: AA,
    busbarRequired: AC,
    pumpBreakerType: AG7,
    inputWireSqmm: effectivePowerSqmm,
    outputWireSqmm: effectiveOutWireSqmm,
    controlTerminalQty: AV4Ctrl,
    labourPoints,
    labourCost: BL,
  };

  // 3. SKU Resolution (Row 5)
  const skus = {};

  function findFirst(predicate, ruleName) {
    for (const item of master) {
      if (predicate(item)) {
        if (debugMode) {
          debugInfo.lookupDecisions.push({ rule: ruleName, sku: item.sku, name: item.itemName });
        }
        return item;
      }
    }
    if (debugMode) {
      debugInfo.lookupDecisions.push({ rule: ruleName, sku: 'NOT FOUND' });
    }
    return null;
  }

  // U5: Controller (SVFD for single VFD, MVFD for multi VFD, matched against SUB Category Type 3 thresholds)
  let ctrlDesc = '';
  if (U === 'DLC') {
    if (thermalQ !== 'NO' || humidityR !== 'NO') {
      ctrlDesc = 'Thermal';
    } else if (prodType.includes('DEWAT') || lowerPt.includes('dewater')) {
      ctrlDesc = 'Dewatering';
    } else {
      ctrlDesc = 'Regular';
    }
  } else {
    const isSingleVfd = vfdL === 1 || (vfdL === 0 && pumpsJ === 1);
    if (isSingleVfd) {
      ctrlDesc = hp <= 3 ? 'HMI FOR LESS THAN 3 HP SVFD' : 'HMI FOR GRETER THAN 3 HP SVFD';
    } else {
      if (hp < 15) ctrlDesc = 'HMI FOR LESS THAN 10 HP MVFD';
      else if (hp < 25) ctrlDesc = 'HMI FOR GRETER THAN 10 HP MVFD';
      else ctrlDesc = 'HMI FOR GRETER THAN 25 HP MVFD';
    }
  }

  let ctrlItem = explicitCtrlItem;
  if (!ctrlItem) {
    if (explicitCtrlSku) {
      debugInfo.warnings.push(`U5 Controller SKU "${explicitCtrlSku}" not found in master; falling back to automatic selection.`);
    }
    ctrlItem = findFirst((it) => (
      it.category?.trim().toUpperCase() === 'CONTROLLER' &&
      it.make?.trim().toUpperCase() === 'SAARK' &&
      it.subCategory1?.trim().toUpperCase() === U &&
      (it.subCategory2?.trim().toUpperCase() === ctrlDesc.toUpperCase() ||
       it.subCategory2?.trim().toUpperCase() === ctrlDesc.toUpperCase().replace('GRETER', 'GREATER'))
    ), 'U5: Controller');
  } else if (debugMode) {
    debugInfo.lookupDecisions.push({ rule: 'U5: Controller (Manual Selection)', sku: ctrlItem.sku, name: ctrlItem.itemName });
  }
  skus['U'] = ctrlItem ? parseInt(ctrlItem.sku, 10) : 'NOT FOUND';
  (debugInfo.intermediateValues as any).controllerSku = ctrlItem ? String(ctrlItem.sku).trim() : 'NOT FOUND';
  (debugInfo.intermediateValues as any).controllerName = ctrlItem ? String(ctrlItem.itemName || '').trim() : U;

  // V5: Power Supply
  const psItem = findFirst((it) => (
    it.category?.trim().toUpperCase() === 'POWER SUPPLY' &&
    it.make?.trim().toUpperCase() === 'SAARK' &&
    it.subCategory1?.trim().toUpperCase() === U
  ), 'V5: Power Supply');
  skus['V'] = psItem ? parseInt(psItem.sku, 10) : 'NOT FOUND';

  // W5: Relay Card
  if (U === 'HMI') {
    const rcItem = findFirst((it) => (
      it.category?.trim().toUpperCase() === 'SWITCH' &&
      it.make?.trim().toUpperCase() === 'SAARK' &&
      it.subCategory1?.trim().toUpperCase() === 'HMI' &&
      it.subCategory2?.trim().toUpperCase() === 'MANUAL'
    ), 'W5: Relay Card');
    skus['W'] = rcItem ? parseInt(rcItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['W'] = 'NOT REQUIRED';
  }

  // X5: Isolator for Multi VFD
  if (U === 'HMI' && vfdL > 1) {
    const isoItem = findFirst((it) => (
      it.category?.trim().toUpperCase() === 'ISOLATOR' &&
      it.make?.trim().toUpperCase() === 'MULTISPAN' &&
      it.subCategory1?.trim().toUpperCase() === '4-20MA'
    ), 'X5: Isolator');
    skus['X'] = isoItem ? isoItem.sku : 'NOT FOUND';
  } else {
    skus['X'] = 'NOT REQUIRED';
  }

  // Y5: VFD
  if (vfdL < 1) {
    skus['Y'] = 'NOT REQUIRED';
  } else {
    const reqVfdMake = vfdMake.trim().toUpperCase();
    const matchVfdMake = (rawMake: string) => {
      const m = (rawMake || '').trim().toUpperCase();
      if (!m) return false;
      if (m === reqVfdMake) return true;
      if (reqVfdMake.includes('SCHNEIDER') && (m.includes('SCHNEIDER') || m.includes('SCHINEDER'))) return true;
      if (reqVfdMake.includes('CG') && m.includes('EMOTRON')) return true;
      if (reqVfdMake.includes('EMOTRON') && m.includes('EMOTRON')) return true;
      if (reqVfdMake.includes('DELTA') && m.includes('DELTA')) return true;
      if (reqVfdMake.includes('DANFOSS') && m.includes('DANFOSS')) return true;
      return false;
    };
    const vfdItem = findFirst((it) => {
      if (it.category?.trim().toUpperCase() !== 'VFD') return false;
      if (!matchVfdMake(it.make)) return false;
      const itemHp = parseFloat(String(it.subCategory4 || it.capacity || '').replace(/[^0-9.]/g, ''));
      if (itemHp !== hp) return false;
      const duty = (it.subCategory8 || '').trim().toUpperCase();
      const nameU = (it.itemName || '').toUpperCase();
      return (!duty || duty === 'ND') && nameU.includes('415V') && !nameU.includes('NON DETACHABLE');
    }, 'Y5: VFD (415V)') || findFirst((it) => {
      if (it.category?.trim().toUpperCase() !== 'VFD') return false;
      if (!matchVfdMake(it.make)) return false;
      const itemHp = parseFloat(String(it.subCategory4 || it.capacity || '').replace(/[^0-9.]/g, ''));
      if (itemHp !== hp) return false;
      const duty = (it.subCategory8 || '').trim().toUpperCase();
      return !duty || duty === 'ND';
    }, 'Y5: VFD') || findFirst((it) => {
      if (it.category?.trim().toUpperCase() !== 'VFD') return false;
      if (!matchVfdMake(it.make)) return false;
      const itemHp = parseFloat(String(it.subCategory4 || it.capacity || '').replace(/[^0-9.]/g, ''));
      return itemHp === hp;
    }, 'Y5: VFD (fallback)');
    skus['Y'] = vfdItem ? parseInt(vfdItem.sku, 10) : 'NOT FOUND';
    if (!vfdItem) {
      debugInfo.warnings.push(`Y5 VFD "${vfdMake}" ${hp}HP not found in master catalog; BOM total excludes VFD cost.`);
    }
  }

  // Z5: Main Incomer (only price MCCB when T > 63A; Yellow Switch <=63A omitted per PDF/Sheet)
  if (!includeMainIncomer || !Z || Z === 'NOT REQUIRED' || Z.includes('YELLOW SWITCH')) {
    skus['Z'] = 'NOT REQUIRED';
  } else if (Z.includes('MCCB')) {
    const poleTag = Z.includes('FOUR') ? 'MCCB 4P' : 'MCCB 3P';
    const swUpper = makeSw.trim().toUpperCase();
    const baseMccb = master
      .filter((it) => (
        it.category?.trim().toUpperCase() === 'MCCB' &&
        (it.make?.trim().toUpperCase().includes(swUpper) || it.make?.trim().toUpperCase() === 'SCHNEIDER') &&
        it.subCategory1?.trim().toUpperCase() === poleTag
      ))
      .map((it) => ({
        ...it,
        numRating: typeof it.capacity === 'number' ? it.capacity : (parseFloat(String(it.subCategory3 || '').replace(/[^0-9.]/g, '')) || 0),
      }))
      .filter((it) => it.numRating >= T);
    const preferredKa = baseMccb
      .filter((it) => it.subCategory2?.trim().toUpperCase().includes(makes.Z7))
      .sort((a, b) => a.numRating - b.numRating || (a.dp || 0) - (b.dp || 0));
    const fallbackKa = baseMccb
      .sort((a, b) => a.numRating - b.numRating || (a.dp || 0) - (b.dp || 0));
    const candidates = preferredKa.length > 0 ? preferredKa : fallbackKa;
    skus['Z'] = candidates.length > 0 ? parseInt(candidates[0].sku, 10) : 'NOT FOUND';
    if (candidates.length === 0) {
      debugInfo.warnings.push(`Z5 Main Incomer ${poleTag} >= ${T}A not found in master catalog.`);
    }
  } else {
    skus['Z'] = 'NOT REQUIRED';
  }

  // AA5: Spreader (Only when Main Incomer is MCCB)
  if (AA === 'NOT REQ' || AA === 'NOT REQUIRED' || AA === '') {
    skus['AA'] = 'NOT REQ';
  } else {
    const targetPole = AA.includes('FOUR') ? '4' : '3';
    const sprItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('MCCB') &&
      (it.make?.trim().toUpperCase().includes(makeSw.trim().toUpperCase()) || it.make?.trim().toUpperCase() === 'SCHNEIDER') &&
      it.subCategory1?.trim().toUpperCase().includes('SPREADER') &&
      it.subCategory2?.trim().toUpperCase().includes(targetPole)
    ), 'AA5: Spreader');
    skus['AA'] = sprItem ? parseInt(sprItem.sku, 10) : 'NOT FOUND';
  }

  function switchgearMatches(itemMake: any, targetMake: string): boolean {
    const im = String(itemMake || '').trim().toUpperCase();
    const tm = targetMake.trim().toUpperCase();
    if (!im || !tm) return false;
    if (im === tm) return true;
    if ((tm === 'SIEMENS' || tm === 'SIMENS') && (im === 'SIEMENS' || im === 'SIMENS')) return true;
    return false;
  }

  function findSwitchgearFirst(predicate: (it: any) => boolean, ruleName: string) {
    const exact = findFirst((it) => switchgearMatches(it.make, makeSw) && predicate(it), ruleName);
    if (exact) return exact;
    if (!switchgearMatches('SCHNEIDER', makeSw)) {
      const fb = findFirst((it) => switchgearMatches(it.make, 'SCHNEIDER') && predicate(it), `${ruleName} (Schneider fallback)`);
      if (fb) {
        debugInfo.warnings.push(`${ruleName}: "${makeSw}" not in master, used Schneider SKU ${fb.sku}.`);
        return fb;
      }
    }
    return null;
  }

  function filterSwitchgear(predicate: (it: any) => boolean, ruleName: string) {
    const exact = master.filter((it) => switchgearMatches(it.make, makeSw) && predicate(it));
    if (exact.length > 0) return exact;
    if (!switchgearMatches('SCHNEIDER', makeSw)) {
      const fb = master.filter((it) => switchgearMatches(it.make, 'SCHNEIDER') && predicate(it));
      if (fb.length > 0) {
        debugInfo.warnings.push(`${ruleName}: "${makeSw}" not in master, used Schneider items.`);
        return fb;
      }
    }
    return [];
  }

  // AB5: Control MCB
  if (U === 'HMI') {
    const mcbItem = findSwitchgearFirst((it) => (
      it.category?.trim().toUpperCase() === 'MCB' &&
      it.subCategory1?.trim().toUpperCase() === '1P' &&
      (it.subCategory4?.trim() === '6' || it.capacity === 6 || String(it.capacity) === '6')
    ), 'AB5: Control MCB');
    skus['AB'] = mcbItem ? parseInt(mcbItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AB'] = 'NOT REQUIRED';
  }

  // AD5 & AE5: Busbar Sleeve & Isolator (when AC === 'YES')
  if (AC === 'YES') {
    const sleeves = master.filter((it) => (
      it.category?.trim().toUpperCase() === 'SLEEVE' &&
      it.make?.trim().toUpperCase() === 'BUSBAR'
    ));
    if (sleeves.length > 0) {
      skus['AD'] = sleeves.map((s) => `"${s.sku}":"1"`).join(',');
    } else {
      skus['AD'] = 'NOT REQUIRED';
    }
    const insItem = findFirst((it) => (
      it.category?.trim().toUpperCase() === 'INSULATOR' &&
      it.make?.trim().toUpperCase().includes(makes.AE7)
    ), 'AE5: Busbar Isolator');
    skus['AE'] = insItem ? parseInt(insItem.sku, 10) : 'NOT REQUIRED';
  } else {
    skus['AD'] = 'NOT REQUIRED';
    skus['AE'] = 'NOT REQUIRED';
  }

  // AG5: Individual Pump MCB/MCCB (1.5x MCB sizing per sheet/PDF)
  if (AG7 === 'MCB') {
    const poleReq = is3Ph ? '3P' : '2P';
    const targetR = Math.max(10.0, S * 1.5);
    const mcbPumpItem = findSwitchgearFirst((it) => {
      const isMcb = it.category?.trim().toUpperCase() === 'MCB' &&
        it.subCategory1?.trim().toUpperCase() === poleReq;
      if (!isMcb) return false;
      const numR = typeof it.capacity === 'number' ? it.capacity : (parseFloat(String(it.subCategory4 || '').replace(/[^0-9.]/g, '')) || 0);
      return numR >= targetR;
    }, 'AG5: Individual Pump MCB');
    skus['AG'] = mcbPumpItem ? parseInt(mcbPumpItem.sku, 10) : 'NOT FOUND';
  } else {
    const mccbPumpItem = findSwitchgearFirst((it) => {
      const isMccb = it.category?.trim().toUpperCase() === 'MCCB' &&
        it.subCategory1?.trim().toUpperCase() === 'MCCB 3P' &&
        it.subCategory2?.trim().toUpperCase().includes(makes.AG9);
      if (!isMccb) return false;
      const numR = typeof it.capacity === 'number' ? it.capacity : (parseFloat(String(it.subCategory3 || '').replace(/[^0-9.]/g, '')) || 0);
      return numR >= S;
    }, 'AG5: Individual Pump MCCB');
    skus['AG'] = mccbPumpItem ? parseInt(mccbPumpItem.sku, 10) : 'NOT FOUND';
  }

  // AI5: SD Timer
  if (AI >= 1) {
    const tmItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('TIMER') &&
      it.make?.trim().toUpperCase().includes('MULTISPAN') &&
      it.subCategory1?.trim().toUpperCase().includes('30S')
    ), 'AI5: SD Timer');
    skus['AI'] = tmItem ? parseInt(tmItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AI'] = 'NOT REQUIRED';
  }

  // AJ5: Contactors
  if (AJ === 0) {
    skus['AJ'] = 'NOT REQUIRED';
  } else {
    const coil = 'M7';
    const isDol = AH.includes('DOL');
    const conts = filterSwitchgear((it) => (
      it.category?.trim().toUpperCase() === 'CONTACTOR' &&
      it.subCategory1?.trim().toUpperCase() === coil
    ), 'AJ5: Contactors').map((c) => ({
      ...c,
      numRating: typeof c.capacity === 'number' ? c.capacity : (parseFloat(String(c.subCategory3 || '').replace(/[^0-9.]/g, '')) || 0),
    }));

    if (isDol) {
      const dolTarget = 1.2 * S;
      const auxTarget = makes.AJ9.includes('NO') ? 'NO' : 'NC';
      const validDol = conts.filter((c) => c.numRating >= dolTarget && (c.subCategory6 || '').toUpperCase().includes(auxTarget));
      if (validDol.length > 0) {
        const minRating = Math.min(...validDol.map((c) => c.numRating));
        const chosen = validDol.find((c) => c.numRating === minRating);
        skus['AJ'] = parseInt(chosen.sku, 10);
      } else {
        skus['AJ'] = 'NOT FOUND';
        debugInfo.warnings.push(`AJ5 Contactors NOT FOUND because target current ${dolTarget}A exceeds maximum 95A rating on M7 coil list.`);
      }
    } else {
      const sdMainTarget = 0.58 * S;
      const validMain = conts.filter((c) => c.numRating >= sdMainTarget && (c.subCategory6 || '').toUpperCase().includes('NO'));
      if (validMain.length > 0) {
        const minMainRating = Math.min(...validMain.map((c) => c.numRating));
        const mainChosen = validMain.find((c) => c.numRating === minMainRating);
        const validStar = conts.filter((c) => c.numRating < minMainRating && (c.subCategory6 || '').toUpperCase().includes('NC'));
        let starSku = mainChosen.sku;
        if (validStar.length > 0) {
          const maxStarRating = Math.max(...validStar.map((c) => c.numRating));
          const starChosen = validStar.find((c) => c.numRating === maxStarRating);
          starSku = starChosen.sku;
        }
        skus['AJ'] = `"${mainChosen.sku}":"${AJ - Math.round(pumpsJ)}","${starSku}":"${Math.round(pumpsJ)}"`;
      } else {
        skus['AJ'] = 'NOT FOUND';
      }
    }
  }

  // AK5: OLR
  if (AK > 0) {
    const olrTarget = AH === 'STARDELTA' ? S * 0.5 : S;
    const olrCandidates = filterSwitchgear((it) => (
      it.category?.trim().toUpperCase() === 'OLR'
    ), 'AK5: OLR')
      .map((it) => {
        const minA = parseFloat(String(it.subCategory2 || '').replace(/^\./, '').replace(/[^0-9.]/g, '')) || 0;
        const maxA = parseFloat(String(it.subCategory3 || '').replace(/^\./, '').replace(/[^0-9.]/g, '')) || 0;
        return { ...it, minA, maxA, mid: (minA + maxA) / 2 };
      })
      .filter((it) => olrTarget >= it.minA && olrTarget <= it.maxA)
      .sort((a, b) => Math.abs(a.mid - olrTarget) - Math.abs(b.mid - olrTarget));
    skus['AK'] = olrCandidates.length > 0 ? parseInt(olrCandidates[0].sku, 10) : 'NOT FOUND';
  } else {
    skus['AK'] = 'NOT REQUIRED';
  }

  // AL5: SPP
  if (AL > 0) {
    const sppItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('SPP') &&
      it.make?.trim().toUpperCase().includes(makes.AL7)
    ), 'AL5: SPP');
    skus['AL'] = sppItem ? parseInt(sppItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AL'] = 'NOT REQUIRED';
  }

  // AM5 & AN5: Combined Panel Power Wire (minimum 6 sqmm, 4-core/color R/Y/B/Blk)
  if ((totWireInLen <= 0 && AN <= 0) || effectivePowerSqmm === 'Busbar Required') {
    skus['AM'] = 'NOT REQUIRED';
    skus['AN'] = 'NOT REQUIRED';
  } else {
    const perColorLen = Math.round((4 + pumpsJ * 2 * (outWireMult / 9)) * 100) / 100;
    const wires = master.filter((it) => (
      it.category?.trim().toUpperCase() === 'WIRE' &&
      it.make?.trim().toUpperCase().includes(makes.AM7) &&
      parseFloat(String(it.subCategory3 || '').replace(/[^0-9.]/g, '')) === effectivePowerSqmm
    ));
    const redW = wires.find((it) => it.subCategory1?.trim().toUpperCase().includes('RED'));
    const yelW = wires.find((it) => it.subCategory1?.trim().toUpperCase().includes('YELLOW'));
    const bluW = wires.find((it) => it.subCategory1?.trim().toUpperCase().includes('BLUE'));
    const blkW = wires.find((it) => it.subCategory1?.trim().toUpperCase().includes('BLACK'));

    const redSku = redW ? redW.sku : 'NOT FOUND';
    const yelSku = yelW ? yelW.sku : 'NOT FOUND';
    const bluSku = bluW ? bluW.sku : 'NOT FOUND';
    const blkSku = blkW ? blkW.sku : 'NOT FOUND';

    if (is3Ph) {
      skus['AM'] = `"${redSku}":"${perColorLen}","${yelSku}":"${perColorLen}","${bluSku}":"${perColorLen}","${blkSku}":"${perColorLen}"`;
    } else {
      skus['AM'] = `"${redSku}":"${perColorLen}","${blkSku}":"${perColorLen}"`;
    }
    skus['AN'] = 'NOT REQUIRED';
  }

  // AO5: Control Wire (0.5 sqmm multi-color split matching panel BOM)
  if (AO >= 1) {
    const ratio = Math.max(0.5, (AJ > 0 ? AJ : 2) / 4);
    const ctrlWires = master.filter((it) => (
      it.category?.trim().toUpperCase() === 'WIRE' &&
      it.make?.trim().toUpperCase().includes(makes.AO7) &&
      parseFloat(String(it.subCategory3 || '').replace(/[^0-9.]/g, '')) === 0.5
    ));
    const findW = (tag: string, fallbackSku: string) => {
      const m = ctrlWires.find((it) => (it.subCategory1 || it.itemName || '').toUpperCase().includes(tag));
      return m ? m.sku : fallbackSku;
    };
    const rLen = Math.round(5 * ratio);
    const yLen = Math.round(5 * ratio);
    const bLen = Math.round(8 * ratio);
    const blkLen = Math.round(8 * ratio);
    const gLen = Math.round(70 * ratio);
    const ygLen = 1;
    skus['AO'] = `"${findW('RED', '430')}":"${rLen}","${findW('YELLOW', '431')}":"${yLen}","${findW('BLUE', '432')}":"${bLen}","${findW('BLACK', '433')}":"${blkLen}","${findW('GREY', '434')}":"${gLen}","${findW('GREEN', '435')}":"${ygLen}"`;
  } else {
    skus['AO'] = 'NOT REQUIRED';
  }

  // AP5: Air Filter
  if (AP > 0) {
    const afItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('AIR FILTER') &&
      it.make?.trim().toUpperCase().includes(makes.AP7)
    ), 'AP5: Air Filter');
    skus['AP'] = afItem ? parseInt(afItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AP'] = 'NOT REQUIRED';
  }

  // AQ5: Door Limit Switch
  if (AQ > 0) {
    const dlItem = findFirst((it) => (
      it.category?.trim().toUpperCase() === 'SWITCH' &&
      (it.subCategory1?.trim().toUpperCase().includes('DOOR LIMIT') || it.itemName?.trim().toUpperCase().includes('DOOR LIMIT'))
    ), 'AQ5: Door Limit Switch');
    skus['AQ'] = dlItem ? parseInt(dlItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AQ'] = 'NOT REQUIRED';
  }

  // AR5: Fan
  if (AR > 0) {
    const fanItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('FAN') &&
      it.make?.trim().toUpperCase().includes(makes.AR7)
    ), 'AR5: Fan');
    skus['AR'] = fanItem ? parseInt(fanItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AR'] = 'NOT REQUIRED';
  }

  // AS5: Tube Light
  if (AS > 0) {
    const tlItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('TUBE')
    ), 'AS5: Tube Light');
    skus['AS'] = tlItem ? parseInt(tlItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AS'] = 'NOT REQUIRED';
  }

  // AT5: Metal Box / Enclosure
  let metalBoxSku = '567';
  if (U === 'DLC') {
    if (prodType.includes('DEWAT') || lowerPt.includes('dewater')) {
      metalBoxSku = '535';
    } else {
      metalBoxSku = pumpsJ <= 2 ? '533' : '536';
    }
  } else if (enclosureP === 'OUTDOOR' || enclosureP === 'RITAL') {
    if (vfdL > 1) metalBoxSku = '620';
    else if (hp >= 25) metalBoxSku = '616';
    else metalBoxSku = '543';
  } else {
    if (vfdL > 1) {
      if (hp >= 25) metalBoxSku = '548';
      else if (hp >= 15) metalBoxSku = '555';
      else metalBoxSku = '558';
    } else {
      if (hp <= 7.5 && pumpsJ <= 2) metalBoxSku = '567';
      else if (hp <= 15) metalBoxSku = '538';
      else if (hp <= 25) metalBoxSku = '541';
      else metalBoxSku = '542';
    }
  }
  skus['AT'] = parseInt(metalBoxSku, 10);

  // AU5: Control End Sleeves (0.5 sqmm) + Power Copper Lugs
  if (AU <= 0) {
    skus['AU'] = 'NOT REQUIRED';
  } else {
    const lugRatio = Math.max(0.5, (AJ > 0 ? AJ : 2) / 4);
    const pwrLugSize = effectivePowerSqmm === 'Busbar Required' ? 35 : effectivePowerSqmm;
    const ctrlS = Math.round(100 * lugRatio);
    const ctrlT = Math.round(50 * lugRatio);
    const pwrPinQty = Math.round(70 * lugRatio);
    const pwrRingQty = Math.round(35 * lugRatio);
    const lugSizeMatches = (it: any) => {
      const cap = typeof it.capacity === 'number' ? it.capacity : parseFloat(String(it.capacity || '').replace(/[^0-9.]/g, ''));
      if (cap === pwrLugSize) return true;
      const upperName = (it.itemName || '').toUpperCase();
      if (upperName.includes(` ${pwrLugSize} SQMM`)) return true;
      return parseFloat(String(it.subCategory3 || '').replace(/[^0-9.]/g, '')) === pwrLugSize;
    };
    const lugsItems = master.filter((it) => (
      it.category?.trim().toUpperCase().includes('LUGS') &&
      it.make?.trim().toUpperCase().includes(makes.AU7) &&
      lugSizeMatches(it)
    ));
    const pinLug = lugsItems.find((it) => (it.itemName || '').toUpperCase().includes('PIN')) ||
      lugsItems.find((it) => (it.subCategory2 || it.subCategory1 || '').toUpperCase().includes('SINGLE'));
    const ringLug = lugsItems.find((it) => (it.itemName || '').toUpperCase().includes('RING')) ||
      lugsItems.find((it) => (it.subCategory2 || it.subCategory1 || '').toUpperCase().includes('TWIN'));
    const pinSku = pinLug ? pinLug.sku : '445';
    const ringSku = ringLug ? ringLug.sku : '446';
    skus['AU'] = `"438":"${ctrlS}","439":"${ctrlT}","${pinSku}":"${pwrPinQty}","${ringSku}":"${pwrRingQty}"`;
  }

  // AV5: Terminals & End Plates
  if (AV <= 0) {
    skus['AV'] = 'NOT REQUIRED';
  } else {
    const modelTag = S <= 41 ? ' 6U' : (S <= 57 ? ' 10U' : (S <= 76 ? ' 16U' : 'CBB'));
    const pwrQty = Math.round(pumpsJ + 1);
    const terms = master.filter((it) => (
      it.category?.trim().toUpperCase() === 'TERMINAL' &&
      it.make?.trim().toUpperCase().includes(makes.AV7) &&
      it.itemName?.trim().toUpperCase().includes(modelTag)
    ));
    const redT = terms.find((it) => (it.subCategory1 || it.itemName || '').trim().toUpperCase().includes('RED'));
    const yelT = terms.find((it) => (it.subCategory1 || it.itemName || '').trim().toUpperCase().includes('YELLOW'));
    const bluT = terms.find((it) => (it.subCategory1 || it.itemName || '').trim().toUpperCase().includes('BLUE'));
    const blkT = terms.find((it) => (it.subCategory1 || it.itemName || '').trim().toUpperCase().includes('BLACK'));
    const ctrlT = findFirst((it) => (
      it.category?.trim().toUpperCase() === 'TERMINAL' &&
      it.make?.trim().toUpperCase().includes(makes.AV7) &&
      it.itemName?.trim().toUpperCase().includes('CTS 4U GREY')
    ), 'AV4: Control Terminal CTS 4U');

    const redSku = redT ? redT.sku : '387';
    const yelSku = yelT ? yelT.sku : '388';
    const bluSku = bluT ? bluT.sku : '389';
    const blkSku = blkT ? blkT.sku : '390';
    const ctrlSku = ctrlT ? ctrlT.sku : '396';

    skus['AV'] = `"${redSku}":"${pwrQty}","${yelSku}":"${pwrQty}","${bluSku}":"${pwrQty}","${blkSku}":"1","386":"1","${ctrlSku}":"${AV4Ctrl}","398":"5","399":"3"`;
  }

  // AW5: Endlock
  if (AW > 0) {
    const elItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('ENDLOCK') &&
      it.make?.trim().toUpperCase().includes(makes.AW7)
    ), 'AW5: Endlock');
    skus['AW'] = elItem ? parseInt(elItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AW'] = 'NOT REQUIRED';
  }

  // AX5: Cable Tray
  if (AX <= 0) {
    skus['AX'] = 'NOT REQUIRED';
  } else {
    const mainTrayTag = AH === 'STARDELTA' ? '45X60' : '25X60';
    const mainTray = findFirst((it) => it.category?.trim().toUpperCase().includes('CABLE TRAY') && it.subCategory1?.trim().toUpperCase().includes(mainTrayTag), 'AX5: Main Tray');
    const mainSku = mainTray ? mainTray.sku : (AH === 'STARDELTA' ? '476' : '474');
    skus['AX'] = parseInt(mainSku, 10);
  }

  // AY5: Din Rail
  if (AY > 0) {
    const drItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('DIN RAIL') &&
      it.make?.trim().toUpperCase().includes(makes.AY7)
    ), 'AY5: Din Rail');
    skus['AY'] = drItem ? parseInt(drItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AY'] = 'NOT REQUIRED';
  }

  // AZ5: Selector Switch
  if (AZ > 0) {
    const swItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('SWITCH') &&
      it.make?.trim().toUpperCase().includes(makes.AZ7) &&
      it.subCategory1?.trim().toUpperCase().includes('3') &&
      it.subCategory1?.trim().toUpperCase().includes('WAY')
    ), 'AZ5: Selector Switch');
    skus['AZ'] = swItem ? parseInt(swItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['AZ'] = 'NOT REQUIRED';
  }

  // BA5: NO Element
  if (BA > 0) {
    const noItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('SWITCH') &&
      it.make?.trim().toUpperCase().includes(makes.BA7) &&
      it.subCategory1?.trim().toUpperCase() === 'NO'
    ), 'BA5: NO Element');
    skus['BA'] = noItem ? parseInt(noItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['BA'] = 'NOT REQUIRED';
  }

  // BB5: NC Element
  if (BB > 0) {
    const ncItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('SWITCH') &&
      it.make?.trim().toUpperCase().includes(makes.BB7) &&
      it.subCategory1?.trim().toUpperCase() === 'NC'
    ), 'BB5: NC Element');
    skus['BB'] = ncItem ? parseInt(ncItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['BB'] = 'NOT REQUIRED';
  }

  // BC5: Indicator
  if (BC > 0 && indicatorO === 'YES') {
    const inds = master.filter((it) => (
      it.category?.trim().toUpperCase().includes('SWITCH') &&
      it.make?.trim().toUpperCase().includes('TNI') &&
      it.subCategory1?.trim().toUpperCase().includes('INDICATOR')
    ));
    const parts: string[] = [];
    if (is3Ph) {
      const rInd = inds.find((it) => it.itemName?.toUpperCase().includes('RED'));
      const yInd = inds.find((it) => it.itemName?.toUpperCase().includes('YELLOW'));
      const bInd = inds.find((it) => it.itemName?.toUpperCase().includes('BLUE'));
      if (rInd) parts.push(`"${rInd.sku}":"1"`);
      if (yInd) parts.push(`"${yInd.sku}":"1"`);
      if (bInd) parts.push(`"${bInd.sku}":"1"`);
    }
    const gInd = inds.find((it) => it.itemName?.toUpperCase().includes('GREEN'));
    if (gInd && pumpsJ > 0) parts.push(`"${gInd.sku}":"${Math.round(pumpsJ)}"`);
    const aInd = inds.find((it) => it.itemName?.toUpperCase().includes('AMBER'));
    if (aInd && AK > 0) parts.push(`"${aInd.sku}":"${Math.round(AK)}"`);
    skus['BC'] = parts.length > 0 ? parts.join(',') : 'NOT REQUIRED';
  } else {
    skus['BC'] = 'NOT REQUIRED';
  }

  // BD5: Aluminium Plate
  if (BD > 0) {
    const apItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('LABEL') &&
      (it.make?.trim() === '' || it.make?.trim().toUpperCase().includes(makes.BD7.toUpperCase())) &&
      it.subCategory1?.trim().toUpperCase().includes('ALUMINIUM') &&
      it.subCategory1?.trim().toUpperCase().includes('PLATE')
    ), 'BD5: Aluminium Plate');
    skus['BD'] = apItem ? parseInt(apItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['BD'] = 'NOT REQUIRED';
  }

  // BE5: CT Coil
  if (BE > 0) {
    const ctRating = AH === 'STARDELTA' ? '60' : (S < 25 ? '30' : '60');
    const ctItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('CT COIL') &&
      it.make?.trim().toUpperCase().includes(makes.BE7) &&
      it.subCategory2?.trim().toUpperCase().includes(BE4) &&
      it.subCategory3?.trim().toUpperCase().includes(ctRating)
    ), 'BE5: CT Coil');
    skus['BE'] = ctItem ? parseInt(ctItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['BE'] = 'NOT REQUIRED';
  }

  // BF5: Door Key
  const bfItem = findFirst((it) => (
    it.category?.trim().toUpperCase().includes('KEY') &&
    (it.subCategory1?.trim().toUpperCase().includes('LOCK') || it.itemName?.trim().toUpperCase().includes('DOOR'))
  ), 'BF5: Door Key');
  skus['BF'] = bfItem ? parseInt(bfItem.sku, 10) : 529;

  // BG5: Door Lock
  const bgItem = findFirst((it) => (
    it.category?.trim().toUpperCase().includes('LOCK') &&
    it.subCategory1?.trim().toUpperCase().includes('DOOR') &&
    [makes.BG7, `${makes.BG7}.0`, '20', '20.0'].includes(it.subCategory2?.trim())
  ), 'BG5: Door Lock');
  skus['BG'] = bgItem ? parseInt(bgItem.sku, 10) : 528;

  // BH5: Gasket / Cascade
  if (BH > 0) {
    const bhItem = findFirst((it) => it.category?.trim().toUpperCase().includes('GASKET'), 'BH5: Gasket');
    skus['BH'] = bhItem ? parseInt(bhItem.sku, 10) : 532;
  } else {
    skus['BH'] = 'NOT REQUIRED';
  }

  // BI5: Ferrule
  if (BI > 0) {
    const ferItem = findFirst((it) => (
      it.category?.trim().toUpperCase().includes('FERRULE') &&
      it.subCategory1?.trim().toUpperCase().includes('PRINT')
    ), 'BI5: Ferrule');
    skus['BI'] = ferItem ? parseInt(ferItem.sku, 10) : 'NOT FOUND';
  } else {
    skus['BI'] = 'NOT REQUIRED';
  }

  // BJ5: Z Clamp
  const bjItem = findFirst((it) => it.category?.trim().toUpperCase().includes('Z CLAMP'), 'BJ5: Z Clamp');
  skus['BJ'] = bjItem ? parseInt(bjItem.sku, 10) : 530;

  // BK5: Sticker
  const bkItem = findFirst((it) => it.category?.toLowerCase().includes('sticker') && it.itemName?.toLowerCase().includes('guid'), 'BK5: Sticker');
  skus['BK'] = bkItem ? parseInt(bkItem.sku, 10) : 531;

  // BL5: Panel Hardware & Assembly Consumables
  const tieQty = Math.max(10, Math.round(pumpsJ * 10));
  const screwBaseQty = Math.max(2, Math.round(pumpsJ * 2));
  const screwM3Qty = Math.max(15, Math.round(pumpsJ * 15));
  skus['BM'] = `"487":"2","484":"${tieQty}","627":"${screwBaseQty}","628":"${screwM3Qty}","629":"25","630":"2"`;

  // 4. Material List Assembly & Pricing with DP (Col T)
  const masterBySku = new Map();
  for (const it of master) {
    masterBySku.set(String(it.sku).trim(), it);
  }

  const materialList = [];

  function addItem(skuVal, qtyVal, sourceCol) {
    const skuStr = String(skuVal).trim();
    if (skuStr === 'NOT REQUIRED' || skuStr === 'NOT REQ' || skuStr === '') {
      return;
    }
    if (skuStr === 'NOT FOUND') {
      if (sourceCol === 'Y') {
        materialList.push({
          sku: 'NOT FOUND',
          itemName: `VFD ${vfdMake} ${hp}HP (Not in Master)`,
          category: 'VFD',
          specification: `${vfdMake} ${hp}HP`,
          make: vfdMake,
          quantity: parseFloat(qtyVal),
          unitPrice: 0.0,
          totalPrice: 0.0,
          sourceCol,
          ruleApplied: 'Col Y: VFD',
          isSheetItem: true,
        });
      }
      return;
    }

    const masterItem = masterBySku.get(skuStr);
    if (!masterItem) {
      if (debugMode) {
        debugInfo.warnings.push(`SKU ${skuStr} from Col ${sourceCol} not found in material master snapshot.`);
      }
      return;
    }

    const unitPrice = typeof masterItem.dp === 'number' ? masterItem.dp : (parseFloat(masterItem.dp) || 0.0);
    const qty = parseFloat(qtyVal);
    const totalPrice = Math.round(qty * unitPrice * 100) / 100;

    let specification = masterItem.subCategory1 || masterItem.itemName;
    if (sourceCol === 'AM') {
      specification = `Power Wire (${effectivePowerSqmm} sqmm Polycab)`;
    } else if (sourceCol === 'AN') {
      specification = `Pump Output Wire (${AN4Sqmm} Polycab)`;
    }

    materialList.push({
      sku: skuStr,
      itemName: masterItem.itemName,
      category: masterItem.category,
      specification,
      make: masterItem.make,
      quantity: qty,
      unitPrice,
      totalPrice,
      sourceCol,
      ruleApplied: `Col ${sourceCol}`,
      isSheetItem: true,
    });
  }

  for (const [col, skuVal] of Object.entries(skus)) {
    if (typeof skuVal === 'string' && skuVal.includes(':')) {
      const regex = /"([^"]+)":"([^"]+)"/g;
      let m;
      while ((m = regex.exec(skuVal)) !== null) {
        addItem(m[1], parseFloat(m[2]), col);
      }
    } else {
      let qty = 1.0;
      if (col === 'Y') qty = parseFloat(String(Y));
      else if (col === 'AJ') qty = parseFloat(String(AJ));
      else if (col === 'AG') qty = parseFloat(String(AG));
      else if (['U', 'V', 'W', 'Z', 'AA', 'AB', 'AE'].includes(col)) qty = 1.0;
      else {
        const qVal = quantities[col];
        qty = typeof qVal === 'number' ? qVal : (parseFloat(qVal) || 1.0);
      }
      addItem(skuVal, qty, col);
    }
  }

  // Fallback placeholder only if Main Incomer could not be resolved in master
  if (includeMainIncomer && Z && Z !== 'NOT REQUIRED' && skus['Z'] === 'NOT FOUND') {
    materialList.unshift({
      sku: 'APP-INCOMER',
      itemName: `Main Incomer Breaker (${Z}) [not in master]`,
      category: 'MCCB / SWITCH',
      specification: `${Z} for ${T}A load`,
      make: makeSw,
      quantity: 1.0,
      unitPrice: 0.0,
      totalPrice: 0.0,
      sourceCol: 'Z',
      ruleApplied: 'Fallback Main Incomer',
      isSheetItem: false,
    });
  }

  const materialTotal = Math.round(materialList.reduce((sum, it) => sum + it.totalPrice, 0) * 100) / 100;
  const grandTotal = Math.round((materialTotal + BL) * 100) / 100;

  return {
    quantities,
    skus,
    makes,
    materialList,
    labour: BL,
    materialTotal,
    grandTotal,
    debug: debugInfo,
  };
}

export {
  calculateBOM,
  getWireSize,
  WIRE_SIZING_TABLE,
};

module.exports = {
  calculateBOM,
  getWireSize,
  WIRE_SIZING_TABLE,
};

