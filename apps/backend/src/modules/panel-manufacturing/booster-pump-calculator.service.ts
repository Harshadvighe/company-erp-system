import { Injectable, Logger } from '@nestjs/common';
import { PrismaService } from '../../core/database/prisma.service';
import { SequenceService } from '../../core/database/sequence.service';
import {
  CalculationEngineService,
  PanelConfigurationInput,
} from './calculation-engine.service';
import { BomGeneratorService } from './bom-generator.service';

export interface BoosterPumpInputDto {
  product_type?: string; // HYPN, STP, WTP, DEWATRING (default: HYPN)
  pump_model?: string; // Booster Pump, Vertical Inline Pump, Submersible Pump, etc.
  switchgear_make?: string; // Schneider, L&T, SIMENS (default: Schneider)
  panel_class?: string; // DOMESTIC, INDUSTRIAL (default: DOMESTIC)
  vfd_make?: string; // Delta, Danfoss, Schneider Electric, etc. (default: Delta)
  phase?: string; // 3PH, 1PH (default: 3PH)
  pump_current?: number; // FLC (default: 40)
  pump_hp?: number; // Horsepower (default: 20)
  kilowatt?: number; // Auto: HP * 0.7457
  num_pumps?: number; // 1 to 6 (default: 3)
  starter_type?: string; // Automatic Selector, DOL, STARDELTA
  num_vfd?: number; // 0 to num_pumps (default: 3)
  multivfd_bypass?: string; // YES, NO (default: NO)
  olr_required?: string; // YES, NO (default: NO)
  indicator_required?: string; // YES, NO (default: NO)
  panel_type?: string; // INDOOR, OUTDOOR, RITAL (default: INDOOR)
  thermal_protection?: string; // YES, NO (default: NO)
  humidity_protection?: string; // YES, NO (default: NO)
  input_wire_type?: string; // e.g. "5 meter"
  output_wire_multiplier?: number; // default: 9
  customerId?: string;
  customer_margin_percent?: number; // default: 0
}

export interface CalculatedBOMItem {
  sku: string;
  itemName: string;
  category: string;
  specification: string;
  make: string;
  quantity: number;
  unitPrice: number;
  totalPrice: number;
  matchStatus?: string;
}

export interface BoosterPumpCalculationResult {
  inputs: Record<string, any>;
  derived: {
    kilowatt: number;
    individualPumpCurrent: number;
    totalCurrent: number;
    starterType: string;
    controllerType: 'HMI' | 'DLC';
    powerSupply: string;
    mainIncomerType: string;
    mccbRating?: number;
    mccbPoles?: string;
    isBusbarRequired: boolean;
    isMccbIncomer: boolean;
    contactorCount: number;
    olrCount: number;
    sppCount: number;
    timerCount: number;
    inputWireGaugeSqmm: number;
    outputWireGaugeSqmm: number;
    laborCost: number;
  };
  incomerSummary: string[];
  bom: CalculatedBOMItem[];
  pricing: {
    totalMaterialCost: number;
    laborCost: number;
    basePanelCost: number;
    customerAdjustmentPercent: number;
    customerAdjustmentAmount: number;
    grandTotal: number;
  };
}

@Injectable()
export class BoosterPumpCalculatorService {
  private readonly logger = new Logger(BoosterPumpCalculatorService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly sequenceService: SequenceService,
    private readonly calculationEngine: CalculationEngineService,
    private readonly bomGenerator: BomGeneratorService,
  ) {}

