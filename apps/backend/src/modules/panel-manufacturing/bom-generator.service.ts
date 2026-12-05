import { Injectable, Logger, OnModuleInit } from '@nestjs/common';
import { PrismaService } from '../../core/database/prisma.service';
import { CalculationResult } from './calculation-engine.service';

export interface GeneratedBOMItem {
  itemNumber: number;
  itemCategory: string;
  category?: string;
  componentName: string;
  itemName?: string;
  specification?: string;
  manufacturer: string;
  make?: string;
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
export class BomGeneratorService implements OnModuleInit {
  private readonly logger = new Logger(BomGeneratorService.name);

  // In-memory product cache to eliminate 30-40s remote database roundtrips
  private cachedProducts: any[] | null = null;
  private cacheTimestamp: number = 0;
  private readonly CACHE_TTL_MS = 15 * 60 * 1000; // 15 minutes TTL

  async onModuleInit() {
    this.logger.log('Pre-warming Product Master cache for fast BOM generation...');
    this.getAllProducts().catch((err) => {
      this.logger.warn(`Initial product cache pre-warm failed: ${err.message}`);
    });
  }

  async getAllProducts(forceRefresh = false): Promise<any[]> {
    const isFresh = this.cachedProducts && (Date.now() - this.cacheTimestamp < this.CACHE_TTL_MS);
    if (!forceRefresh && isFresh) {
      return this.cachedProducts!;
    }

    try {
      this.logger.log('Refreshing active products from database...');
      const products = await this.prisma.product.findMany({
        where: { status: 'ACTIVE' },
        include: {
          category: true,
          unit: true,
          stockItems: true,
        },
      });
      this.cachedProducts = products;
      this.cacheTimestamp = Date.now();
      this.logger.log(`Product cache ready with ${products.length} products`);
      return products;
    } catch (err: any) {
      this.logger.error(`Failed to refresh product cache: ${err.message}`);
      if (this.cachedProducts && this.cachedProducts.length > 0) {
        return this.cachedProducts;
      }
      throw err;
    }
  }

  private readonly WIRE_SKU_MAP: Record<number, { RED: string; YELLOW: string; BLUE: string; BLACK: string }> = {
    0.5: { RED: '430', YELLOW: '431', BLUE: '432', BLACK: '433' },
    2.5: { RED: '426', YELLOW: '427', BLUE: '428', BLACK: '429' },
    4.0: { RED: '422', YELLOW: '423', BLUE: '424', BLACK: '425' },
    6.0: { RED: '418', YELLOW: '419', BLUE: '420', BLACK: '421' },
    10.0: { RED: '414', YELLOW: '415', BLUE: '416', BLACK: '417' },
    16.0: { RED: '410', YELLOW: '411', BLUE: '412', BLACK: '413' },
    25.0: { RED: '406', YELLOW: '407', BLUE: '408', BLACK: '409' },
    35.0: { RED: '401', YELLOW: '402', BLUE: '403', BLACK: '404' },
  };

  private readonly LUGS_SKU_MAP: Record<number, { SINGLE: string; TWIN: string }> = {
    0.5: { SINGLE: '438', TWIN: '439' },
    2.5: { SINGLE: '440', TWIN: '441' },
    4.0: { SINGLE: '442', TWIN: '443' },
    6.0: { SINGLE: '446', TWIN: '445' },
    10.0: { SINGLE: '448', TWIN: '447' },
    16.0: { SINGLE: '450', TWIN: '449' },
    25.0: { SINGLE: '452', TWIN: '451' },
    35.0: { SINGLE: '454', TWIN: '453' },
  };

