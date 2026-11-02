import { Injectable, Logger } from '@nestjs/common';
import { PrismaService } from '../../core/database/prisma.service';
import { CalculationResult } from './calculation-engine.service';

export interface GeneratedBOMItem {
  itemNumber: number;
  itemCategory: string;
  componentName: string;
  specification?: string;
  manufacturer: string;
  sku: string;
  productId?: string;
  quantity: number;
  unit: string;
  unitPrice: number; // Customer-facing Selling / List Price
  totalPrice: number; // quantity * unitPrice
  internalPurchasePrice?: number; // Confidential dealer / purchase price
  matchStatus: 'MATCHED' | 'NOT_FOUND' | 'AMBIGUOUS_MATCH' | 'REQUIRES_REVIEW';
  ruleApplied: string;
  availableStock: number;
  reservedStock: number;
  shortageQuantity: number;
}

export interface GeneratedBOM {
  bomVersion: string;
  generatedAt: Date;
  items: GeneratedBOMItem[];
  summary: {
    totalItemsCount: number;
    matchedItemsCount: number;
    unmatchedItemsCount: number;
    totalMaterialCost: number; // Based on unitPrice
    internalMaterialCost: number; // Based on internalPurchasePrice
    labourCost: number;
    overheadCost: number;
    marginPercent: number;
    recommendedQuotationPrice: number;
    hasShortage: boolean;
    totalShortageUnits: number;
  };
}

@Injectable()
export class BomGeneratorService {
  private readonly logger = new Logger(BomGeneratorService.name);

  constructor(private readonly prisma: PrismaService) {}

  /**
   * Automatically generate the Bill of Materials by matching calculated requirements
   * against the authoritative Material Master (Product table).
   */
  async generateBOM(calc: CalculationResult, customMarginPercent = 15, customOverhead = 5000): Promise<GeneratedBOM> {
    const p = calc.electricalParameters;
    const w = calc.wiringAndTerminals;
    const acc = calc.panelAccessories;
    const cfg = calc.configuration;

    const requirements: Array<{
      category: string;
      componentName: string;
      make: string;
      targetRule: string;
      quantity: number;
      unit: string;
      filterFn: (prod: any) => boolean;
      exactSku?: string;
    }> = [];

    // 1. Controller
    let ctrlTargetDesc = '';
    const isDomestic = (cfg.panelCategory || '').toUpperCase().includes('DOMESTIC');
    const isThermal = (cfg.thermalProtection || '').toUpperCase() === 'YES' || (cfg.humidityProtection || '').toUpperCase() === 'YES';
    if (p.controllerType === 'DLC') {
      ctrlTargetDesc = isThermal ? 'Thermal' : 'Regular';
    } else {
      const hp = cfg.pumpHp;
      const pumps = cfg.pumpQty || 1;
      if (pumps === 1) {
        ctrlTargetDesc = hp <= 3 ? 'HMI FOR LESS THAN 3 HP SVFD' : 'HMI FOR GRETER THAN 3 HP SVFD';
      } else {
        if (hp <= 10) ctrlTargetDesc = 'HMI FOR LESS THAN 10 HP MVFD';
        else if (hp <= 25) ctrlTargetDesc = 'HMI FOR GRETER THAN 10 HP MVFD';
        else ctrlTargetDesc = 'HMI FOR GRETER THAN 25 HP MVFD';
      }
    }

    requirements.push({
      category: 'CONTROLLER',
      componentName: `SAARK ${p.controllerType} Controller (${ctrlTargetDesc})`,
      make: 'SAARK',
      targetRule: `Controller ${p.controllerType} - ${ctrlTargetDesc}`,
      quantity: 1,
      unit: 'Nos',
      filterFn: (prod) => {
        const catMatch = (prod.category?.name || '').toUpperCase().includes('CONTROLLER');
        const makeMatch = (prod.make || '').toUpperCase().includes('SAARK');
        const sub1 = (prod.subCategory1 || '').toUpperCase();
        const sub2 = (prod.subCategory2 || '').toUpperCase();
        return catMatch && makeMatch && sub1.includes(p.controllerType) && (sub2.includes(ctrlTargetDesc.toUpperCase()) || sub2.includes(ctrlTargetDesc.toUpperCase().replace('GRETER', 'GREATER')));
      },
    });

    // 2. Power Supply
    requirements.push({
      category: 'POWER SUPPLY',
      componentName: `${p.controllerType} SMPS Power Supply 24VDC`,
      make: 'SAARK',
      targetRule: `Power Supply for ${p.controllerType}`,
      quantity: 1,
      unit: 'Nos',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const make = (prod.make || '').toUpperCase();
        const sub1 = (prod.subCategory1 || '').toUpperCase();
        return (cat.includes('POWER SUPPLY') || cat.includes('SMPS')) && make.includes('SAARK') && sub1.includes(p.controllerType);
      },
      exactSku: p.controllerType === 'HMI' ? '15' : '16',
    });