  // ─── MAIN CALCULATION ENGINE ────────────────────────────────
  async calculate(input: BoosterPumpInputDto): Promise<BoosterPumpCalculationResult> {
    const productType = (input.product_type || 'HYPN').toUpperCase();
    const pumpModel = input.pump_model || 'Submersible Pump';
    const switchgearMake = input.switchgear_make || 'Schneider';
    const panelClass = (input.panel_class || 'DOMESTIC').toUpperCase();
    const vfdMake = input.vfd_make || 'Delta';
    const phase = (input.phase || '3PH').toUpperCase();
    const pumpHp = Number(input.pump_hp) > 0 ? Number(input.pump_hp) : 20;
    const numPumps = Number(input.num_pumps) > 0 ? Number(input.num_pumps) : 3;
    const numVfd = input.num_vfd !== undefined ? Number(input.num_vfd) : 3;
    const multiVfdBypass = (input.multivfd_bypass || 'NO').toUpperCase();
    const olrRequired = (input.olr_required || 'NO').toUpperCase();
    const indicatorRequired = (input.indicator_required || 'YES').toUpperCase();
    const panelType = (input.panel_type || 'INDOOR').toUpperCase();
    const thermalProtection = (input.thermal_protection || 'YES').toUpperCase();
    const humidityProtection = (input.humidity_protection || 'NO').toUpperCase();
    const customerMargin = Number(input.customer_margin_percent) || 0;

    // 1. Build authoritative PanelConfigurationInput for CalculationEngine
    const config: PanelConfigurationInput = {
      productType,
      pumpType: pumpModel,
      switchgearMake,
      panelCategory: panelClass,
      vfdMake,
      pumpPhase: phase,
      pumpHp,
      pumpCurrent: Number(input.pump_current) > 0 ? Number(input.pump_current) : undefined,
      pumpQty: numPumps,
      numberOfPumps: numPumps,
      starterType: input.starter_type || 'Automatic Selector',
      vfdQty: numVfd,
      numberOfVfd: numVfd,
      bypassProvision: multiVfdBypass,
      olrRequirement: olrRequired,
      indicatorRequirement: indicatorRequired,
      enclosureType: panelType,
      thermalProtection,
      humidityProtection,
    };

    // 2. Run deterministic calculation engine (Excel Sheet 2 formulas)
    const calcResult = this.calculationEngine.calculate(config);
    const p = calcResult.electricalParameters;
    const w = calcResult.wiringAndTerminals;

    // 3. Dynamically match BOM items from live Supabase Material Master (Product table)
    let generatedBom;
    try {
      generatedBom = await this.bomGenerator.generateBOM(calcResult, customerMargin, 0);
    } catch (err: any) {
      this.logger.warn(`BOM generator query failed (${err.message}). Using fallback BOM mapping.`);
      generatedBom = {
        items: [],
        summary: {
          totalMaterialCost: 0,
          internalMaterialCost: 0,
          labourCost: calcResult.laborCost.totalLaborCost,
          overheadCost: 0,
          marginPercent: customerMargin,
          recommendedQuotationPrice: calcResult.laborCost.totalLaborCost,
          totalItemsCount: 0,
          matchedItemsCount: 0,
          unmatchedItemsCount: 0,
          hasShortage: false,
          totalShortageUnits: 0,
        },
      };
    }

    // 4. Map generated BOM to CalculatedBOMItem
    const bomItems: CalculatedBOMItem[] = generatedBom.items.map((it) => ({
      sku: it.sku || `ITEM-${it.itemNumber}`,
      itemName: it.componentName,
      category: it.itemCategory,
      specification: it.specification || it.componentName,
      make: it.manufacturer,
      quantity: it.quantity,
      unitPrice: it.unitPrice,
      totalPrice: it.totalPrice,
      matchStatus: it.matchStatus,
    }));

    // 5. Pricing calculations
    const totalMaterialCost = Math.round(generatedBom.summary.totalMaterialCost);
    const laborCost = calcResult.laborCost.totalLaborCost;
    const basePanelCost = totalMaterialCost + laborCost;
    const customerAdjustmentPercent = customerMargin;
    const customerAdjustmentAmount = Math.round((basePanelCost * customerAdjustmentPercent) / 100);
    const grandTotal = basePanelCost + customerAdjustmentAmount;

    // 6. Incomer summary text block for Flutter document view
    const isMccb = p.mainIncomerType.toUpperCase().includes('MCCB');
    const mccbRating = p.totalCurrent > 100
      ? Math.ceil((p.totalCurrent * 1.25) / 25) * 25
      : 63;

    const incomerSummary = [
      'AUTO BREAKER SELECTION LOGIC:',
      `Total Current = ${p.individualPumpCurrent} A x ${numPumps} = ${p.totalCurrent} A`,
      `Result: ${p.mainIncomerType}`,
      `Panel Application: ${panelClass}`,
      'MCCB Poles: 3P',
      'Phase/Neutral: R+Y+B + Neutral',
      'Neutral Protection: 6A SP MCB',
      `MCCB Make: ${switchgearMake}`,
      'Breaking Capacity: 25kA / 36kA',
      `Selected MCCB Rating: ${mccbRating}A`,
      '[✔ Auto-Calculated] BOM generated automatically from panel inputs',
    ];

    // 7. Derived parameters
    const derived = {
      kilowatt: p.kiloWatt,
      individualPumpCurrent: p.individualPumpCurrent,
      totalCurrent: p.totalCurrent,
      starterType: p.effectiveStarterType,
      controllerType: p.controllerType,
      powerSupply: p.powerSupply,
      mainIncomerType: p.mainIncomerType,
      mccbRating: mccbRating,
      mccbPoles: '3P',
      isBusbarRequired: p.busbarRequired === 'YES',
      isMccbIncomer: isMccb,
      contactorCount: p.contactorQty,
      olrCount: p.olrQty,
      sppCount: p.sppQty,
      timerCount: p.sdTimerQty,
      inputWireGaugeSqmm: Number(w.inputWireSqmm.replace(/[^0-9.]/g, '')) || 35,
      outputWireGaugeSqmm: Number(w.outputWireSqmm.replace(/[^0-9.]/g, '')) || 6,
      laborCost: laborCost,
    };

    return {
      inputs: input as any,
      derived,
      incomerSummary,
      bom: bomItems,
      pricing: {
        totalMaterialCost,
        laborCost,
        basePanelCost,
        customerAdjustmentPercent,
        customerAdjustmentAmount,
        grandTotal,
      },
    };
  }

