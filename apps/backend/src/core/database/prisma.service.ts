import { Injectable, Logger, OnModuleInit, OnModuleDestroy } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';

@Injectable()
export class PrismaService extends PrismaClient implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(PrismaService.name);
  private static instance: PrismaService | null = null;
  private static isConnected = false;
  private static connectPromise: Promise<void> | null = null;

  constructor() {
    if (PrismaService.instance) {
      return PrismaService.instance;
    }
    super();
    PrismaService.instance = this;

    // Resilient PgBouncer retry middleware
    this.$use(async (params, next) => {
      let retries = 3;
      while (retries > 0) {
        try {
          return await next(params);
        } catch (error: any) {
          retries--;
          const msg = error?.message || '';
          const isNetworkError =
            msg.includes("Can't reach database server") ||
            msg.includes('pool timeout') ||
            msg.includes('Connection lost') ||
            msg.includes('connection closed') ||
            msg.includes('P1001');
          if (isNetworkError && retries > 0) {
            await new Promise((resolve) => setTimeout(resolve, 1000));
            continue;
          }
          throw error;
        }
      }
    });
  }

  async onModuleInit() {
    if (PrismaService.isConnected) {
      return;
    }

    if (PrismaService.connectPromise) {
      await PrismaService.connectPromise;
      return;
    }

    PrismaService.connectPromise = (async () => {
      let retries = 5;
      while (retries > 0) {
        try {
          this.logger.log('Connecting to database...');
          await this.$connect();
          PrismaService.isConnected = true;
          this.logger.log('✔ Connected to database successfully.');
          return;
        } catch (err: any) {
          retries--;
          this.logger.warn(`Database connection attempt failed (${err.message}). Retries left: ${retries}`);
          if (retries === 0) {
            this.logger.error('Failed to connect to database after all retries. The server will start, but database requests may fail until connection is restored.');
            return;
          }
          await new Promise((r) => setTimeout(r, 2000));
        }
      }
    })();

    await PrismaService.connectPromise;
  }

  async onModuleDestroy() {
    if (PrismaService.isConnected) {
      PrismaService.isConnected = false;
      PrismaService.connectPromise = null;
      await this.$disconnect();
    }
  }
}
