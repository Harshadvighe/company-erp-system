import { Injectable, Logger } from '@nestjs/common';

export interface PanelConfigurationInput {
  productType?: string; // HYPN, STP, WTP, DEWATERING
  pumpType?: string; // Vertical Inline Pump, Horizontal Pump, Booster Pump, Dewatering, etc.
  switchgearMake?: string; // Schneider, L&T, SIEMENS
  panelCategory?: string; // DOMESTIC, INDUSTRIAL
  vfdMake?: string; // Delta, Schneider, Danfoss, Fuji, INVT, ABB, Emotron
  pumpPhase?: string; // 3PH, 1PH
  pumpHp: number; // e.g. 50, 7.5, 3
  pumpCurrent?: number; // Optional manual override
  pumpQty?: number; // default 1
  numberOfPumps?: number; // Sheet 2 selector synonym
  starterType?: string; // DOL, STARDELTA, Automatic Selector
  vfdQty?: number; // default 1
  numberOfVfd?: number; // Sheet 2 selector synonym
  bypassProvision?: string; // YES, NO
  olrRequirement?: string; // YES, NO, AUTOMATIC SELECTOR
  indicatorRequirement?: string; // YES, NO
  enclosureType?: string; // INDOOR, OUTDOOR, RITAL
  thermalProtection?: string; // YES, NO
  humidityProtection?: string; // YES, NO
  controllerType?: string; // Optional explicit override: HMI, DLC
  controllerSku?: string; // Optional explicit controller SKU ('1'..'12')
}

export interface CalculationResult {
  version: string;
  success: boolean;
  configuration: PanelConfigurationInput;
  electricalParameters: {
    kiloWatt: number;
    individualPumpCurrent: number;
    totalCurrent: number;
    controllerType: 'HMI' | 'DLC';
    powerSupply: string;
    relayCard: string;
    isolatorMultiVfd: string;
    mainIncomerType: string;
    spreader: string;
    controlMcb: string;
    busbarRequired: 'YES' | 'NO';
    busbarSleeve: number;
    busbarIsolator: string;
    individualPumpMcbOrMccb: 'MCB' | 'MCCB';
    individualPumpRating: number;
    individualPumpBreakerQty: number;
    effectiveStarterType: 'DOL' | 'STARDELTA';
    sdTimerQty: number;
    contactorQty: number;
    contactorBreakdown: {
      isDol: boolean;
      dolTargetRating?: number;
      sdMainTargetRating?: number;
      sdMainQty?: number;
      sdStarQty?: number;
    };
    olrQty: number;
    olrCurrentRating: number;
    sppQty: number;
  };
  wiringAndTerminals: {
    inputWireSqmm: string;
    outputWireSqmm: string;
    inputWireLengthMeter: number;
    outputWireLengthMeter: number;
    controlWireLengthMeter: number;
    inputWireSplit: { red: number; yellow: number; blue: number; black?: number };
    outputWireSplit: { red: number; yellow: number; blue: number; black?: number };
    terminalPwrQtyPerColor: number;
    terminalCtrlQty: number;
    terminalModelTag: string;
    lugsSingleQty: number;
    lugsTwinQty: number;
    lugsSqmm: number;
  };
  panelAccessories: {
    airFilterQty: number;
    doorLimitSwitchQty: number;
    fanQty: number;
    tubelightQty: number;
    panelSizeTag: number;
    endLockQty: number;
    cableTrayQty: number;
    dinRailQty: number;
    selectorSwitchQty: number;
    noElementQty: number;
    ncElementQty: number;
    indicatorQty: number;
    aluminiumIndicatorPlateQty: number;
    ctCoilQty: number;
    doorKeyQty: number;
    doorLockQty: number;
    ferruleQty: number;
    zClampQty: number;
    panelGuideStickerQty: number;
  };
  laborCost: {
    laborPoints: number;
    ratePerPoint: number;
    totalLaborCost: number;
  };
  warnings: string[];
}

@Injectable()
export class CalculationEngineService {
  private readonly logger = new Logger(CalculationEngineService.name);
  public static readonly VERSION = '2026.1-SAARK-AUTO-BOQ';

