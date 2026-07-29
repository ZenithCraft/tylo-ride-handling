/**
 * Integration tests for the HTTP surface.
 *
 * Prisma is mocked, so these run without a database, but everything else is
 * real: the DI graph, the global guards, validation, versioning and the error
 * envelope. That is deliberately the part most likely to be wrong and least
 * likely to be caught by unit tests — a missing provider or an accidentally
 * public admin route only shows up when the module actually boots.
 */
process.env.NODE_ENV = 'test';
process.env.DATABASE_URL = 'postgresql://tylo:tylo@localhost:5432/tylo';
process.env.JWT_ACCESS_SECRET = 'test-secret-that-is-at-least-32-chars-long';
process.env.JWT_REFRESH_SECRET = 'other-test-secret-at-least-32-chars-long!!';
process.env.S3_BUCKET = 'tylo-test';
process.env.MIN_APP_VERSION = '1.0.0';

import { INestApplication } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { Test } from '@nestjs/testing';
import request from 'supertest';

import { AppModule } from './app.module';
import { configureApp } from './bootstrap';
import { loadConfiguration } from './config/configuration';
import { PrismaService } from './common/prisma/prisma.service';

const CITIES = [
  { id: 'c1', name: 'Miami-Dade', state: 'FL', slug: 'miami-dade' },
  { id: 'c2', name: 'Broward', state: 'FL', slug: 'broward' },
];

const prismaMock = {
  $connect: jest.fn().mockResolvedValue(undefined),
  $disconnect: jest.fn().mockResolvedValue(undefined),
  $queryRaw: jest.fn().mockResolvedValue([{ '?column?': 1 }]),
  city: { findMany: jest.fn().mockResolvedValue(CITIES) },
  otpChallenge: {
    count: jest.fn().mockResolvedValue(0),
    updateMany: jest.fn().mockResolvedValue({ count: 0 }),
    create: jest.fn().mockResolvedValue({}),
    findFirst: jest.fn().mockResolvedValue(null),
    deleteMany: jest.fn().mockResolvedValue({ count: 0 }),
  },
  account: { findFirst: jest.fn(), findUnique: jest.fn(), findMany: jest.fn() },
  adminUser: { findUnique: jest.fn().mockResolvedValue(null) },
  preregistration: { findUnique: jest.fn(), count: jest.fn() },
  document: { findMany: jest.fn().mockResolvedValue([]) },
};

describe('TYLO API (integration)', () => {
  let app: INestApplication;
  let jwt: JwtService;
  const http = () => request(app.getHttpServer());

  beforeAll(async () => {
    const moduleRef = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(PrismaService)
      .useValue(prismaMock)
      .compile();

    app = configureApp(moduleRef.createNestApplication(), loadConfiguration());
    await app.init();
    jwt = app.get(JwtService);
  });

  afterAll(async () => {
    await app?.close();
  });

  // If the module graph is broken — a missing provider, a circular import —
  // beforeAll throws and every test below fails. That is the point.
  it('boots the whole application graph', () => {
    expect(app).toBeDefined();
  });

  describe('health', () => {
    it('serves liveness outside the /api prefix', async () => {
      const res = await http().get('/health').expect(200);
      expect(res.body.status).toBe('ok');
    });

    it('reports readiness from the database', async () => {
      await http().get('/health/ready').expect(200);
      expect(prismaMock.$queryRaw).toHaveBeenCalled();
    });
  });

  describe('public routes', () => {
    it('lists cities without a token', async () => {
      const res = await http().get('/api/v1/cities').expect(200);
      expect(res.body).toHaveLength(2);
      expect(res.body[0].name).toBe('Miami-Dade');
    });
  });

  describe('authentication', () => {
    it.each([
      ['/api/v1/preregistration/me', 'driver'],
      ['/api/v1/account/me', 'driver'],
      ['/api/v1/referrals/me', 'driver'],
      ['/api/v1/documents', 'driver'],
      ['/api/v1/admin/preregistrations', 'admin'],
      ['/api/v1/admin/analytics/overview', 'admin'],
      ['/api/v1/admin/broadcasts', 'admin'],
    ])('rejects %s without a token', async (path) => {
      await http().get(path).expect(401);
    });

    it('rejects a driver token on an admin route', async () => {
      // Signed with the correct secret but typ:'access', not 'admin' — the
      // one mistake that would quietly hand drivers the admin API.
      const token = await jwt.signAsync(
        { sub: '00000000-0000-4000-8000-000000000000', typ: 'access' },
        { secret: process.env.JWT_ACCESS_SECRET as string, expiresIn: '5m' },
      );

      await http()
        .get('/api/v1/admin/preregistrations')
        .set('Authorization', `Bearer ${token}`)
        .expect(401);
    });
  });

  describe('validation', () => {
    it('rejects a malformed phone number', async () => {
      const res = await http()
        .post('/api/v1/auth/otp/request')
        .send({ channel: 'phone', destination: 'not-a-phone' })
        .expect(400);

      expect(res.body.code).toBe('INVALID_PHONE');
    });

    it('rejects an unknown channel', async () => {
      const res = await http()
        .post('/api/v1/auth/otp/request')
        .send({ channel: 'carrier-pigeon', destination: '+13055551234' })
        .expect(400);

      expect(res.body.code).toBe('BAD_REQUEST');
      expect(res.body.details).toBeDefined();
    });

    it('strips unknown properties rather than trusting them', async () => {
      const res = await http()
        .post('/api/v1/auth/otp/request')
        .send({ channel: 'phone', destination: '+13055551234', isAdmin: true })
        .expect(400);

      // forbidNonWhitelisted — an injected field is an error, not ignored.
      expect(res.body.statusCode).toBe(400);
    });
  });

  describe('forced upgrade', () => {
    it('refuses a client below MIN_APP_VERSION', async () => {
      const res = await http()
        .get('/api/v1/cities')
        .set('x-app-version', '0.9.0')
        .expect(426);

      expect(res.body.code).toBe('UPGRADE_REQUIRED');
      expect(res.body.details.minimumVersion).toBe('1.0.0');
    });

    it('admits a current client', async () => {
      await http().get('/api/v1/cities').set('x-app-version', '1.2.0').expect(200);
    });

    it('admits a request with no version header at all', async () => {
      await http().get('/api/v1/cities').expect(200);
    });
  });

  describe('error envelope', () => {
    it('always carries a code and a correlatable request id', async () => {
      const res = await http().get('/api/v1/preregistration/me').expect(401);

      expect(res.body).toMatchObject({ statusCode: 401, code: expect.any(String) });
      expect(res.headers['x-request-id']).toBeDefined();
      expect(res.body.requestId).toBe(res.headers['x-request-id']);
    });

    it('echoes a caller-supplied request id', async () => {
      const res = await http()
        .get('/api/v1/cities')
        .set('x-request-id', 'trace-me-123')
        .expect(200);

      expect(res.headers['x-request-id']).toBe('trace-me-123');
    });
  });
});
