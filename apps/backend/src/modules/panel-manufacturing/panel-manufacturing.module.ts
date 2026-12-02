import { Module } from '@nestjs/common';
import { PanelManufacturingController } from './panel-manufacturing.controller';
import { PanelManufacturingService } from './panel-manufacturing.service';
import { BoosterPumpCalculatorService } from './booster-pump-calculator.service';
import { CalculationEngineService } from './calculation-engine.service';
import { BomGeneratorService } from './bom-generator.service';
import { PrismaService } from '../../core/database/prisma.service';
import { SequenceService } from '../../core/database/sequence.service';

@Module({
  controllers: [PanelManufacturingController],
  providers: [
    PanelManufacturingService,
    BoosterPumpCalculatorService,
    CalculationEngineService,
    BomGeneratorService,
    PrismaService,
    SequenceService,
  ],
  exports: [
    PanelManufacturingService,
    BoosterPumpCalculatorService,
    CalculationEngineService,
    BomGeneratorService,
  ],
})
export class PanelManufacturingModule {}
