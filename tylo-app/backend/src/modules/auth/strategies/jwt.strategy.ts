import { Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { AccountStatus } from '@prisma/client';

import { PrismaService } from '../../../common/prisma/prisma.service';
import type { AppConfig } from '../../../config/configuration';
import type { AuthenticatedUser } from '../decorators/current-user.decorator';

interface JwtPayload {
  sub: string;
  typ: string;
}

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy, 'jwt') {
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

  async validate(payload: JwtPayload): Promise<AuthenticatedUser> {
    // An admin token must never authenticate a driver route.
    if (payload.typ !== 'access') {
      throw new UnauthorizedException({ code: 'WRONG_TOKEN_TYPE' });
    }

    // A deleted or suspended account loses access immediately, rather than
    // when its 15-minute access token happens to expire.
    const account = await this.prisma.account.findUnique({
      where: { id: payload.sub },
      select: { id: true, status: true, deletedAt: true },
    });

    if (!account || account.deletedAt || account.status !== AccountStatus.active) {
      throw new UnauthorizedException({ code: 'ACCOUNT_UNAVAILABLE' });
    }

    return { accountId: account.id };
  }
}