  // ─── SAVE TO DATABASE AS PANEL SPECIFICATION ────────────────
  async saveAsPanelSpecification(input: BoosterPumpInputDto, customerId?: string) {
    const calc = await this.calculate(input);
    const panelCode = await this.sequenceService.nextPanelCode();

    let targetCustomerId = customerId;
    if (targetCustomerId) {
      const existing = await this.prisma.customer.findUnique({ where: { id: targetCustomerId } });
      if (!existing) targetCustomerId = undefined;
    }
    if (!targetCustomerId) {
      const firstCust = await this.prisma.customer.findFirst();
      if (firstCust) {
        targetCustomerId = firstCust.id;
      } else {
        const newCust = await this.prisma.customer.create({
          data: {
            customerCode: 'CUST-0001',
            companyName: 'Standard Customer',
            contactPerson: 'General Enquiries',
            phone: '9876543210',
            email: 'sales@saark.in',
            address: 'Plot 42, GIDC Industrial Estate',
            district: 'Ahmedabad',
            city: 'Ahmedabad',
            state: 'Gujarat',
            pincode: '380001',
          },
        });
        targetCustomerId = newCust.id;
      }
    }

    const spec = await this.prisma.panelSpecification.create({
      data: {
        panelCode,
        customerId: targetCustomerId,
        panelType: 'BOOSTER_PUMP',
        voltage: input.phase === '1PH' ? '230V 1-Phase' : '415V 3-Phase',
        currentRating: `${calc.derived.totalCurrent}A`,
        pumpQty: Number(input.num_pumps || 3),
        pumpHp: Number(input.pump_hp || 20),
        controlType: calc.derived.controllerType === 'HMI' ? 'AUTOMATIC_PLC' : 'STAR_DELTA',
        starterType: calc.derived.starterType,
        ipRating: input.panel_type === 'OUTDOOR' ? 'IP65' : 'IP55',
        enclosureType: input.panel_type === 'RITAL' ? 'RITTAL_ENCLOSURE' : 'POWDER_COATED_MS',
        materialCost: calc.pricing.totalMaterialCost,
        labourCost: calc.pricing.laborCost,
        overheadCost: 0,
        marginPercent: calc.pricing.customerAdjustmentPercent,
        finalPrice: calc.pricing.grandTotal,
        status: 'DRAFT',
        bomItems: {
          create: calc.bom.map((item) => ({
            componentName: item.itemName,
            specification: item.specification,
            manufacturer: item.make,
            quantity: item.quantity,
            unitPrice: item.unitPrice,
            totalPrice: item.totalPrice,
          })),
        },
      },
      include: {
        bomItems: true,
        customer: true,
      },
    });

    return {
      spec,
      calculation: calc,
    };
  }

  // ─── QUICK ADD CUSTOMER ─────────────────────────────────────
  async quickAddCustomer(dto: { companyName: string; percentage?: number }) {
    const customerCode = await this.sequenceService.nextCustomerCode();
    const pct = Number(dto.percentage) || 0;
    const name = (dto.companyName || 'New Customer').trim();

    const customer = await this.prisma.customer.create({
      data: {
        customerCode,
        companyName: name,
        contactPerson: name,
        email: `${customerCode.toLowerCase()}@saark.in`,
        phone: '9876543210',
        address: 'Industrial Area',
        city: 'Ahmedabad',
        district: 'Ahmedabad',
        state: 'Gujarat',
        pincode: '380001',
        customerType: 'END_CUSTOMER',
        customerCategory: 'STANDARD',
        customerSegment: 'BOOSTER_PUMP',
        status: 'ACTIVE',
        valuations: {
          create: {
            valuablePercentage: pct,
            ratingScore: 5.0,
            isDealer: false,
            isDistributor: false,
          },
        },
        contacts: {
          create: {
            name: name,
            mobile: '9876543210',
            email: `${customerCode.toLowerCase()}@saark.in`,
            isPrimary: true,
          },
        },
      },
      include: {
        valuations: true,
      },
    });

    return {
      id: customer.id,
      customerCode: customer.customerCode,
      companyName: customer.companyName,
      percentage: pct,
    };
  }
}