  private getTerminalSkuMap(current: number) {
    if (current <= 41) return { RED: '387', YELLOW: '388', BLUE: '389', tag: '6U' };
    if (current <= 57) return { RED: '381', YELLOW: '382', BLUE: '383', tag: '10U' };
    if (current <= 76) return { RED: '378', YELLOW: '379', BLUE: '380', tag: '16U' };
    return { RED: '373', YELLOW: '374', BLUE: '375', tag: 'CBB' };
  }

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
      const isDewater = (cfg.productType || '').toUpperCase().includes('DEWAT') || (cfg.pumpType || '').toLowerCase().includes('dewater');
      ctrlTargetDesc = isThermal ? 'Thermal' : (isDewater ? 'Dewatering' : 'Regular');
    } else {
      const hp = cfg.pumpHp;
      const vfds = cfg.vfdQty !== undefined ? cfg.vfdQty : (cfg.numberOfVfd ?? 1);
      const pumps = cfg.pumpQty || cfg.numberOfPumps || 1;
      const isSingleVfd = vfds === 1 || (vfds === 0 && pumps === 1);
      if (isSingleVfd) {
        ctrlTargetDesc = hp <= 3 ? 'HMI FOR LESS THAN 3 HP SVFD' : 'HMI FOR GRETER THAN 3 HP SVFD';
      } else {
        if (hp < 15) ctrlTargetDesc = 'HMI FOR LESS THAN 10 HP MVFD';
        else if (hp < 25) ctrlTargetDesc = 'HMI FOR GRETER THAN 10 HP MVFD';
        else ctrlTargetDesc = 'HMI FOR GRETER THAN 25 HP MVFD';
      }
    }

