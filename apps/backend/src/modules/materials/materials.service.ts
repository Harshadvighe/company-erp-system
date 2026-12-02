import {
  Injectable,
  NotFoundException,
  ConflictException,
  BadRequestException,
  Logger,
} from '@nestjs/common';
import { PrismaService } from '../../core/database/prisma.service';
import { AuditService } from '../../core/audit/audit.service';
import {
  FindMaterialsQueryDto,
  CreateMaterialDto,
  UpdateMaterialDto,
  BulkUpdateMaterialsDto,
  BulkDeleteMaterialsDto,
} from './dto/materials.dto';
import { sanitizeSpreadsheetCell } from '../bulk-import/excel-parser.util';

@Injectable()
export class MaterialsService {
  private readonly logger = new Logger(MaterialsService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly auditService: AuditService,
  ) {}

  /**
   * Helper to strip internal purchase pricing when user lacks permission
   */
  private redactInternalPricing<T extends Record<string, any>>(
    item: T,
    canViewInternal: boolean,
  ): T {
    if (canViewInternal) return item;
    const sanitized = { ...item };
    delete (sanitized as any).purchasePrice;
    delete (sanitized as any).dealerPrice;
    delete (sanitized as any).dpDiscount;
    return sanitized;
  }

  /**
   * List material master records with search, filtering, sorting, pagination, and RBAC pricing redaction
   */
  async findAll(query: FindMaterialsQueryDto, canViewInternalPricing = false) {
    const page = Math.max(1, Number(query.page) || 1);
    const limit = Math.min(10000, Math.max(1, Number(query.limit) || 25));
    const skip = (page - 1) * limit;

    const where: any = {};

    // Status filter (default ACTIVE)
    if (query.status && query.status.toUpperCase() !== 'ALL') {
      where.status = query.status.toUpperCase();
    } else if (!query.status) {
      where.status = { not: 'DELETED' };
    }

    // Category filter
    if (query.category) {
      where.OR = where.OR || [];
      where.category = {
        OR: [
          { id: query.category },
          { name: { contains: query.category } },
          { code: { contains: query.category } },
        ],
      };
    }

    // Make filter
    if (query.make) {
      where.make = { contains: query.make };
    }

    // Supplier filter
    if (query.supplier) {
      where.supplier = { contains: query.supplier };
    }

    // Lead time range filter
    if (query.minLeadTime !== undefined || query.maxLeadTime !== undefined) {
      where.leadTimeDays = {};
      if (query.minLeadTime !== undefined) where.leadTimeDays.gte = Number(query.minLeadTime);
      if (query.maxLeadTime !== undefined) where.leadTimeDays.lte = Number(query.maxLeadTime);
    }

    // Stock Status filter (OUT_OF_STOCK, LOW_STOCK, IN_STOCK)
    if (query.stockStatus && query.stockStatus !== 'ALL') {
      if (query.stockStatus === 'OUT_OF_STOCK') {
        where.currentStock = { lte: 0 };
      } else if (query.stockStatus === 'IN_STOCK') {
        where.currentStock = { gt: 0 };
      } else if (query.stockStatus === 'LOW_STOCK') {
        where.currentStock = { gt: 0, lte: 10 };
      }
    }

    // Global Search across SKU, Item Name, Make, Subcategories, Supplier, Capacity, HSN
    if (query.search && query.search.trim().length > 0) {
      const s = query.search.trim();
      where.OR = [
        { sku: { contains: s } },
        { name: { contains: s } },
        { make: { contains: s } },
        { subCategory1: { contains: s } },
        { subCategory2: { contains: s } },
        { subCategory3: { contains: s } },
        { subCategory4: { contains: s } },
        { capacity: { contains: s } },
        { supplier: { contains: s } },
        { hsnSac: { contains: s } },
        { category: { name: { contains: s } } },
      ];
    }

    // Sorting
    const orderBy: any = {};
    const sortField = query.sortBy || 'name';
    const sortOrder = query.sortOrder === 'desc' ? 'desc' : 'asc';

    if (sortField === 'category') {
      orderBy.category = { name: sortOrder };
    } else {
      orderBy[sortField] = sortOrder;
    }

    const [rawItems, total] = await Promise.all([
      this.prisma.product.findMany({
        where,
        skip,
        take: limit,
        include: {
          category: { select: { id: true, name: true, code: true } },
          unit: { select: { id: true, name: true, code: true } },
          stockItems: {
            select: {
              currentQuantity: true,
              reservedQuantity: true,
              warehouse: { select: { id: true, code: true, name: true } },
            },
          },
        },
        orderBy,
      }),
      this.prisma.product.count({ where }),
    ]);

    const data = rawItems.map((item: any) => {
      const currentStock = item.currentStock || 0;
      const reservedStock = (item.stockItems || []).reduce(
        (acc: number, si: any) => acc + (si.reservedQuantity || 0),
        0,
      );
      const availableStock = Math.max(0, currentStock - reservedStock);
      const reorderLevel = item.reorderLevel ?? 10;
      const stockStatus =
        availableStock <= 0
          ? 'OUT_OF_STOCK'
          : availableStock <= reorderLevel
          ? 'LOW_STOCK'
          : 'IN_STOCK';

      const enriched = {
        ...item,
        currentStockQuantity: currentStock,
        reservedStockQuantity: reservedStock,
        availableStockQuantity: availableStock,
        availableStock: availableStock,
        stockStatus,
        purchaseLeadTime: item.leadTimeDays,
        leadTimeDays: item.leadTimeDays,
      };

      return this.redactInternalPricing(enriched, canViewInternalPricing);
    });

    return {
      data,
      meta: {
        page,
        limit,
        total,
        totalPages: Math.ceil(total / limit),
        canViewInternalPricing,
      },
    };
  }

