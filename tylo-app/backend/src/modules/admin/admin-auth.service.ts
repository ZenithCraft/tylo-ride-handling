import { Injectable, Logger, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import * as argon2 from 'argon2';
import { ActorType } from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';
import type { AppConfig } from '../../config/configuration';

@Injectable()
export class AdminAuthService {
  private readonly logger = new Logger(AdminAuthService.name);
  /** argon2id hash of a random value — never matches, keeps timing flat. */
  private readonly dummyHash = argon2.hash('__no_such_user__', { type: argon2.argon2id });

  constructor(
    private readonly prisma: PrismaService,
    private readonly jwt: JwtService,
    private readonly config: ConfigService<AppConfig, true>,
  ) {}

  async login(email: string, password: string, ip?: string) {
    const admin = await this.prisma.adminUser.findUnique({
      where: { email: email.trim().toLowerCase() },
    });

    // Verify against a dummy hash when the user is absent so response time
    // does not reveal which email addresses exist.
    const hash = admin?.passwordHash ?? (await this.dummyHash);
    const ok = await argon2.verify(hash, password).catch(() => false);

    if (!admin || !ok || admin.disabledAt) {
      throw new UnauthorizedException({
        code: 'INVALID_CREDENTIALS',
        message: 'Email or password is incorrect.',
      });
    }

    const accessToken = await this.jwt.signAsync(
      { sub: admin.id, typ: 'admin', role: admin.role },
      { secret: this.config.get('JWT_ACCESS_SECRET', { infer: true }), expiresIn: '8h' },
    );

    await this.prisma.$transaction([
      this.prisma.adminUser.update({
        where: { id: admin.id },
        data: { lastLoginAt: new Date() },
      }),
      this.prisma.auditLog.create({
        data: {
          actorType: ActorType.admin,
          actorId: admin.id,
          action: 'admin.login',
          entity: 'AdminUser',
          entityId: admin.id,
          ip,
        },
      }),
    ]);

    return {
      accessToken,
      admin: { id: admin.id, email: admin.email, name: admin.name, role: admin.role },
    };
  }

  static hashPassword(password: string): Promise<string> {
    return argon2.hash(password, { type: argon2.argon2id });
  }
}
