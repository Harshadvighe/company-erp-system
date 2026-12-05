import { Injectable, Logger } from '@nestjs/common';
import { PrismaService } from '../../core/database/prisma.service';
import { SequenceService } from '../../core/database/sequence.service';
import {
  CalculationEngineService,
  PanelConfigurationInput,
} from './calculation-engine.service';
import { BomGeneratorService } from './bom-generator.service';
import { calculateBOM } from './bom-engine/calculateBOM';
import * as fs from 'fs';
import * as path from 'path';

function loadMaterialMaster() {
  const candidatePaths = [
    path.join(__dirname, 'bom-engine', 'material_master.json'),
    path.resolve(process.cwd(), 'docs', 'bom-sheet', 'material_master.json'),
    path.resolve(process.cwd(), '..', '..', 'docs', 'bom-sheet', 'material_master.json'),
    path.resolve(__dirname, '../../../../docs/bom-sheet/material_master.json'),
  ];
  for (const p of candidatePaths) {
    if (fs.existsSync(p)) {
      return JSON.parse(fs.readFileSync(p, 'utf-8'));
    }
  }
  throw new Error('material_master.json not found in any candidate path');
}

const materialMasterSnapshot = loadMaterialMaster();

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
  controller_sku?: string; // 'AUTO' or explicit controller SKU ('1'..'12')
  controller_type?: string; // 'HMI' | 'DLC'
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
    controllerSku: string;
    controllerName: string;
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
  ) { }

  getControllerOptions() {
    return (materialMasterSnapshot as any[])
      .filter((it) => String(it.category || '').trim().toUpperCase() === 'CONTROLLER')
      .map((it) => {
        const sub1 = String(it.subCategory1 || '').trim().toUpperCase();
        const name = String(it.itemName || '').trim();
        const family = (sub1.includes('DLC') || name.toUpperCase().includes('DLC')) ? 'DLC' : 'HMI';
        return {
          sku: String(it.sku || '').trim(),
          name,
          family,
          description: String(it.subCategory2 || '').trim(),
          dp: Number(it.dp) || 0,
        };
      });
  }

  // ─── MAIN CALCULATION ENGINE ────────────────────────────────
  async calculate(input: BoosterPumpInputDto): Promise<BoosterPumpCalculationResult> {
    const raw = input as any;
    const customerMargin = Number(input.customer_margin_percent || raw.customerMargin) || 0;

    // Execute pure, authoritative Google Sheet calculation engine (< 5ms in-memory)
    const res = calculateBOM(input, materialMasterSnapshot, { includeMainIncomer: true, debug: true });
    const q = res.quantities;

    // Map generated BOM to CalculatedBOMItem format expected by frontend
    const bomItems: CalculatedBOMItem[] = res.materialList.map((it: any) => ({
      sku: String(it.sku),
      itemName: it.itemName,
      category: it.category,
      specification: it.specification,
      make: it.make,
      quantity: it.quantity,
      unitPrice: it.unitPrice,
      totalPrice: it.totalPrice,
      matchStatus: it.sku === 'NOT FOUND' ? 'NOT_FOUND' : 'MATCHED',
    }));

    // Pricing calculations using Sheet Column T (DP)
    const totalMaterialCost = res.materialTotal;
    const laborCost = res.labour;
    const basePanelCost = res.grandTotal;
    const customerAdjustmentPercent = customerMargin;
    const customerAdjustmentAmount = Math.round(((basePanelCost * customerAdjustmentPercent) / 100) * 100) / 100;
    const grandTotal = Math.round((basePanelCost + customerAdjustmentAmount) * 100) / 100;

    const panelClass = (input.panel_class || raw.panel_class || raw.panelCategory || raw.panelType || 'DOMESTIC').toUpperCase();
    const switchgearMake = input.switchgear_make || raw.switchgearMake || 'Schneider';
    const isMccb = String(q['Z'] || '').toUpperCase().includes('MCCB');

    // Clean, 100% sheet-reconciled sizing logic (NO invented lines, NO neutral protection MCB, NO breaking capacity)
    const warnings = (res as any).debug?.warnings || [];
    const inter = (res as any).debug?.intermediateValues || {};
    const controllerSku = String(inter.controllerSku || res.skus?.['U'] || '');
    const controllerName = String(inter.controllerName || q['U'] || '');
    const incomerSummary = [
      'AUTO BREAKER SELECTION LOGIC:',
      `Controller Selected: ${q['U']} — ${controllerName} (SKU ${controllerSku})`,
      `Individual Pump Current: ${q['S']} A`,
      `Total Current: ${q['T']} A (${Number(q['Y']) > 0 ? 'Pump Current x Number of VFD' : 'Pump Current x Number of Pumps'})`,
      `Result: ${q['Z']}`,
      `Panel Application: ${panelClass}`,
      `Spreader: ${q['AA']}`,
      `Control MCB: ${q['AB']}`,
      `Busbar Required: ${q['AC']}`,
      `Individual Pump MCB/MCCB Count: ${q['AG']}`,
      `Starter Type: ${q['AH']}`,
      `Contactors Required: ${q['AJ']}`,
      `Labour Cost: Rs. ${res.labour}`,
      ...warnings.map((w: string) => `[!] ${w}`),
      '[✔ Auto-Calculated] 100% Sheet-Reconciled Engine',
    ];

    // Derived parameters
    const derived = {
      kilowatt: q['I'] || (Math.round(Number(input.pump_hp || raw.pumpHp || 20) * 0.7457 * 10) / 10),
      individualPumpCurrent: q['S'],
      totalCurrent: q['T'],
      starterType: q['AH'],
      controllerType: (q['U'] === 'HMI' ? 'HMI' : 'DLC') as 'HMI' | 'DLC',
      controllerSku,
      controllerName,
      powerSupply: q['V'],
      mainIncomerType: q['Z'],
      mccbRating: q['T'],
      mccbPoles: String(q['Z']).includes('FOUR') ? '4P' : '3P',
      isBusbarRequired: q['AC'] === 'YES',
      isMccbIncomer: isMccb,
      contactorCount: q['AJ'],
      olrCount: q['AK'] || 0,
      sppCount: q['AL'] || 0,
      timerCount: q['AI'] || 0,
      inputWireGaugeSqmm: String((res as any).debug?.intermediateValues?.inputWireSqmm || '').toLowerCase().includes('busbar')
        ? 0
        : parseFloat(String((res as any).debug?.intermediateValues?.inputWireSqmm || '').replace(/[^\d.]/g, '')) || 6,
      outputWireGaugeSqmm: String((res as any).debug?.intermediateValues?.outputWireSqmm || '').toLowerCase().includes('busbar')
        ? 0
        : parseFloat(String((res as any).debug?.intermediateValues?.outputWireSqmm || '').replace(/[^\d.]/g, '')) || 6,
      laborCost: res.labour,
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