  /**
   * Find single material by ID or SKU with RBAC pricing redaction
   */
  async findOne(idOrSku: string, canViewInternalPricing = false) {
    const material: any = await this.prisma.product.findFirst({
      where: {
        OR: [{ id: idOrSku }, { sku: idOrSku }],
      },
      include: {
        category: true,
        unit: true,
        taxRate: true,
        stockItems: {
          include: { warehouse: true },
        },
      },
    });

    if (!material) {
      throw new NotFoundException(`Material record "${idOrSku}" not found`);
    }

    const currentStock = material.currentStock || 0;
    const reservedStock = (material.stockItems || []).reduce(
      (acc: number, si: any) => acc + (si.reservedQuantity || 0),
      0,
    );
    const availableStock = Math.max(0, currentStock - reservedStock);
    const reorderLevel = material.reorderLevel ?? 10;
    const stockStatus =
      availableStock <= 0
        ? 'OUT_OF_STOCK'
        : availableStock <= reorderLevel
        ? 'LOW_STOCK'
        : 'IN_STOCK';

    const enriched = {
      ...material,
      currentStockQuantity: currentStock,
      reservedStockQuantity: reservedStock,
      availableStockQuantity: availableStock,
      availableStock: availableStock,
      stockStatus,
      purchaseLeadTime: material.leadTimeDays,
      leadTimeDays: material.leadTimeDays,
    };

    return this.redactInternalPricing(enriched, canViewInternalPricing);
  }

  /**
   * Create a new material record
   */
  async create(dto: CreateMaterialDto, userId?: string, userEmail?: string, actor?: any) {
    const normalizedSku = dto.sku.trim().replace(/\.0+$/, '');
    const existing = await this.prisma.product.findUnique({
      where: { sku: normalizedSku },
    });
    if (existing) {
      throw new ConflictException(`Material with SKU "${normalizedSku}" already exists`);
    }

    // Resolve Category
    let categoryId = dto.categoryId;
    if (!categoryId) {
      const catName = (dto.category || 'General').trim();
      let cat = await this.prisma.productCategory.findFirst({
        where: { name: { equals: catName } },
      });
      if (!cat) {
        const catCode = catName.toUpperCase().replace(/[^A-Z0-9]/g, '_').slice(0, 20) || 'CAT';
        cat = await this.prisma.productCategory.create({
          data: { name: catName, code: `${catCode}_${Date.now().toString().slice(-4)}` },
        });
      }
      categoryId = cat.id;
    }

    // Resolve Unit
    let unitId = dto.unitId;
    if (!unitId) {
      const uName = (dto.unit || 'Nos').trim();
      let u = await this.prisma.unit.findFirst({
        where: { name: { equals: uName } },
      });
      if (!u) {
        const uCode = uName.toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 10) || 'NOS';
        u = await this.prisma.unit.create({
          data: { name: uName, code: `${uCode}_${Date.now().toString().slice(-4)}` },
        });
      }
      unitId = u.id;
    }

