import { Injectable, OnModuleInit, OnModuleDestroy, Logger } from '@nestjs/common';
import { PrismaClient } from '@prisma/client';

@Injectable()
export class PrismaService extends PrismaClient implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(PrismaService.name);
  private static instance: PrismaService | null = null;
  private static isConnected = false;

  constructor() {
    if (PrismaService.instance) {
      return PrismaService.instance;
    }

    let dbUrl = process.env.DATABASE_URL || '';
    if (dbUrl) {
      // Supabase pooler on port 5432 (session mode) has a hard cap of 15 connections total across all clients.
      // Automatically route application queries to port 6543 (transaction mode pooler) which supports
      // hundreds of concurrent clients and eliminates EMAXCONNSESSION errors completely.
      if (dbUrl.includes('.pooler.supabase.com:5432')) {
        dbUrl = dbUrl.replace('.pooler.supabase.com:5432', '.pooler.supabase.com:6543');
      }

      if (dbUrl.includes(':6543') && !dbUrl.includes('pgbouncer=true')) {
        const sep = dbUrl.includes('?') ? '&' : '?';
        dbUrl = `${dbUrl}${sep}pgbouncer=true`;
      }

      if (/connection_limit=\d+/.test(dbUrl)) {
        dbUrl = dbUrl.replace(/connection_limit=\d+/, 'connection_limit=15');
      } else {
        const sep = dbUrl.includes('?') ? '&' : '?';
        dbUrl = `${dbUrl}${sep}connection_limit=15`;
      }

      if (!dbUrl.includes('connect_timeout=')) {
        const sep = dbUrl.includes('?') ? '&' : '?';
        dbUrl = `${dbUrl}${sep}connect_timeout=30`;
      }

      if (!dbUrl.includes('pool_timeout=')) {
        const sep = dbUrl.includes('?') ? '&' : '?';
        dbUrl = `${dbUrl}${sep}pool_timeout=30`;
      }

      if (!dbUrl.includes('sslmode=')) {
        const sep = dbUrl.includes('?') ? '&' : '?';
        dbUrl = `${dbUrl}${sep}sslmode=require`;
      }
    }

    super(
      dbUrl
        ? {
            datasources: {
              db: {
                url: dbUrl,
              },
            },
          }
        : undefined,
    );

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

    this.$connect()
      .then(() => {
        PrismaService.isConnected = true;
        this.logger.log('✅ Connected to database successfully');
      })
      .catch((err: any) => {
        this.logger.warn(`⚠️ Database connection notice: ${err?.message || err}. Queries will retry automatically.`);
      });
  }

  async onModuleDestroy() {
    if (PrismaService.isConnected) {
      PrismaService.isConnected = false;
      await this.$disconnect();
    }
  }
}