    // 3. Relay Card
    if (p.controllerType === 'HMI') {
      requirements.push({
        category: 'SWITCH',
        componentName: 'HMI Manual Protection Relay Card',
        make: 'SAARK',
        targetRule: 'Relay Card HMI Manual Protection',
        quantity: 1,
        unit: 'Nos',
        filterFn: (prod) => {
          const make = (prod.make || '').toUpperCase();
          const sub1 = (prod.subCategory1 || '').toUpperCase();
          const sub2 = (prod.subCategory2 || '').toUpperCase();
          return make.includes('SAARK') && sub1.includes('HMI') && sub2.includes('MANUAL');
        },
        exactSku: '17',
      });
    }

    // 4. Isolator for Multi VFD
    if (p.isolatorMultiVfd === 'REQUIRED') {
      requirements.push({
        category: 'ISOLATOR',
        componentName: 'Multi-VFD Signal Isolator 4-20mA',
        make: 'MULTISPAN',
        targetRule: 'Multi VFD Isolator 4-20mA',
        quantity: 1,
        unit: 'Nos',
        filterFn: (prod) => {
          const cat = (prod.category?.name || '').toUpperCase();
          const make = (prod.make || '').toUpperCase();
          return cat.includes('ISOLATOR') && make.includes('MULTISPAN');
        },
      });
    }

    // 5. VFD Drive (if VFD count > 0)
    if ((cfg.vfdQty || 0) > 0) {
      requirements.push({
        category: 'VFD',
        componentName: `Variable Frequency Drive (VFD) ${cfg.pumpHp} HP ${cfg.pumpPhase || '3PH'}`,
        make: cfg.vfdMake || 'Delta',
        targetRule: `VFD ${cfg.vfdMake} ${cfg.pumpHp} HP`,
        quantity: cfg.vfdQty || 1,
        unit: 'Nos',
        filterFn: (prod) => {
          const cat = (prod.category?.name || '').toUpperCase();
          const make = (prod.make || '').toUpperCase();
          const sub4Hp = parseFloat((prod.subCategory4 || prod.capacity || '').replace(/[^\d.]/g, ''));
          return cat === 'VFD' && make.includes((cfg.vfdMake || 'DELTA').toUpperCase().substring(0, 4)) && sub4Hp === cfg.pumpHp;
        },
      });
    }

    // 6. Main Incomer MCCB / Switch
    if (p.mainIncomerType.includes('MCCB')) {
      const is4P = p.mainIncomerType.includes('FOUR');
      requirements.push({
        category: 'MCCB',
        componentName: `Main Incomer ${p.mainIncomerType} (${p.totalCurrent}A Rating, 25kA)`,
        make: cfg.switchgearMake || 'Schneider',
        targetRule: `MCCB ${is4P ? '4P' : '3P'} 25kA >= ${p.totalCurrent}A`,
        quantity: 1,
        unit: 'Nos',
        filterFn: (prod) => {
          const cat = (prod.category?.name || '').toUpperCase();
          const make = (prod.make || '').toUpperCase();
          const sub1 = (prod.subCategory1 || '').toUpperCase();
          const ratingStr = (prod.subCategory3 || prod.capacity || '').replace(/[^\d.]/g, '');
          const rating = parseFloat(ratingStr) || 0;
          return cat.includes('MCCB') && make.includes((cfg.switchgearMake || 'SCHNEIDER').toUpperCase()) && sub1.includes(is4P ? '4P' : '3P') && rating >= p.totalCurrent;
        },
      });

      // Spreader
      if (p.spreader !== 'NOT REQ') {
        requirements.push({
          category: 'MCCB SPREADER',
          componentName: `MCCB Spreader Busbar Connector (${is4P ? '4P' : '3P'})`,
          make: cfg.switchgearMake || 'Schneider',
          targetRule: `MCCB Spreader ${is4P ? '4P' : '3P'}`,
          quantity: 1,
          unit: 'Nos',
          filterFn: (prod) => {
            const sub1 = (prod.subCategory1 || '').toUpperCase();
            const sub2 = (prod.subCategory2 || '').toUpperCase();
            return sub1.includes('SPREADER') && sub2.includes(is4P ? '4P' : '3P');
          },
          exactSku: '111',
        });
      }
    }