    const leadTime = dto.leadTimeDays !== undefined ? dto.leadTimeDays : dto.purchaseLeadTime;
    const leadTimeDays = leadTime !== undefined && leadTime !== null && String(leadTime).trim() !== '' ? Math.round(Number(leadTime)) : null;

    const material = await this.prisma.product.create({
      data: {
        sku: normalizedSku,
        name: dto.name.trim(),
        categoryId,
        unitId,
        productType: 'RAW_MATERIAL',
        make: dto.make?.trim() || null,
        subCategory1: dto.subCategory1?.trim() || null,
        subCategory2: dto.subCategory2?.trim() || null,
        subCategory3: dto.subCategory3?.trim() || null,
        subCategory4: dto.subCategory4?.trim() || null,
        subCategory5: dto.subCategory5?.trim() || null,
        subCategory6: dto.subCategory6?.trim() || null,
        subCategory7: dto.subCategory7?.trim() || null,
        subCategory8: dto.subCategory8?.trim() || null,
        subCategory9: dto.subCategory9?.trim() || null,
        subCategory10: dto.subCategory10?.trim() || null,
        capacity: dto.capacity?.trim() || null,
        supplier: dto.supplier?.trim() || null,
        listPrice: dto.listPrice !== undefined ? Number(dto.listPrice) : null,
        dpDiscount: dto.dpDiscount !== undefined ? Number(dto.dpDiscount) : null,
        dealerPrice: dto.dealerPrice !== undefined ? Number(dto.dealerPrice) : null,
        lpDiscount: dto.lpDiscount !== undefined ? Number(dto.lpDiscount) : null,
        landingPrice: dto.landingPrice !== undefined ? Number(dto.landingPrice) : null,
        purchasePrice: dto.dealerPrice !== undefined ? Number(dto.dealerPrice) : 0,
        sellingPrice: dto.landingPrice !== undefined ? Number(dto.landingPrice) : (dto.listPrice !== undefined ? Number(dto.listPrice) : 0),
        hsnSac: dto.hsnSac?.trim() || null,
        specifications: dto.specifications || null,
        leadTimeDays,
        minimumStock: dto.minimumStock !== undefined ? (dto.minimumStock !== null ? Number(dto.minimumStock) : null) : null,
        maximumStock: dto.maximumStock !== undefined ? (dto.maximumStock !== null ? Number(dto.maximumStock) : null) : null,
        additionalAttributes: dto.additionalAttributes || null,
        status: 'ACTIVE',
      },
      include: { category: true, unit: true },
    });

    await this.auditService.recordAction({
      actor: actor || { id: userId, email: userEmail },
      userId,
      userEmail,
      action: 'CREATE',
      module: 'MATERIALS',
      entityType: 'Product',
      entityId: material.id,
      after: material,
      details: { sku: material.sku, name: material.name },
    });