  /**
   * Deterministically calculate electrical ratings and quantities
   * Reproduces the verified business rules from Sheet 2 (auto panel BOQ and Price calcul)
   */
  calculate(config: PanelConfigurationInput): CalculationResult {
    const warnings: string[] = [];

    // 1. Sanitize and defaults
    const productType = (config.productType || 'HYPN').trim().toUpperCase();
    const pumpType = (config.pumpType || 'Vertical Inline Pump').trim();
    const switchgearMake = (config.switchgearMake || 'Schneider').trim();
    const panelCategory = (config.panelCategory || 'DOMESTIC').trim().toUpperCase();
    const vfdMake = (config.vfdMake || 'Delta').trim();
    const pumpPhase = (config.pumpPhase || '3PH').trim().toUpperCase();
    const pumpHp = Math.max(0.1, Number(config.pumpHp) || 1);
    const pumpQty = Math.max(1, Math.round(Number(config.pumpQty || config.numberOfPumps) || 1));
    const vfdQty = Math.max(0, Math.round(Number(config.vfdQty !== undefined ? config.vfdQty : config.numberOfVfd) || 0));
    const starterTypeInput = (config.starterType || 'Automatic Selector').trim();
    const bypassProvision = (config.bypassProvision || 'NO').trim().toUpperCase();
    const olrRequirement = (config.olrRequirement || 'NO').trim().toUpperCase();
    const indicatorRequirement = (config.indicatorRequirement || 'NO').trim().toUpperCase();
    const enclosureType = (config.enclosureType || 'INDOOR').trim().toUpperCase();
    const thermalProtection = (config.thermalProtection || 'NO').trim().toUpperCase();
    const humidityProtection = (config.humidityProtection || 'NO').trim().toUpperCase();

    // 2. Kilo Watt: I2 = ROUND(H2 * 0.7457, 1)
    const kiloWatt = Math.round(pumpHp * 0.7457 * 10) / 10;

    // 3. Individual Pump Current: S2
    // IF(G2<>"", G2, IF(OR(B2="Vertical Inline Pump", B2="Horizontal Pump", B2="Booster Pump"), H2*1.5, H2*2))
    let individualPumpCurrent: number;
    if (config.pumpCurrent !== undefined && Number(config.pumpCurrent) > 0) {
      individualPumpCurrent = Number(config.pumpCurrent);
    } else {
      const lowerPumpType = pumpType.toLowerCase();
      if (
        lowerPumpType.includes('vertical inline') ||
        lowerPumpType.includes('horizontal') ||
        lowerPumpType.includes('booster')
      ) {
        individualPumpCurrent = pumpHp * 1.5;
      } else {
        individualPumpCurrent = pumpHp * 2.0;
      }
    }

    // 4. Total Current: T2
    // IF(G2<>"", G2*L2, IF(OR(B2="Vertical Inline Pump", B2="Horizontal Pump", B2="Booster Pump"), H2*1.5*J2, H2*2*J2))
    let totalCurrent: number;
    if (config.pumpCurrent !== undefined && Number(config.pumpCurrent) > 0) {
      totalCurrent = vfdQty > 0 ? individualPumpCurrent * vfdQty : individualPumpCurrent * pumpQty;
    } else {
      const lowerPumpType = pumpType.toLowerCase();
      const multiplier =
        lowerPumpType.includes('vertical inline') ||
          lowerPumpType.includes('horizontal') ||
          lowerPumpType.includes('booster')
          ? 1.5
          : 2.0;
      totalCurrent = pumpHp * multiplier * pumpQty;
    }

    // 5. Controller Type: U2 = explicit SKU/type override, else IF(L2>0, "HMI", "DLC")
    const requestedCtrlSku = (config.controllerSku || '').trim();
    const requestedCtrlType = (config.controllerType || '').trim().toUpperCase();
    let controllerType: 'HMI' | 'DLC';
    if (requestedCtrlSku && ['9', '10', '11', '12'].includes(requestedCtrlSku)) {
      controllerType = 'DLC';
    } else if (requestedCtrlSku && ['1', '2', '3', '4', '5', '6', '7', '8'].includes(requestedCtrlSku)) {
      controllerType = 'HMI';
    } else if (requestedCtrlType === 'HMI' || requestedCtrlType === 'DLC') {
      controllerType = requestedCtrlType;
    } else {
      controllerType = vfdQty > 0 ? 'HMI' : 'DLC';
    }

    // 6. Power Supply: V2 = IF(M2>0, "HMI POWER SUPPLY", "DLC POWER SUPPLY")
    const powerSupply = controllerType === 'HMI' ? 'HMI POWER SUPPLY' : 'DLC POWER SUPPLY';

    // 7. Relay Card: W2 = IF(N2>0, "HMI RELAY CARD", "DLC RELAY CARD")
    const relayCard = controllerType === 'HMI' ? 'HMI RELAY CARD' : 'DLC RELAY CARD';

    // 8. Isolator for Multi VFD: X2
    const isolatorMultiVfd = controllerType === 'HMI' && vfdQty > 1 ? 'REQUIRED' : 'NOT REQUIRED';

    // 9. Main Incomer Type: Z2
    // IF(controllerType == "DLC", IF(T2>63, IF(DOMESTIC, "THREE POLE MCCB", "FOUR POLE MCCB"), "NOT REQUIRED"),
    //   IF(DOMESTIC, IF(T2<=63, "THREE POLE YELLOW SWITCH", "THREE POLE MCCB"),
    //     IF(INDUST, IF(T2<=63, "FOUR POLE YELLOW SWITCH", "FOUR POLE MCCB"), "")))
    let mainIncomerType: string;
    const isDomestic = panelCategory.includes('DOMESTIC');
    if (controllerType === 'DLC') {
      if (totalCurrent > 63) {
        mainIncomerType = isDomestic ? 'THREE POLE MCCB' : 'FOUR POLE MCCB';
      } else {
        mainIncomerType = 'NOT REQUIRED';
      }
    } else {
      if (isDomestic) {
        mainIncomerType = totalCurrent <= 63 ? 'THREE POLE YELLOW SWITCH' : 'THREE POLE MCCB';
      } else {
        mainIncomerType = totalCurrent <= 63 ? 'FOUR POLE YELLOW SWITCH' : 'FOUR POLE MCCB';
      }
    }

    // 10. Spreader: AA2
    const spreader =
      mainIncomerType === 'FOUR POLE MCCB' || mainIncomerType === 'THREE POLE MCCB'
        ? mainIncomerType
        : 'NOT REQ';

    // 11. Control MCB: AB2
    const controlMcb = controllerType;

    // 12. Busbar Requirement: AC2 = IF(T2>100, "YES", "NO")
    const busbarRequired: 'YES' | 'NO' = totalCurrent > 100 ? 'YES' : 'NO';

    // 13. Busbar Sleeve: AD2
    let busbarSleeve: number;
    if (controllerType === 'DLC') {
      busbarSleeve = pumpQty;
    } else {
      busbarSleeve = vfdQty < 2 ? pumpQty + 1 : pumpQty;
    }

    // 14. Busbar Isolator: AE2
    const busbarIsolator = busbarRequired === 'YES' ? 'REQUIRED' : 'NOT REQUIRED';

    // 15. Individual Pump MCB or MCCB: AF7 = IF(S2>=60, "MCCB", "MCB")
    const individualPumpMcbOrMccb: 'MCB' | 'MCCB' = individualPumpCurrent >= 60 ? 'MCCB' : 'MCB';
    const individualPumpRating = Math.max(10, individualPumpCurrent);
    const individualPumpBreakerQty =
      controllerType === 'HMI'
        ? vfdQty < 2
          ? pumpQty + 1
          : pumpQty
        : pumpQty;

    // 16. Effective Starter Type: AH2
    let effectiveStarterType: 'DOL' | 'STARDELTA';
    if (starterTypeInput.toLowerCase().includes('automatic selector')) {
      effectiveStarterType = pumpHp > 7.5 ? 'STARDELTA' : 'DOL';
    } else if (starterTypeInput.toUpperCase().includes('STARDELTA') || starterTypeInput.toUpperCase().includes('STAR DELTA')) {
      effectiveStarterType = 'STARDELTA';
    } else {
      effectiveStarterType = 'DOL';
    }

    // 17. Star-Delta Timer: AI2 = IF(AJ2=0, 0, IF(STARDELTA, J2, 0))
    // 18. Contactor Count: AJ2
    let contactorQty = 0;
    const isDol = effectiveStarterType === 'DOL';
    if (controllerType === 'DLC') {
      contactorQty = isDol ? pumpQty * 1 : pumpQty * 3;
    } else {
      if (vfdQty > 1 && bypassProvision === 'NO') {
        contactorQty = 0;
      } else if (isDol) {
        contactorQty = pumpQty * 2;
      } else {
        contactorQty = pumpQty * 5;
      }
    }

    const sdTimerQty = contactorQty > 0 && effectiveStarterType === 'STARDELTA' ? pumpQty : 0;

    // Contactor target sizing
    const dolTargetRating = isDol ? 1.2 * individualPumpCurrent : undefined;
    const sdMainTargetRating = !isDol ? 0.58 * individualPumpCurrent : undefined;
    const sdMainQty = !isDol && contactorQty > 0 ? contactorQty - pumpQty : undefined;
    const sdStarQty = !isDol && contactorQty > 0 ? pumpQty : undefined;

    // 19. OLR Requirement: AK2
    let olrQty = 0;
    if (
      contactorQty > 0 &&
      !isDomestic &&
      (olrRequirement === 'YES' || olrRequirement === 'AUTOMATIC SELECTOR')
    ) {
      olrQty = pumpQty;
    }
    const olrCurrentRating =
      effectiveStarterType === 'DOL' ? individualPumpCurrent : individualPumpCurrent * 0.5;

    // 20. Single Phase Preventer (SPP): AL2
    let sppQty = 0;
    if (
      contactorQty > 0 &&
      !isDomestic &&
      (olrRequirement === 'YES' || olrRequirement === 'AUTOMATIC SELECTOR')
    ) {
      sppQty = 1;
    }

    // 21. Standard Wire Sizing Map
    const resolveWireSqmm = (current: number): string => {
      if (current <= 22) return '2.5 sqmm';
      if (current <= 30) return '4 sqmm';
      if (current <= 44) return '6 sqmm';
      if (current <= 55) return '10 sqmm';
      if (current <= 70) return '16 sqmm';
      if (current <= 95) return '25 sqmm';
      if (current <= 120) return '35 sqmm';
      if (current <= 150) return '50 sqmm';
      if (current <= 185) return '70 sqmm';
      if (current <= 230) return '95 sqmm';
      if (current <= 270) return '120 sqmm';
      if (current <= 310) return '150 sqmm';
      if (current <= 360) return '185 sqmm';
      if (current <= 430) return '240 sqmm';
      if (current <= 500) return '300 sqmm';
      return 'Busbar Required';
    };

    const inputWireSqmm = resolveWireSqmm(totalCurrent);
    const outputWireCurrent =
      effectiveStarterType === 'STARDELTA' ? individualPumpCurrent / 2 : individualPumpCurrent;
    const outputWireSqmm = resolveWireSqmm(outputWireCurrent);

    const is3Ph = pumpPhase.includes('3');
    const inputWireLengthMeter = 5;
    const inputWireSplit = is3Ph
      ? {
        red: Math.round((inputWireLengthMeter / 3) * 100) / 100,
        yellow: Math.round((inputWireLengthMeter / 3) * 100) / 100,
        blue: Math.round((inputWireLengthMeter / 3) * 100) / 100,
      }
      : {
        red: inputWireLengthMeter / 2,
        yellow: 0,
        blue: 0,
        black: inputWireLengthMeter / 2,
      };

    const outputWireLengthMeter = pumpQty * 9;
    const lenPerColor = is3Ph
      ? outputWireLengthMeter / (pumpQty * 3)
      : outputWireLengthMeter / (pumpQty * 2);
    const outputWireSplit = is3Ph
      ? { red: lenPerColor, yellow: lenPerColor, blue: lenPerColor }
      : { red: lenPerColor, yellow: 0, blue: 0, black: lenPerColor };

    const controlWireLengthMeter =
      controllerType === 'HMI' ? contactorQty * 20 : contactorQty * 13;

    // 22. Terminals: AV2
    const pwrTerminalQty = isDol ? pumpQty * 3 : pumpQty * 6;
    const terminalPwrQtyPerColor = is3Ph
      ? Math.round(pwrTerminalQty / 3)
      : Math.round(pwrTerminalQty / 2);
    const terminalCtrlQty = 10;
    const terminalModelTag =
      individualPumpCurrent <= 41
        ? ' 6U'
        : individualPumpCurrent <= 57
          ? ' 10U'
          : individualPumpCurrent <= 76
            ? ' 16U'
            : 'CBB';

    // 23. Lugs: AU & AS
    // Extract numeric sqmm for output lugs
    const sqmmNum = parseFloat(outputWireSqmm.replace(/[^\d.]/g, '')) || 6;
    const totalLugs = Math.round(outputWireLengthMeter * 4.4); // Standard termination points ~40
    const lugsSingleQty = 28;
    const lugsTwinQty = 12;

    // 24. Panel Enclosure Accessories
    const airFilterQty = vfdQty <= 0 ? 0 : vfdQty > 1 ? 4 : 2;
    const doorLimitSwitchQty = controllerType === 'HMI' ? 1 : 0;
    const fanQty = vfdQty <= 0 ? 0 : vfdQty === 1 ? 1 : 2;
    const tubelightQty = controllerType === 'HMI' ? 1 : 0;
    const panelSizeTag = contactorQty * 8;
    const endLockQty = 2 + pumpQty * 2 + pumpQty + 4;
    const cableTrayQty = pumpHp > 7.5 ? pumpQty * 2 : pumpQty;
    const dinRailQty = pumpHp > 7.5 ? pumpQty : pumpQty / 2;
    const selectorSwitchQty = pumpQty;
    const noElementQty = selectorSwitchQty * 2;
    const ncElementQty = selectorSwitchQty * 1;
    const indicatorQty =
      indicatorRequirement === 'YES' ? pumpQty + olrQty + (is3Ph ? 3 : 0) : 0;
    const aluminiumIndicatorPlateQty = indicatorQty + pumpQty;
    const ctCoilQty = pumpQty;
    const doorKeyQty = 1;
    const doorLockQty = controllerType === 'HMI' ? 2 : 2;
    const ferruleQty = pumpHp > 7.5 ? pumpQty * 2 : pumpQty;
    const zClampQty = 2;
    const panelGuideStickerQty = 1;

    // 25. Labor Cost Formula: BL2
    // (L2 + IF(OR(Z2="THREE POLE MCCB", Z2="FOUR POLE MCCB"), 1, 0) + IF(AC2="YES", 1, 0) + AJ2) * 450
    const incomerIsMccb =
      mainIncomerType === 'THREE POLE MCCB' || mainIncomerType === 'FOUR POLE MCCB' ? 1 : 0;
    const busbarIsYes = busbarRequired === 'YES' ? 1 : 0;
    const laborPoints = vfdQty + incomerIsMccb + busbarIsYes + contactorQty;
    const ratePerPoint = 450;
    const totalLaborCost = laborPoints * ratePerPoint;

    if (totalCurrent > 100 && busbarRequired === 'NO') {
      warnings.push('High total load current (>100A) typically requires copper busbar.');
    }
    if (vfdQty > pumpQty) {
      warnings.push('VFD count exceeds pump count; verify engineering requirement.');
    }

    return {
      version: CalculationEngineService.VERSION,
      success: true,
      configuration: config,
      electricalParameters: {
        kiloWatt,
        individualPumpCurrent,
        totalCurrent,
        controllerType,
        powerSupply,
        relayCard,
        isolatorMultiVfd,
        mainIncomerType,
        spreader,
        controlMcb,
        busbarRequired,
        busbarSleeve,
        busbarIsolator,
        individualPumpMcbOrMccb,
        individualPumpRating,
        individualPumpBreakerQty,
        effectiveStarterType,
        sdTimerQty,
        contactorQty,
        contactorBreakdown: {
          isDol,
          dolTargetRating,
          sdMainTargetRating,
          sdMainQty,
          sdStarQty,
        },
        olrQty,
        olrCurrentRating,
        sppQty,
      },
      wiringAndTerminals: {
        inputWireSqmm,
        outputWireSqmm,
        inputWireLengthMeter,
        outputWireLengthMeter,
        controlWireLengthMeter,
        inputWireSplit,
        outputWireSplit,
        terminalPwrQtyPerColor,
        terminalCtrlQty,
        terminalModelTag,
        lugsSingleQty,
        lugsTwinQty,
        lugsSqmm: sqmmNum,
      },
      panelAccessories: {
        airFilterQty,
        doorLimitSwitchQty,
        fanQty,
        tubelightQty,
        panelSizeTag,
        endLockQty,
        cableTrayQty,
        dinRailQty,
        selectorSwitchQty,
        noElementQty,
        ncElementQty,
        indicatorQty,
        aluminiumIndicatorPlateQty,
        ctCoilQty,
        doorKeyQty,
        doorLockQty,
        ferruleQty,
        zClampQty,
        panelGuideStickerQty,
      },
      laborCost: {
        laborPoints,
        ratePerPoint,
        totalLaborCost,
      },
      warnings,
    };
  }
}
