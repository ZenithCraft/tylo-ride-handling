import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { ConfigService } from '@nestjs/config';
import { AuthGuard, PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { AdminRole } from '@prisma/client';
import type { Request } from 'express';

import { PrismaService } from '../../common/prisma/prisma.service';
import type { AppConfig } from '../../config/configuration';

export interface AuthenticatedAdmin {
  adminId: string;
  role: AdminRole;
}

/** Populated by AdminJwtStrategy.validate(). */
type AdminRequest = Request & { user?: AuthenticatedAdmin };

export const CurrentAdmin = createParamDecorator(
  (_d: unknown, ctx: ExecutionContext): AuthenticatedAdmin =>
    ctx.switchToHttp().getRequest<Required<AdminRequest>>().user,
);

export const ROLES_KEY = 'adminRoles';
export const Roles = (...roles: AdminRole[]) => SetMetadata(ROLES_KEY, roles);

@Injectable()
export class AdminJwtStrategy extends PassportStrategy(Strategy, 'admin-jwt') {
  constructor(
    config: ConfigService<AppConfig, true>,
    private readonly prisma: PrismaService,
  ) {
    super({
      jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(),
      ignoreExpiration: false,
      secretOrKey: config.get('JWT_ACCESS_SECRET', { infer: true }),
    });
  }

  async validate(payload: {
    sub: string;
    typ: string;
    role: AdminRole;
  }): Promise<AuthenticatedAdmin> {
    // A driver's access token must never authenticate an admin route.
    if (payload.typ !== 'admin') throw new UnauthorizedException({ code: 'NOT_ADMIN' });

    const admin = await this.prisma.adminUser.findUnique({
      where: { id: payload.sub },
      select: { id: true, role: true, disabledAt: true },
    });
    if (!admin || admin.disabledAt) {
      throw new UnauthorizedException({ code: 'ADMIN_DISABLED' });
    }

    // Role is read from the database, not the token, so a demotion or
    // revocation takes effect before the 8-hour token expires.
    return { adminId: admin.id, role: admin.role };
  }
}

@Injectable()
export class AdminGuard extends AuthGuard('admin-jwt') {}

@Injectable()
export class RolesGuard implements CanActivate {
  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const required = this.reflector.getAllAndOverride<AdminRole[]>(ROLES_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);
    if (!required?.length) return true;

    const admin = context.switchToHttp().getRequest<AdminRequest>().user;
    if (!admin || !required.includes(admin.role)) {
      throw new ForbiddenException({
        code: 'INSUFFICIENT_ROLE',
        message: 'Your role does not permit this action.',
      });
    }
    return true;
  }
}