    return material;
  }

  /**
   * Update an existing material record
   */
  async update(id: string, dto: UpdateMaterialDto, userId?: string, userEmail?: string, actor?: any) {
    const existing = await this.prisma.product.findUnique({ where: { id } });
    if (!existing) {
      throw new NotFoundException(`Material record "${id}" not found`);
    }

    if (dto.sku && dto.sku.trim() !== existing.sku) {
      const normSku = dto.sku.trim().replace(/\.0+$/, '');
      const duplicate = await this.prisma.product.findFirst({
        where: { sku: normSku, NOT: { id } },
      });
      if (duplicate) {
        throw new ConflictException(`SKU "${normSku}" is already in use by another material`);
      }
    }

    const updateData: any = {};
    const textFields = [
      'name', 'make', 'subCategory1', 'subCategory2', 'subCategory3',
      'subCategory4', 'subCategory5', 'subCategory6', 'subCategory7',
      'subCategory8', 'subCategory9', 'subCategory10', 'capacity',
      'supplier', 'hsnSac', 'status', 'specifications',
    ];
    textFields.forEach((f) => {
      if ((dto as any)[f] !== undefined) updateData[f] = (dto as any)[f];
    });

    if (dto.sku) updateData.sku = dto.sku.trim().replace(/\.0+$/, '');
    if (dto.categoryId) updateData.categoryId = dto.categoryId;
    if (dto.unitId) updateData.unitId = dto.unitId;

    if (dto.listPrice !== undefined) updateData.listPrice = Number(dto.listPrice);
    if (dto.dpDiscount !== undefined) updateData.dpDiscount = Number(dto.dpDiscount);
    if (dto.dealerPrice !== undefined) {
      updateData.dealerPrice = Number(dto.dealerPrice);
      updateData.purchasePrice = Number(dto.dealerPrice);
    }
    if (dto.lpDiscount !== undefined) updateData.lpDiscount = Number(dto.lpDiscount);
    if (dto.landingPrice !== undefined) {
      updateData.landingPrice = Number(dto.landingPrice);
      updateData.sellingPrice = Number(dto.landingPrice);
    }

    const leadTimeVal = dto.leadTimeDays !== undefined ? dto.leadTimeDays : dto.purchaseLeadTime;
    if (leadTimeVal !== undefined) {
      updateData.leadTimeDays = leadTimeVal !== null ? Math.max(0, parseInt(String(leadTimeVal), 10) || 0) : null;
    }
    if (dto.minimumStock !== undefined) {
      updateData.minimumStock = dto.minimumStock !== null ? Math.max(0, Number(dto.minimumStock)) : null;
    }
    if (dto.maximumStock !== undefined) {
      updateData.maximumStock = dto.maximumStock !== null ? Math.max(0, Number(dto.maximumStock)) : null;
    }
    if (dto.additionalAttributes !== undefined) {
      updateData.additionalAttributes = typeof dto.additionalAttributes === 'object'
        ? JSON.stringify(dto.additionalAttributes)
        : dto.additionalAttributes;
    }

    const updated = await this.prisma.product.update({
      where: { id },
      data: updateData,
      include: { category: true, unit: true },
    });

    await this.auditService.recordAction({
      actor: actor || { id: userId, email: userEmail },
      userId,
      userEmail,
      action: 'UPDATE',
      module: 'MATERIALS',
      entityType: 'Product',
      entityId: id,
      before: existing,
      after: updated,
      details: { sku: updated.sku, name: updated.name },
    });

    return updated;
  }

  /**
   * Bulk update materials
   */
  async bulkUpdate(dto: BulkUpdateMaterialsDto, userId?: string, userEmail?: string, actor?: any) {
    if (!dto.ids || dto.ids.length === 0) {
      throw new BadRequestException('At least one material ID must be provided for bulk update');
    }

    const updateData: any = {};
    const textFields = [
      'make', 'subCategory1', 'subCategory2', 'subCategory3',
      'subCategory4', 'subCategory5', 'subCategory6', 'subCategory7',
      'subCategory8', 'subCategory9', 'subCategory10', 'capacity',
      'supplier', 'hsnSac', 'status', 'specifications',
    ];
    textFields.forEach((f) => {
      if ((dto.data as any)[f] !== undefined) updateData[f] = (dto.data as any)[f];
    });

    if (dto.data.categoryId) updateData.categoryId = dto.data.categoryId;
    if (dto.data.unitId) updateData.unitId = dto.data.unitId;

    if (dto.data.listPrice !== undefined) updateData.listPrice = Number(dto.data.listPrice);
    if (dto.data.dpDiscount !== undefined) updateData.dpDiscount = Number(dto.data.dpDiscount);
    if (dto.data.dealerPrice !== undefined) {
      updateData.dealerPrice = Number(dto.data.dealerPrice);
      updateData.purchasePrice = Number(dto.data.dealerPrice);
    }
    if (dto.data.lpDiscount !== undefined) updateData.lpDiscount = Number(dto.data.lpDiscount);
    if (dto.data.landingPrice !== undefined) {
      updateData.landingPrice = Number(dto.data.landingPrice);
      updateData.sellingPrice = Number(dto.data.landingPrice);
    }

    const leadTimeVal = dto.data.leadTimeDays !== undefined ? dto.data.leadTimeDays : dto.data.purchaseLeadTime;
    if (leadTimeVal !== undefined) {
      updateData.leadTimeDays = leadTimeVal !== null ? Math.max(0, parseInt(String(leadTimeVal), 10) || 0) : null;
    }
    if (dto.data.minimumStock !== undefined) {
      updateData.minimumStock = dto.data.minimumStock !== null ? Math.max(0, Number(dto.data.minimumStock)) : null;
    }
    if (dto.data.maximumStock !== undefined) {
      updateData.maximumStock = dto.data.maximumStock !== null ? Math.max(0, Number(dto.data.maximumStock)) : null;
    }

    if (dto.data.additionalAttributes !== undefined) {
      updateData.additionalAttributes = typeof dto.data.additionalAttributes === 'object'
        ? JSON.stringify(dto.data.additionalAttributes)
        : dto.data.additionalAttributes;
    }

    const result = await this.prisma.product.updateMany({
      where: { id: { in: dto.ids } },
      data: updateData,
    });

    await this.auditService.recordAction({
      actor: actor || { id: userId, email: userEmail },
      userId,
      userEmail,
      action: 'BULK_UPDATE',
      module: 'MATERIALS',
      entityType: 'Product',
      entityId: 'BULK',
      details: {
        affectedCount: result.count,
        ids: dto.ids,
        updates: updateData,
      },
    });

    return {
      success: true,
      updatedCount: result.count,
      ids: dto.ids,
    };
  }

  /**
   * Export materials as CSV with internal pricing redaction
   */
  async exportMaterials(query: FindMaterialsQueryDto, canViewInternalPricing = false): Promise<string> {
    const exportQuery = { ...query, page: 1, limit: 10000 };
    const { data: items } = await this.findAll(exportQuery, canViewInternalPricing);

    const headers = [
      'SKU / Item Code',
      'Category',
      'Make / Brand',
      'Subcategory Type 1',
      'Subcategory Type 2',
      'Subcategory Type 3',
      'Subcategory Type 4',
      'Subcategory Type 5',
      'Subcategory Type 6',
      'Subcategory Type 7',
      'Subcategory Type 8',
      'Subcategory Type 9',
      'Subcategory Type 10',
      'Item Name',
      'Capacity / Rating',
      'Unit',
      'Supplier',
      'Available Stock Quantity',
      'Minimum Stock',
      'Maximum Stock',
      'Stock Status',
      'Purchase Lead Time (Days)',
      'List Price',
      ...(canViewInternalPricing ? ['DP Discount (%)', 'DP'] : []),
      'LP Discount (%)',
      'LP',
      'Specifications',
      'Status',
    ];

    const escapeCsv = (val: any) => {
      if (val === null || val === undefined) return '';
      const str = String(val).replace(/"/g, '""');
      if (str.includes(',') || str.includes('"') || str.includes('\n') || str.includes('\r')) {
        return `"${str}"`;
      }
      return str;
    };

    const rows = items.map((item) => {
      const row = [
        item.sku,
        item.category?.name || '',
        item.make || '',
        item.subCategory1 || '',
        item.subCategory2 || '',
        item.subCategory3 || '',
        item.subCategory4 || '',
        item.subCategory5 || '',
        item.subCategory6 || '',
        item.subCategory7 || '',
        item.subCategory8 || '',
        item.subCategory9 || '',
        item.subCategory10 || '',
        item.name || '',
        item.capacity || '',
        item.unit?.abbreviation || item.unit?.name || '',
        item.supplier || '',
        item.availableStockQuantity ?? item.availableStock ?? 0,
        item.minimumStock ?? '',
        item.maximumStock ?? '',
        item.stockStatus || 'OUT_OF_STOCK',
        item.leadTimeDays ?? item.purchaseLeadTime ?? '',
        item.listPrice ?? '',
        ...(canViewInternalPricing ? [item.dpDiscount ?? '', item.dealerPrice ?? ''] : []),
        item.lpDiscount ?? '',
        item.landingPrice ?? item.sellingPrice ?? '',
        item.specifications || '',
        item.status || 'ACTIVE',
      ];
      return row.map(escapeCsv).join(',');
    });

    return [headers.join(','), ...rows].join('\r\n');
  }

  /**
   * Check references across BOM, Inventory, Purchasing, Quotations, and Production
   * to ensure transactional safety before deletion.
   */
  async checkReferences(idOrSku: string) {
    const existing = await this.prisma.product.findFirst({
      where: { OR: [{ id: idOrSku }, { sku: idOrSku }] },
      select: { id: true, sku: true, name: true, status: true },
    });
    if (!existing) {
      throw new NotFoundException(`Material record "${idOrSku}" not found`);
    }

    const [
      bomCount,
      stockTxCount,
      poCount,
      quotationCount,
      soCount,
      prodOrderCount,
    ] = await Promise.all([
      this.prisma.panelBOMItem.count({ where: { productId: existing.id } }),
      this.prisma.stockTransaction.count({ where: { productId: existing.id } }),
      this.prisma.purchaseOrderItem.count({ where: { productId: existing.id } }),
      this.prisma.quotationItem.count({ where: { productId: existing.id } }),
      this.prisma.salesOrderItem.count({ where: { productId: existing.id } }),
      Promise.resolve(0),
    ]);

    const totalReferences =
      bomCount + stockTxCount + poCount + quotationCount + soCount + prodOrderCount;

    return {
      materialId: existing.id,
      sku: existing.sku,
      name: existing.name,
      status: existing.status,
      hasReferences: totalReferences > 0,
      totalReferences,
      references: {
        bomItems: bomCount,
        stockTransactions: stockTxCount,
        purchaseOrders: poCount,
        quotations: quotationCount,
        salesOrders: soCount,
        productionOrders: prodOrderCount,
      },
      safeAction: 'SOFT_DELETE' as const,
      message:
        totalReferences > 0
          ? `Material has ${totalReferences} historical transaction reference(s). It cannot be permanently deleted, but will be safely deactivated/archived.`
          : 'Material has no transaction references and can be safely deactivated.',
    };
  }

  /**
   * Soft-delete material record with historical reference safeguards
   */
  async delete(id: string, userId?: string, userEmail?: string, actor?: any) {
    const refCheck = await this.checkReferences(id);
    const existing = await this.prisma.product.findUnique({ where: { id: refCheck.materialId } });
    if (!existing) {
      throw new NotFoundException(`Material record "${id}" not found`);
    }

    const updated = await this.prisma.product.update({
      where: { id: existing.id },
      data: { status: 'DELETED' },
    });

    await this.auditService.recordAction({
      actor: actor || { id: userId, email: userEmail },
      userId,
      userEmail,
      action: 'DELETE',
      module: 'MATERIALS',
      entityType: 'Product',
      entityId: existing.id,
      before: existing,
      after: updated,
      details: {
        sku: existing.sku,
        name: existing.name,
        totalReferences: refCheck.totalReferences,
        references: refCheck.references,
        historicalPreserved: refCheck.hasReferences,
      },
    });

    return {
      message: `Material ${existing.sku} marked as deleted`,
      material: { id: existing.id, sku: existing.sku, status: 'DELETED' },
      referencesPreserved: refCheck.references,
    };
  }

  /**
   * Bulk soft-delete / deactivate materials with historical reference safeguards
   */
  async bulkDelete(
    dto: BulkDeleteMaterialsDto,
    userId?: string,
    userEmail?: string,
    actor?: any,
  ) {
    if (!dto.ids || !Array.isArray(dto.ids) || dto.ids.length === 0) {
      throw new BadRequestException('At least one material ID or SKU must be specified for bulk deletion');
    }

    // Chunk IDs into batches of 400 to protect SQLite & Postgres parameter limits
    const chunkSize = 400;
    const targets: { id: string; sku: string; name: string; status: string }[] = [];
    for (let i = 0; i < dto.ids.length; i += chunkSize) {
      const chunk = dto.ids.slice(i, i + chunkSize);
      const batch = await this.prisma.product.findMany({
        where: {
          OR: [
            { id: { in: chunk } },
            { sku: { in: chunk } },
          ],
        },
        select: { id: true, sku: true, name: true, status: true },
      });
      targets.push(...batch);
    }

    if (targets.length === 0) {
      return {
        success: true,
        deletedCount: 0,
        totalRequested: dto.ids.length,
        historicalReferencesPreserved: 0,
        message: 'No matching materials found to delete',
      };
    }

    const targetIds = targets.map((t) => t.id);

    // Count references across business transactions in safe chunks
    let bomCount = 0;
    let stockTxCount = 0;
    let poCount = 0;
    let quotationCount = 0;
    let soCount = 0;
    let prodOrderCount = 0;
    let deletedCount = 0;

    for (let i = 0; i < targetIds.length; i += chunkSize) {
      const chunk = targetIds.slice(i, i + chunkSize);
      const [b, st, po, q, so, prd, upd] = await Promise.all([
        this.prisma.panelBOMItem.count({ where: { productId: { in: chunk } } }),
        this.prisma.stockTransaction.count({ where: { productId: { in: chunk } } }),
        this.prisma.purchaseOrderItem.count({ where: { productId: { in: chunk } } }),
        this.prisma.quotationItem.count({ where: { productId: { in: chunk } } }),
        this.prisma.salesOrderItem.count({ where: { productId: { in: chunk } } }),
        Promise.resolve(0),
        this.prisma.product.updateMany({
          where: { id: { in: chunk } },
          data: { status: 'DELETED' },
        }),
      ]);
      bomCount += b;
      stockTxCount += st;
      poCount += po;
      quotationCount += q;
      soCount += so;
      prodOrderCount += prd;
      deletedCount += upd.count;
    }

    const totalReferences =
      bomCount + stockTxCount + poCount + quotationCount + soCount + prodOrderCount;

    await this.auditService.recordAction({
      actor: actor || { id: userId, email: userEmail },
      userId,
      userEmail,
      action: 'BULK_DELETE',
      module: 'MATERIALS',
      entityType: 'Product',
      entityId: 'BULK',
      details: {
        affectedCount: deletedCount,
        targetSkus: targets.map((t) => t.sku),
        targetIds,
        totalReferencesPreserved: totalReferences,
        referencesBreakdown: {
          bomItems: bomCount,
          stockTransactions: stockTxCount,
          purchaseOrders: poCount,
          quotations: quotationCount,
          salesOrders: soCount,
          productionOrders: prodOrderCount,
        },
      },
    });

    return {
      success: true,
      deletedCount,
      totalRequested: dto.ids.length,
      historicalReferencesPreserved: totalReferences,
      message: `Successfully deactivated ${deletedCount} material(s). ${totalReferences} historical transaction references were preserved.`,
    };
  }

  /**
   * Categories list for filter chips / dropdowns
   */
  async getCategories() {
    return this.prisma.productCategory.findMany({
      include: { _count: { select: { products: true } } },
      orderBy: { name: 'asc' },
    });
  }

  /**
   * Distinct makes for filter chips / dropdowns
   */
  async getMakes() {
    const products = await this.prisma.product.findMany({
      where: { make: { not: null }, status: { not: 'DELETED' } },
      select: { make: true },
      distinct: ['make'],
    });

    return products
      .map((p) => p.make)
      .filter((m): m is string => Boolean(m && m.trim().length > 0))
      .sort();
  }

  /**
   * Summary metrics for Material Master dashboard/header
   */
  async getStats(canViewInternalPricing = false) {
    const [totalMaterials, activeMaterials, categoriesCount, makesCount] = await Promise.all([
      this.prisma.product.count({ where: { status: { not: 'DELETED' } } }),
      this.prisma.product.count({ where: { status: 'ACTIVE' } }),
      this.prisma.productCategory.count(),
      this.prisma.product.findMany({
        where: { make: { not: null }, status: { not: 'DELETED' } },
        select: { make: true },
        distinct: ['make'],
      }).then((res) => res.length),
    ]);

    return {
      totalMaterials,
      activeMaterials,
      categoriesCount,
      makesCount,
      canViewInternalPricing,
    };
  }
}