    const requestedCtrlSku = cfg.controllerSku ? String(cfg.controllerSku).trim() : '';
    requirements.push({
      category: 'CONTROLLER',
      componentName: `SAARK ${p.controllerType} Controller (${ctrlTargetDesc})`,
      make: 'SAARK',
      targetRule: requestedCtrlSku
        ? `Controller Explicit SKU ${requestedCtrlSku}`
        : `Controller ${p.controllerType} - ${ctrlTargetDesc}`,
      quantity: 1,
      unit: 'Nos',
      filterFn: (prod) => {
        const catMatch = (prod.category?.name || '').toUpperCase().includes('CONTROLLER');
        const makeMatch = (prod.make || '').toUpperCase().includes('SAARK');
        const sub1 = (prod.subCategory1 || '').toUpperCase();
        const sub2 = (prod.subCategory2 || '').toUpperCase();
        return catMatch && makeMatch && sub1.includes(p.controllerType) && (sub2.includes(ctrlTargetDesc.toUpperCase()) || sub2.includes(ctrlTargetDesc.toUpperCase().replace('GRETER', 'GREATER')));
      },
      exactSku: requestedCtrlSku || undefined,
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
      exactSku: p.controllerType === 'HMI' ? '13' : '14',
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
        exactSku: '15',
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
      if (p.spreader !== 'NOT REQ' && p.spreader !== 'NOT REQUIRED') {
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
          exactSku: is4P ? '111' : '110',
        });
      }
    }

    // 6a. Main Incomer Switch (Yellow Switch when current <= 63A)
    if (p.mainIncomerType.includes('YELLOW SWITCH')) {
      const is4P = p.mainIncomerType.includes('FOUR');
      const ratings = is4P
        ? [
            { r: 16, sku: '521' },
            { r: 25, sku: '522' },
            { r: 32, sku: '523' },
            { r: 40, sku: '524' },
            { r: 63, sku: '519' },
            { r: 100, sku: '520' },
          ]
        : [
            { r: 16, sku: '514' },
            { r: 25, sku: '515' },
            { r: 32, sku: '516' },
            { r: 40, sku: '517' },
            { r: 63, sku: '512' },
            { r: 100, sku: '513' },
          ];
      const matchedSwitch = ratings.find((s) => s.r >= p.totalCurrent) || ratings[ratings.length - 1];
      requirements.push({
        category: 'SWITCH',
        componentName: `Main Incomer ${p.mainIncomerType} (${matchedSwitch.r}A Door Mount)`,
        make: 'Salzer',
        targetRule: `Switch ${is4P ? '4P' : '3P'} >= ${p.totalCurrent}A`,
        quantity: 1,
        unit: 'Nos',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('SWITCH') && (prod.sku === matchedSwitch.sku),
        exactSku: matchedSwitch.sku,
      });
    }

    // 6b. Individual Pump MCB / MCCB Protection (Sheet 2 Col AG)
    const is1P = (cfg.pumpPhase || '').includes('1');
    const pumpBreakerQty = cfg.numberOfVfd !== undefined && cfg.numberOfVfd < 2
      ? (cfg.numberOfPumps || 2) + 1
      : (cfg.numberOfPumps || 2);
    const pumpCurrent = p.individualPumpCurrent || 80;
    const isPumpMccb = pumpCurrent >= 60;
    const isSchneider = (cfg.switchgearMake || 'Schneider').toUpperCase().includes('SCHNEIDER');

    let pumpBreakerSku: string | undefined = undefined;
    let pumpBreakerRating = pumpCurrent;

    if (isPumpMccb) {
      const standardMccbRatings = [63, 80, 100, 125, 160, 200, 250];
      pumpBreakerRating = standardMccbRatings.find((r) => r >= pumpCurrent) || pumpCurrent;
      if (pumpBreakerRating === 80 && isSchneider) pumpBreakerSku = '28';
    } else {
      const standardMcbRatings = [6, 10, 16, 20, 25, 32, 40, 50, 63];
      pumpBreakerRating = standardMcbRatings.find((r) => r >= pumpCurrent) || pumpCurrent;
      if (is1P && pumpBreakerRating === 32 && isSchneider) {
        pumpBreakerSku = '151'; // MCB 2P 32A C-Curve
      }
    }

    const breakerPole = is1P ? '2P' : '3P';
    const breakerType = isPumpMccb ? 'MCCB' : 'MCB';

    requirements.push({
      category: breakerType,
      componentName: `Individual Pump Protection ${breakerType} ${breakerPole} (${pumpBreakerRating}A Rating)`,
      make: cfg.switchgearMake || 'Schneider',
      targetRule: `${breakerType} ${breakerPole} >= ${pumpBreakerRating}A`,
      quantity: pumpBreakerQty,
      unit: 'Nos',
      filterFn: (prod) => {
        const cat = (prod.category?.name || '').toUpperCase();
        const make = (prod.make || '').toUpperCase();
        const sub1 = (prod.subCategory1 || '').toUpperCase();
        const sub3Rating = parseFloat((prod.subCategory3 || prod.capacity || '').replace(/[^\d.]/g, '')) || 0;
        return (
          cat.includes(breakerType) &&
          make.includes((cfg.switchgearMake || 'SCHNEIDER').toUpperCase()) &&
          sub1.includes(breakerPole) &&
          sub3Rating >= pumpBreakerRating
        );
      },
      exactSku: pumpBreakerSku,
    });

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
      exactSku: '133',
    });

    // 8. Contactors
    if (p.contactorQty > 0) {
      if (p.contactorBreakdown.isDol) {
        // DOL Contactor
        const targetRating = p.contactorBreakdown.dolTargetRating || 1.2 * p.individualPumpCurrent;
        const dolRatings = [
          { r: 6, sku: '209' },
          { r: 9, sku: '211' },
          { r: 12, sku: '213' },
          { r: 18, sku: '215' },
          { r: 25, sku: '217' },
          { r: 32, sku: '219' },
          { r: 38, sku: '221' },
          { r: 40, sku: '223' },
          { r: 50, sku: '226' },
          { r: 65, sku: '227' },
          { r: 80, sku: '228' },
          { r: 95, sku: '229' },
        ];
        const matchedContactor = dolRatings.find((c) => c.r >= targetRating) || { r: 95, sku: '229' };
        requirements.push({
          category: 'CONTACTOR',
          componentName: `AC Contactor DOL (${matchedContactor.r}A Rating, 230V Coil)`,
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
          exactSku: (cfg.switchgearMake || 'Schneider').toUpperCase().includes('SCHNEIDER') ? matchedContactor.sku : undefined,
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
          exactSku: '226',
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
          exactSku: '223',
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
        exactSku: '281',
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
      exactSku: '18',
    });

    // 11 & 12. Input & Output Wires (Red, Yellow, Blue, Black)
    const is3Ph = (cfg.pumpPhase || '').includes('3');
    const inSqmm = parseFloat(w.inputWireSqmm.replace(/[^\d.]/g, '')) || 25;
    const outSqmm = parseFloat(w.outputWireSqmm.replace(/[^\d.]/g, '')) || inSqmm;

    const inWireSkus = this.WIRE_SKU_MAP[inSqmm] || this.WIRE_SKU_MAP[25];
    const outWireSkus = this.WIRE_SKU_MAP[outSqmm] || this.WIRE_SKU_MAP[4] || this.WIRE_SKU_MAP[6];

    // Input wire: 5m
    const inLenPerColor = is3Ph ? Math.round((5 / 3) * 100) / 100 : 2.5;
    requirements.push({
      category: 'WIRE',
      componentName: `FRLS Copper Input Power Wire ${inSqmm} sqmm - RED`,
      make: 'POLYCAB',
      targetRule: `Wire ${inSqmm} Red`,
      quantity: inLenPerColor,
      unit: 'Meters',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('WIRE') && prod.sku === inWireSkus.RED,
      exactSku: inWireSkus.RED,
    });
    if (is3Ph) {
      requirements.push({
        category: 'WIRE',
        componentName: `FRLS Copper Input Power Wire ${inSqmm} sqmm - YELLOW`,
        make: 'POLYCAB',
        targetRule: `Wire ${inSqmm} Yellow`,
        quantity: inLenPerColor,
        unit: 'Meters',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('WIRE') && prod.sku === inWireSkus.YELLOW,
        exactSku: inWireSkus.YELLOW,
      });
      requirements.push({
        category: 'WIRE',
        componentName: `FRLS Copper Input Power Wire ${inSqmm} sqmm - BLUE`,
        make: 'POLYCAB',
        targetRule: `Wire ${inSqmm} Blue`,
        quantity: inLenPerColor,
        unit: 'Meters',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('WIRE') && prod.sku === inWireSkus.BLUE,
        exactSku: inWireSkus.BLUE,
      });
    } else {
      requirements.push({
        category: 'WIRE',
        componentName: `FRLS Copper Input Power Wire ${inSqmm} sqmm - BLACK`,
        make: 'POLYCAB',
        targetRule: `Wire ${inSqmm} Black`,
        quantity: inLenPerColor,
        unit: 'Meters',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('WIRE') && prod.sku === inWireSkus.BLACK,
        exactSku: inWireSkus.BLACK,
      });
    }

    // Output wire: J2 * 9 meters
    const numP = cfg.numberOfPumps || 2;
    const outTotLen = numP * 9;
    const outLenPerColor = is3Ph ? outTotLen / (numP * 3) : outTotLen / (numP * 2);
    requirements.push({
      category: 'WIRE',
      componentName: `FRLS Copper Output Power Wire ${outSqmm} sqmm - RED`,
      make: 'POLYCAB',
      targetRule: `Wire ${outSqmm} Red`,
      quantity: outLenPerColor,
      unit: 'Meters',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('WIRE') && prod.sku === outWireSkus.RED,
      exactSku: outWireSkus.RED,
    });
    if (is3Ph) {
      requirements.push({
        category: 'WIRE',
        componentName: `FRLS Copper Output Power Wire ${outSqmm} sqmm - YELLOW`,
        make: 'POLYCAB',
        targetRule: `Wire ${outSqmm} Yellow`,
        quantity: outLenPerColor,
        unit: 'Meters',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('WIRE') && prod.sku === outWireSkus.YELLOW,
        exactSku: outWireSkus.YELLOW,
      });
      requirements.push({
        category: 'WIRE',
        componentName: `FRLS Copper Output Power Wire ${outSqmm} sqmm - BLUE`,
        make: 'POLYCAB',
        targetRule: `Wire ${outSqmm} Blue`,
        quantity: outLenPerColor,
        unit: 'Meters',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('WIRE') && prod.sku === outWireSkus.BLUE,
        exactSku: outWireSkus.BLUE,
      });
    } else {
      requirements.push({
        category: 'WIRE',
        componentName: `FRLS Copper Output Power Wire ${outSqmm} sqmm - BLACK`,
        make: 'POLYCAB',
        targetRule: `Wire ${outSqmm} Black`,
        quantity: outLenPerColor,
        unit: 'Meters',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('WIRE') && prod.sku === outWireSkus.BLACK,
        exactSku: outWireSkus.BLACK,
      });
    }

    // 13. Control Wire 0.5 sqmm Grey
    requirements.push({
      category: 'WIRE',
      componentName: 'FRLS Copper Control Wire 0.5 sqmm - GREY',
      make: 'POLYCAB',
      targetRule: 'Wire 0.5 sqmm Grey',
      quantity: w.controlWireLengthMeter,
      unit: 'Meters',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('WIRE') && prod.sku === '434',
      exactSku: '434',
    });

    // 14. Terminals
    const termConfig = this.getTerminalSkuMap(p.individualPumpCurrent);
    const pwrTermQty = p.effectiveStarterType === 'DOL' ? numP * 3 : numP * 6;
    const termQtyPerColor = Math.round(pwrTermQty / 3);
    requirements.push({
      category: 'TERMINAL',
      componentName: `Feed Through Terminal ${termConfig.tag} - RED`,
      make: 'CONNECTWELL',
      targetRule: `Terminal ${termConfig.tag} Red`,
      quantity: termQtyPerColor,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('TERMINAL') && prod.sku === termConfig.RED,
      exactSku: termConfig.RED,
    });
    requirements.push({
      category: 'TERMINAL',
      componentName: `Feed Through Terminal ${termConfig.tag} - YELLOW`,
      make: 'CONNECTWELL',
      targetRule: `Terminal ${termConfig.tag} Yellow`,
      quantity: termQtyPerColor,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('TERMINAL') && prod.sku === termConfig.YELLOW,
      exactSku: termConfig.YELLOW,
    });
    requirements.push({
      category: 'TERMINAL',
      componentName: `Feed Through Terminal ${termConfig.tag} - BLUE`,
      make: 'CONNECTWELL',
      targetRule: `Terminal ${termConfig.tag} Blue`,
      quantity: termQtyPerColor,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('TERMINAL') && prod.sku === termConfig.BLUE,
      exactSku: termConfig.BLUE,
    });

    // Control Terminals: AV4 in Sheet 2 = 10 + numP (for HMI) = 12
    const ctrlTermQty = p.controllerType === 'HMI' ? 10 + numP : 10;
    requirements.push({
      category: 'TERMINAL',
      componentName: 'Control Terminal Block CTS 4U - GREY',
      make: 'CONNECTWELL',
      targetRule: 'Terminal CTS 4U Grey',
      quantity: ctrlTermQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('TERMINAL') && prod.sku === '396',
      exactSku: '396',
    });

    // 15. Lugs (Single Ring/Pin & Twin Pin)
    const lugSkus = this.LUGS_SKU_MAP[outSqmm] || this.LUGS_SKU_MAP[25];
    const totLugQty = p.contactorQty * 8;
    const singleLugQty = Math.round(totLugQty * 0.7);
    const twinLugQty = totLugQty - singleLugQty;
    requirements.push({
      category: 'LUGS',
      componentName: `Copper Lugs ${outSqmm} sqmm Single Ring/Pin`,
      make: 'S',
      targetRule: `Lugs ${outSqmm} sqmm Single`,
      quantity: singleLugQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('LUGS') && prod.sku === lugSkus.SINGLE,
      exactSku: lugSkus.SINGLE,
    });
    requirements.push({
      category: 'LUGS',
      componentName: `Copper Lugs ${outSqmm} sqmm Twin Pin`,
      make: 'S',
      targetRule: `Lugs ${outSqmm} sqmm Twin`,
      quantity: twinLugQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('LUGS') && prod.sku === lugSkus.TWIN,
      exactSku: lugSkus.TWIN,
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
      exactSku: '455',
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
        exactSku: '470',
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
        exactSku: '471',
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
      exactSku: '473',
    });

    const isStarDelta = (p.effectiveStarterType || '').toUpperCase().includes('STAR');
    const mainTraySku = isStarDelta ? '476' : '474';
    const mainTrayDesc = isStarDelta
      ? 'Slotted PVC Cable Tray 45x60mm (B-Type)'
      : 'Slotted PVC Cable Tray 25x60mm (B-Type)';

    if (p.controllerType) {
      requirements.push({
        category: 'CABLE TRAY',
        componentName: 'Slotted PVC Cable Tray 25x45mm (B-Type)',
        make: 'A',
        targetRule: 'Cable Tray 25x45',
        quantity: 1,
        unit: 'Nos',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('CABLE TRAY') && (prod.name || '').includes('25X45'),
        exactSku: '475',
      });
    }

    if (acc.cableTrayQty > 0) {
      requirements.push({
        category: 'CABLE TRAY',
        componentName: mainTrayDesc,
        make: 'A',
        targetRule: isStarDelta ? 'Cable Tray 45x60' : 'Cable Tray 25x60',
        quantity: acc.cableTrayQty,
        unit: 'Nos',
        filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('CABLE TRAY') && (prod.name || '').includes(isStarDelta ? '45X60' : '25X60'),
        exactSku: mainTraySku,
      });
    }

    requirements.push({
      category: 'FERRULE',
      componentName: 'Printed Numerical Soft Sleeve Ferrule 3.2mm',
      make: 'PRINT',
      targetRule: 'Ferrule Soft Sleeve',
      quantity: acc.ferruleQty,
      unit: 'Rolls',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('FERRULE'),
      exactSku: '477',
    });

    requirements.push({
      category: 'SWITCH',
      componentName: '3-Way Rotary Selector Switch 22.5mm',
      make: 'TNI',
      targetRule: 'Selector Switch 3-Way',
      quantity: acc.selectorSwitchQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('SWITCH') && (prod.subCategory1 || '').includes('3  WAY'),
      exactSku: '491',
    });

    requirements.push({
      category: 'SWITCH',
      componentName: 'Push Button Contact Element NO',
      make: 'TNI',
      targetRule: 'NO Contact Block',
      quantity: acc.noElementQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('SWITCH') && (prod.subCategory1 || '').includes('NO'),
      exactSku: '492',
    });

    requirements.push({
      category: 'SWITCH',
      componentName: 'Push Button Contact Element NC',
      make: 'TNI',
      targetRule: 'NC Contact Block',
      quantity: acc.ncElementQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('SWITCH') && (prod.subCategory1 || '').includes('NC'),
      exactSku: '493',
    });

    requirements.push({
      category: 'LABEL',
      componentName: 'Anodized Aluminium Legend Indicator Plate 22mm',
      make: 'ALUMINIUM PLATE',
      targetRule: 'Aluminium Plate 22mm',
      quantity: acc.aluminiumIndicatorPlateQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('LABEL'),
      exactSku: '499',
    });

    requirements.push({
      category: 'LOCK',
      componentName: 'Quarter Turn Enclosure Door Lock 20mm',
      make: 'DOOR',
      targetRule: 'Door Lock 20mm',
      quantity: acc.doorLockQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('LOCK') && (prod.name || '').includes('20MM'),
      exactSku: '528',
    });

    requirements.push({
      category: 'KEY',
      componentName: 'Universal Enclosure Door Key',
      make: 'LOCK',
      targetRule: 'Door Key',
      quantity: acc.doorKeyQty,
      unit: 'Nos',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('KEY') || (prod.name || '').includes('Door Key'),
      exactSku: '529',
    });

    requirements.push({
      category: 'Z CLAMP',
      componentName: 'Mounting Channel Z-Clamp Brackets',
      make: 'Z CLAMP',
      targetRule: 'Z Clamp',
      quantity: acc.zClampQty,
      unit: 'Pairs',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('Z CLAMP'),
      exactSku: '530',
    });

    requirements.push({
      category: 'PANEL STICKER',
      componentName: 'SAARK Industrial Safety & Warning Label Set',
      make: 'PANEL GUID STICKER',
      targetRule: 'Panel Guide Sticker',
      quantity: acc.panelGuideStickerQty,
      unit: 'Sets',
      filterFn: (prod) => (prod.category?.name || '').toUpperCase().includes('STICKER'),
      exactSku: '531',
    });

    // Load active products using fast in-memory cache
    const allProducts = await this.getAllProducts();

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
        unitPrice = matchedProduct.sellingPrice || matchedProduct.dealerPrice || matchedProduct.listPrice || 0;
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
        category: req.category,
        componentName: req.componentName,
        itemName: req.componentName,
        specification,
        manufacturer: req.make,
        make: req.make,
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
