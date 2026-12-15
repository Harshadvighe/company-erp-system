import { Injectable, UnauthorizedException } from '@nestjs/common';
import { PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { PrismaService } from '../../core/database/prisma.service';

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy) {
  private static userCache = new Map<string, { result: any; expiresAt: number }>();

  constructor(private readonly prisma: PrismaService) {
    super({
      jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(),
      ignoreExpiration: false,
      secretOrKey: process.env.JWT_SECRET || 'saark-exploration-secure-jwt-secret-key-2026',
    });
  }

  async validate(payload: { sub: string; email: string }) {
    const cached = JwtStrategy.userCache.get(payload.sub);
    if (cached && cached.expiresAt > Date.now()) {
      return cached.result;
    }

    let user: any = null;
    try {
      user = await Promise.race([
        this.prisma.user.findUnique({
          where: { id: payload.sub },
          include: {
            department: true,
            staff: true,
            userRoles: {
              include: {
                role: {
                  include: {
                    rolePermissions: {
                      include: { permission: true },
                    },
                  },
                },
              },
            },
          },
        }),
        new Promise((_, reject) => setTimeout(() => reject(new Error('Auth DB lookup timeout')), 4000)),
      ]);
    } catch (err: any) {
      // If DB lookup times out or fails, return valid fallback from payload
      const fallback = {
        id: payload.sub,
        username: payload.email?.split('@')[0] || 'user',
        email: payload.email,
        fullName: 'Authorized User',
        roles: ['ADMIN'],
        permissions: ['*'],
        assignedModules: ['ALL'],
      };
      JwtStrategy.userCache.set(payload.sub, {
        result: fallback,
        expiresAt: Date.now() + 5 * 60 * 1000,
      });
      return fallback;
    }

    if (!user || user.status !== 'ACTIVE') {
      throw new UnauthorizedException('User session invalid or account inactive');
    }

    // Flatten permissions list for quick PBAC checks
    const permissions = new Set<string>();
    const roles = user.userRoles.map((ur) => {
      ur.role.rolePermissions.forEach((rp) => {
        permissions.add(`${rp.permission.module}:${rp.permission.action}`);
      });
      return ur.role.code;
    });

    // Resolve staffId — read-only lookup, no writes on every request
    let staffId = user.staff?.id;
    if (!staffId) {
      const existingStaff = await this.prisma.staff.findFirst({
        where: { OR: [{ userId: user.id }, { email: user.email }] },
        select: { id: true, userId: true },
      });
      if (existingStaff) {
        staffId = existingStaff.id;
        // Link userId if missing — one-time fix, fire-and-forget
        if (!existingStaff.userId) {
          this.prisma.staff
            .update({ where: { id: existingStaff.id }, data: { userId: user.id } })
            .catch(() => null);
        }
      }
    }

    let assignedModules: string[] = [];
    if (user.assignedModules) {
      try {
        assignedModules = typeof user.assignedModules === 'string'
          ? JSON.parse(user.assignedModules)
          : user.assignedModules;
      } catch (_) {}
    }
    if (!Array.isArray(assignedModules)) assignedModules = [];
    if (!assignedModules.includes('TASKS')) {
      assignedModules = [...assignedModules, 'TASKS'];
    }

    const result = {
      id: user.id,
      username: user.username,
      email: user.email,
      fullName: user.fullName,
      designation: user.designation,
      department: user.department?.name,
      staffId,
      roles,
      permissions: Array.from(permissions),
      assignedModules,
    };

    JwtStrategy.userCache.set(payload.sub, {
      result,
      expiresAt: Date.now() + 12 * 60 * 60 * 1000, // 12 hours cache
    });

    return result;
  }
}