    // 7. Control MCB 1P 6A
    requirements.push({
      category: 'MCB',
      componentName: 'Control Circuit Protection MCB 1-Pole 6A C-Curve',
      make: cfg.switchgearMake || 'Schneider',
      targetRule: 'MCB 1P 6A',
      quantity: 1,
      unit: 'Nos',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const make = (prod.make || '').toUpperCase();
        const sub1 = (prod.subCategory1 || '').toUpperCase();
        const sub4 = (prod.subCategory4 || prod.capacity || '').replace(/[^\d.]/g, '');
        return cat.includes('MCB') && make.includes((cfg.switchgearMake || 'SCHNEIDER').toUpperCase()) && sub1 === '1P' && sub4 === '6';
      },
      exactSku: '132',
    });

    // 8. Contactors
    if (p.contactorQty > 0) {
      if (p.contactorBreakdown.isDol) {
        // DOL Contactor
        const targetRating = p.contactorBreakdown.dolTargetRating || 1.2 * p.individualPumpCurrent;
        requirements.push({
          category: 'CONTACTOR',
          componentName: `AC Contactor DOL (${Math.round(targetRating)}A Rating, 230V Coil)`,
          make: cfg.switchgearMake || 'Schneider',
          targetRule: `Contactor DOL >= ${Math.round(targetRating)}A`,
          quantity: p.contactorQty,
          unit: 'Nos',
          filterFn: (prod) => {
            const cat = (prod.category?.name || '').toUpperCase();
            const make = (prod.make || '').toUpperCase();
            const rating = parseFloat((prod.subCategory3 || prod.capacity || '').replace(/[^\d.]/g, '')) || 0;
            return cat.includes('CONTACTOR') && make.includes((cfg.switchgearMake || 'SCHNEIDER').toUpperCase()) && rating >= targetRating;
          },
        });
      } else {
        // Star-Delta Contactors: Main/Delta + Star
        const sdMainTarget = p.contactorBreakdown.sdMainTargetRating || 0.58 * p.individualPumpCurrent;
        const mainQty = p.contactorBreakdown.sdMainQty || p.contactorQty - (cfg.pumpQty || 1);
        const starQty = p.contactorBreakdown.sdStarQty || (cfg.pumpQty || 1);

        requirements.push({
          category: 'CONTACTOR',
          componentName: `AC Main & Delta Contactors (${Math.round(sdMainTarget)}A Target, NO Aux)`,
          make: cfg.switchgearMake || 'Schneider',
          targetRule: `Contactor Main/Delta >= ${Math.round(sdMainTarget)}A (LC1E 50A)`,
          quantity: mainQty,
          unit: 'Nos',
          filterFn: (prod) => {
            const cat = (prod.category?.name || '').toUpperCase();
            const make = (prod.make || '').toUpperCase();
            const rating = parseFloat((prod.subCategory3 || prod.capacity || '').replace(/[^\d.]/g, '')) || 0;
            return cat.includes('CONTACTOR') && make.includes((cfg.switchgearMake || 'SCHNEIDER').toUpperCase()) && rating >= sdMainTarget;
          },
          exactSku: '223',
        });

        requirements.push({
          category: 'CONTACTOR',
          componentName: `AC Star Contactor (NC Aux / Star Point)`,
          make: cfg.switchgearMake || 'Schneider',
          targetRule: `Contactor Star Rating (LC1E 40A)`,
          quantity: starQty,
          unit: 'Nos',
          filterFn: (prod) => {
            const cat = (prod.category?.name || '').toUpperCase();
            const make = (prod.make || '').toUpperCase();
            const rating = parseFloat((prod.subCategory3 || prod.capacity || '').replace(/[^\d.]/g, '')) || 0;
            return cat.includes('CONTACTOR') && make.includes((cfg.switchgearMake || 'SCHNEIDER').toUpperCase()) && rating < 50 && rating >= 32;
          },
          exactSku: '220',
        });
      }
    }

    // 9. Star-Delta Timer
    if (p.sdTimerQty > 0) {
      requirements.push({
        category: 'TIMER',
        componentName: 'Star-Delta Electronic Timer 30S',
        make: 'MULTISPAN',
        targetRule: 'Timer Multispan 30S',
        quantity: p.sdTimerQty,
        unit: 'Nos',
        filterFn: (prod) => {
          const cat = (prod.category?.name || '').toUpperCase();
          const make = (prod.make || '').toUpperCase();
          return cat.includes('TIMER') && make.includes('MULTISPAN');
        },
        exactSku: '276',
      });
    }

    // 10. CT Coil
    requirements.push({
      category: 'CT COIL',
      componentName: `Current Transformer (CT) Coil 60A / 3-Hole`,
      make: 'SAARK',
      targetRule: 'CT Coil with Wire',
      quantity: acc.ctCoilQty,
      unit: 'Nos',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const make = (prod.make || '').toUpperCase();
        return cat.includes('CT COIL') && make.includes('SAARK');
      },
      exactSku: '20',
    });

    // 11. Input Wires (Red, Yellow, Blue)
    requirements.push({
      category: 'WIRE',
      componentName: `FRLS Copper Input Power Wire ${w.inputWireSqmm} - RED`,
      make: 'POLYCAB',
      targetRule: `Wire ${w.inputWireSqmm} Red`,
      quantity: w.inputWireSplit.red,
      unit: 'Meters',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const color = (prod.subCategory1 || '').toUpperCase();
        const sqmm = parseFloat((prod.subCategory3 || '').replace(/[^\d.]/g, '')) || 0;
        return cat.includes('WIRE') && color.includes('RED') && sqmm === 25;
      },
      exactSku: '359',
    });
    requirements.push({
      category: 'WIRE',
      componentName: `FRLS Copper Input Power Wire ${w.inputWireSqmm} - YELLOW`,
      make: 'POLYCAB',
      targetRule: `Wire ${w.inputWireSqmm} Yellow`,
      quantity: w.inputWireSplit.yellow,
      unit: 'Meters',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const color = (prod.subCategory1 || '').toUpperCase();
        const sqmm = parseFloat((prod.subCategory3 || '').replace(/[^\d.]/g, '')) || 0;
        return cat.includes('WIRE') && color.includes('YELLOW') && sqmm === 25;
      },
      exactSku: '360',
    });
    requirements.push({
      category: 'WIRE',
      componentName: `FRLS Copper Input Power Wire ${w.inputWireSqmm} - BLUE`,
      make: 'POLYCAB',
      targetRule: `Wire ${w.inputWireSqmm} Blue`,
      quantity: w.inputWireSplit.blue,
      unit: 'Meters',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const color = (prod.subCategory1 || '').toUpperCase();
        const sqmm = parseFloat((prod.subCategory3 || '').replace(/[^\d.]/g, '')) || 0;
        return cat.includes('WIRE') && color.includes('BLUE') && sqmm === 25;
      },
      exactSku: '361',
    });

    // 12. Output Wires (Red, Yellow, Blue)
    requirements.push({
      category: 'WIRE',
      componentName: `FRLS Copper Output Power Wire ${w.outputWireSqmm} - RED`,
      make: 'POLYCAB',
      targetRule: `Wire ${w.outputWireSqmm} Red`,
      quantity: w.outputWireSplit.red,
      unit: 'Meters',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const color = (prod.subCategory1 || '').toUpperCase();
        const sqmm = parseFloat((prod.subCategory3 || '').replace(/[^\d.]/g, '')) || 0;
        return cat.includes('WIRE') && color.includes('RED') && sqmm === 6;
      },
      exactSku: '371',
    });
    requirements.push({
      category: 'WIRE',
      componentName: `FRLS Copper Output Power Wire ${w.outputWireSqmm} - YELLOW`,
      make: 'POLYCAB',
      targetRule: `Wire ${w.outputWireSqmm} Yellow`,
      quantity: w.outputWireSplit.yellow,
      unit: 'Meters',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const color = (prod.subCategory1 || '').toUpperCase();
        const sqmm = parseFloat((prod.subCategory3 || '').replace(/[^\d.]/g, '')) || 0;
        return cat.includes('WIRE') && color.includes('YELLOW') && sqmm === 6;
      },
      exactSku: '372',
    });
    requirements.push({
      category: 'WIRE',
      componentName: `FRLS Copper Output Power Wire ${w.outputWireSqmm} - BLUE`,
      make: 'POLYCAB',
      targetRule: `Wire ${w.outputWireSqmm} Blue`,
      quantity: w.outputWireSplit.blue,
      unit: 'Meters',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const color = (prod.subCategory1 || '').toUpperCase();
        const sqmm = parseFloat((prod.subCategory3 || '').replace(/[^\d.]/g, '')) || 0;
        return cat.includes('WIRE') && color.includes('BLUE') && sqmm === 6;
      },
      exactSku: '373',
    });

    // 13. Control Wire 0.5 sqmm Grey
    requirements.push({
      category: 'WIRE',
      componentName: 'FRLS Copper Control Wire 0.5 sqmm - GREY',
      make: 'POLYCAB',
      targetRule: 'Wire 0.5 sqmm Grey',
      quantity: w.controlWireLengthMeter,
      unit: 'Meters',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const color = (prod.subCategory1 || '').toUpperCase();
        const sqmm = parseFloat((prod.subCategory3 || '').replace(/[^\d.]/g, '')) || 0;
        return cat.includes('WIRE') && color.includes('GREY') && sqmm === 0.5;
      },
      exactSku: '387',
    });

    // 14. Terminals (Red, Yellow, Blue, Grey)
    requirements.push({
      category: 'TERMINAL',
      componentName: `Feed Through Terminal CBB - RED`,
      make: 'CONNECTWELL',
      targetRule: 'Terminal CBB Red',
      quantity: w.terminalPwrQtyPerColor,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('TERMINAL') && (prod.subCategory1 || '').toUpperCase().includes('RED'),
      exactSku: '326',
    });
    requirements.push({
      category: 'TERMINAL',
      componentName: `Feed Through Terminal CBB - YELLOW`,
      make: 'CONNECTWELL',
      targetRule: 'Terminal CBB Yellow',
      quantity: w.terminalPwrQtyPerColor,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('TERMINAL') && (prod.subCategory1 || '').toUpperCase().includes('YELLOW'),
      exactSku: '327',
    });
    requirements.push({
      category: 'TERMINAL',
      componentName: `Feed Through Terminal CBB - BLUE`,
      make: 'CONNECTWELL',
      targetRule: 'Terminal CBB Blue',
      quantity: w.terminalPwrQtyPerColor,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('TERMINAL') && (prod.subCategory1 || '').toUpperCase().includes('BLUE'),
      exactSku: '328',
    });
    requirements.push({
      category: 'TERMINAL',
      componentName: `Control Terminal Block CTS 4U - GREY`,
      make: 'CONNECTWELL',
      targetRule: 'Terminal CTS 4U Grey',
      quantity: w.terminalCtrlQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('TERMINAL') && (prod.subCategory1 || '').toUpperCase().includes('GREY'),
      exactSku: '349',
    });

    // 15. Lugs (Single Ring & Twin Pin)
    requirements.push({
      category: 'LUGS',
      componentName: `Copper Lugs ${w.lugsSqmm} sqmm Single Ring`,
      make: 'S',
      targetRule: `Lugs ${w.lugsSqmm} sqmm Single Ring`,
      quantity: w.lugsSingleQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('LUGS') && (prod.subCategory2 || '').toUpperCase().includes('SINGLE'),
      exactSku: '399',
    });
    requirements.push({
      category: 'LUGS',
      componentName: `Copper Lugs ${w.lugsSqmm} sqmm Twin Pin`,
      make: 'S',
      targetRule: `Lugs ${w.lugsSqmm} sqmm Twin Pin`,
      quantity: w.lugsTwinQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('LUGS') && (prod.subCategory2 || '').toUpperCase().includes('TWIN'),
      exactSku: '398',
    });

    // 16. Hardware & Panel Accessories
    requirements.push({
      category: 'ENDLOCK',
      componentName: 'End Lock / Terminal Stopper CA802',
      make: 'CONNECTWELL',
      targetRule: 'End Lock CA802',
      quantity: acc.endLockQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('ENDLOCK'),
      exactSku: '408',
    });

    if (acc.fanQty > 0) {
      requirements.push({
        category: 'FAN',
        componentName: 'Panel Exhaust Fan 4" 230VAC',
        make: 'A',
        targetRule: 'Panel Exhaust Fan 4"',
        quantity: acc.fanQty,
        unit: 'Nos',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('FAN'),
        exactSku: '420',
      });
    }

    if (acc.airFilterQty > 0) {
      requirements.push({
        category: 'AIR FILTER',
        componentName: 'Panel Louver & Air Filter 4"',
        make: 'A',
        targetRule: 'Air Filter Louver 4"',
        quantity: acc.airFilterQty,
        unit: 'Nos',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('AIR FILTER'),
        exactSku: '421',
      });
    }

    requirements.push({
      category: 'DIN RAIL',
      componentName: 'Slotted Aluminium Din Rail 35x7.5mm (1m)',
      make: 'A',
      targetRule: 'Din Rail 35x7.5',
      quantity: acc.dinRailQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('DIN RAIL'),
      exactSku: '423',
    });

    requirements.push({
      category: 'CABLE TRAY',
      componentName: 'Slotted PVC Cable Tray 25x45mm (B-Type)',
      make: 'A',
      targetRule: 'Cable Tray 25x45',
      quantity: 1,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('CABLE TRAY') && (prod.name || '').includes('25X45'),
      exactSku: '425',
    });

    requirements.push({
      category: 'CABLE TRAY',
      componentName: 'Slotted PVC Cable Tray 45x60mm (B-Type)',
      make: 'A',
      targetRule: 'Cable Tray 45x60',
      quantity: acc.cableTrayQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('CABLE TRAY') && (prod.name || '').includes('45X60'),
      exactSku: '426',
    });

    requirements.push({
      category: 'FERRULE',
      componentName: 'Printed Numerical Soft Sleeve Ferrule 3.2mm',
      make: 'PRINT',
      targetRule: 'Ferrule Soft Sleeve',
      quantity: acc.ferruleQty,
      unit: 'Rolls',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('FERRULE'),
      exactSku: '427',
    });

    requirements.push({
      category: 'SWITCH',
      componentName: '3-Way Rotary Selector Switch 22.5mm',
      make: 'TNI',
      targetRule: 'Selector Switch 3-Way',
      quantity: acc.selectorSwitchQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('SWITCH') && (prod.subCategory1 || '').includes('3  WAY'),
      exactSku: '441',
    });

    requirements.push({
      category: 'SWITCH',
      componentName: 'Push Button Contact Element NO',
      make: 'TNI',
      targetRule: 'NO Contact Block',
      quantity: acc.noElementQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('SWITCH') && (prod.subCategory1 || '').includes('NO'),
      exactSku: '442',
    });

    requirements.push({
      category: 'SWITCH',
      componentName: 'Push Button Contact Element NC',
      make: 'TNI',
      targetRule: 'NC Contact Block',
      quantity: acc.ncElementQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('SWITCH') && (prod.subCategory1 || '').includes('NC'),
      exactSku: '443',
    });

    requirements.push({
      category: 'LABEL',
      componentName: 'Anodized Aluminium Legend Indicator Plate 22mm',
      make: 'ALUMINIUM PLATE',
      targetRule: 'Aluminium Plate 22mm',
      quantity: acc.aluminiumIndicatorPlateQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('LABEL'),
      exactSku: '449',
    });

    requirements.push({
      category: 'LOCK',
      componentName: 'Quarter Turn Enclosure Door Lock 20mm',
      make: 'DOOR',
      targetRule: 'Door Lock 20mm',
      quantity: acc.doorLockQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('LOCK') && (prod.name || '').includes('20MM'),
      exactSku: '475',
    });

    requirements.push({
      category: 'KEY',
      componentName: 'Universal Enclosure Door Key',
      make: 'LOCK',
      targetRule: 'Door Key',
      quantity: acc.doorKeyQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('KEY') || (prod.name || '').includes('Door Key'),
      exactSku: '475',
    });

    requirements.push({
      category: 'Z CLAMP',
      componentName: 'Mounting Channel Z-Clamp Brackets',
      make: 'Z CLAMP',
      targetRule: 'Z Clamp',
      quantity: acc.zClampQty,
      unit: 'Pairs',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('Z CLAMP'),
      exactSku: '2345',
    });

    requirements.push({
      category: 'PANEL STICKER',
      componentName: 'SAARK Industrial Safety & Warning Label Set',
      make: 'PANEL GUID STICKER',
      targetRule: 'Panel Guide Sticker',
      quantity: acc.panelGuideStickerQty,
      unit: 'Sets',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('STICKER'),
      exactSku: '2432',
    });

    // Load active products and stock items from database
    const allProducts = await this.prisma.product.findMany({
      where: { status: 'ACTIVE' },
      include: {
        category: true,
        unit: true,
        stockItems: true,
      },
    });

    const generatedItems: GeneratedBOMItem[] = [];
    let itemNumber = 1;
    let totalMaterialCost = 0;
    let internalMaterialCost = 0;
    let totalShortageUnits = 0;
    let hasShortage = false;

    for (const req of requirements) {
      if (req.quantity <= 0) continue;

      let matchedProduct: any = null;

      // 1. Try exact SKU if specified
      if (req.exactSku) {
        matchedProduct = allProducts.find((p) => p.sku === req.exactSku || p.sku === `${req.exactSku}.0`);
      }

      // 2. Try filter function
      if (!matchedProduct) {
        const matches = allProducts.filter(req.filterFn);
        if (matches.length === 1) {
          matchedProduct = matches[0];
        } else if (matches.length > 1) {
          matchedProduct = matches[0]; // Best deterministic candidate
        }
      }

      let matchStatus: 'MATCHED' | 'NOT_FOUND' | 'AMBIGUOUS_MATCH' | 'REQUIRES_REVIEW' = 'NOT_FOUND';
      let physicalStock = 0;
      let reservedStock = 0;
      let unitPrice = 0;
      let internalPrice = 0;
      let sku = req.exactSku || 'NOT_FOUND';
      let specification = req.componentName;
      let productId: string | undefined = undefined;

      if (matchedProduct) {
        matchStatus = 'MATCHED';
        sku = matchedProduct.sku;
        productId = matchedProduct.id;
        specification = matchedProduct.name || req.componentName;
        unitPrice = matchedProduct.sellingPrice || matchedProduct.listPrice || 0;
        internalPrice = matchedProduct.dealerPrice || matchedProduct.purchasePrice || unitPrice * 0.7;

        physicalStock = matchedProduct.currentStock || 0;
        if (Array.isArray(matchedProduct.stockItems)) {
          reservedStock = matchedProduct.stockItems.reduce((acc: number, si: any) => acc + (si.reservedQuantity || 0), 0);
        }
      }

      const availableStock = Math.max(0, physicalStock - reservedStock);
      const shortageQuantity = Math.max(0, req.quantity - availableStock);
      if (shortageQuantity > 0) {
        hasShortage = true;
        totalShortageUnits += shortageQuantity;
      }

      const lineTotal = req.quantity * unitPrice;
      const lineInternal = req.quantity * internalPrice;
      totalMaterialCost += lineTotal;
      internalMaterialCost += lineInternal;

      generatedItems.push({
        itemNumber: itemNumber++,
        itemCategory: req.category,
        componentName: req.componentName,
        specification,
        manufacturer: req.make,
        sku,
        productId,
        quantity: req.quantity,
        unit: req.unit,
        unitPrice,
        totalPrice: lineTotal,
        internalPurchasePrice: internalPrice,
        matchStatus,
        ruleApplied: req.targetRule,
        availableStock,
        reservedStock,
        shortageQuantity,
      });
    }

    const labourCost = calc.laborCost.totalLaborCost;
    const overheadCost = customOverhead;
    const marginPercent = customMarginPercent;
    const baseCost = totalMaterialCost + labourCost + overheadCost;
    const recommendedQuotationPrice = Math.round(baseCost * (1 + marginPercent / 100));

    return {
      bomVersion: `BOM-${Date.now()}`,
      generatedAt: new Date(),
      items: generatedItems,
      summary: {
        totalItemsCount: generatedItems.length,
        matchedItemsCount: generatedItems.filter((i) => i.matchStatus === 'MATCHED').length,
        unmatchedItemsCount: generatedItems.filter((i) => i.matchStatus !== 'MATCHED').length,
        totalMaterialCost,
        internalMaterialCost,
        labourCost,
        overheadCost,
        marginPercent,
        recommendedQuotationPrice,
        hasShortage,
        totalShortageUnits,
      },
    };
  }
}
