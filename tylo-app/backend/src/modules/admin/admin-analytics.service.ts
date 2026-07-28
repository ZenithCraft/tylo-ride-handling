import { Injectable } from '@nestjs/common';
import { DocumentStatus, PreregStatus } from '@prisma/client';

import { PrismaService } from '../../common/prisma/prisma.service';

@Injectable()
export class AdminAnalyticsService {
  constructor(private readonly prisma: PrismaService) {}

  async overview() {
    const since30 = new Date(Date.now() - 30 * 86_400_000);
    const since7 = new Date(Date.now() - 7 * 86_400_000);

    const [total, submitted, approved, last7, last30, byStatus, byCity, funnel, topReferrers] =
      await Promise.all([
        this.prisma.preregistration.count({ where: { account: { deletedAt: null } } }),
        this.prisma.preregistration.count({ where: { submittedAt: { not: null } } }),
        this.prisma.preregistration.count({ where: { status: PreregStatus.approved } }),
        this.prisma.preregistration.count({ where: { createdAt: { gte: since7 } } }),
        this.prisma.preregistration.count({ where: { createdAt: { gte: since30 } } }),
        this.prisma.preregistration.groupBy({ by: ['status'], _count: { _all: true } }),
        this.prisma.preregistration.groupBy({ by: ['cityId'], _count: { _all: true } }),
        this.completionFunnel(),
        this.topReferrers(),
      ]);

    const cities = await this.prisma.city.findMany({
      select: { id: true, name: true, state: true },
    });
    const cityName = new Map(cities.map((c) => [c.id, `${c.name}, ${c.state}`]));

    return {
      totals: {
        registrations: total,
        submitted,
        approved,
        last7Days: last7,
        last30Days: last30,
        completionRate: total ? Math.round((submitted / total) * 1000) / 10 : 0,
      },
      byStatus: byStatus.map((s) => ({ status: s.status, count: s._count._all })),
      byCity: byCity
        .map((c) => ({
          city: c.cityId ? (cityName.get(c.cityId) ?? 'Unknown') : 'Not set',
          count: c._count._all,
        }))
        .sort((a, b) => b.count - a.count),
      funnel,
      topReferrers,
    };
  }

  /** Daily sign-ups and submissions, zero-filled so the chart has no gaps. */
  async timeseries(days = 30) {
    const since = new Date(Date.now() - days * 86_400_000);

    const rows = await this.prisma.$queryRaw<
      Array<{ day: Date; created: bigint; submitted: bigint }>
    >`
      SELECT d::date AS day,
             COUNT(c.id) AS created,
             COUNT(s.id) AS submitted
      FROM generate_series(${since}::date, CURRENT_DATE, '1 day') AS d
      LEFT JOIN preregistrations c ON c."createdAt"::date   = d::date
      LEFT JOIN preregistrations s ON s."submittedAt"::date = d::date
      GROUP BY d
      ORDER BY d ASC
    `;

    return rows.map((r) => ({
      date: r.day.toISOString().slice(0, 10),
      created: Number(r.created),
      submitted: Number(r.submitted),
    }));
  }

  /**
   * Where drivers stop. This is the first question the client will ask —
   * "how many drop out at document upload?"
   */
  private async completionFunnel() {
    const [started, personal, vehicle, documents, submitted] = await Promise.all([
      this.prisma.preregistration.count(),
      this.prisma.preregistration.count({ where: { firstName: { not: null } } }),
      this.prisma.vehicle.count(),
      this.prisma.preregistration.count({
        where: { documents: { some: { status: { not: DocumentStatus.missing } } } },
      }),
      this.prisma.preregistration.count({ where: { submittedAt: { not: null } } }),
    ]);

    return [
      { step: 'account_created', count: started },
      { step: 'personal_info', count: personal },
      { step: 'vehicle_info', count: vehicle },
      { step: 'documents_started', count: documents },
      { step: 'submitted', count: submitted },
    ];
  }

  private async topReferrers(limit = 10) {
    const rows = await this.prisma.referralCode.findMany({
      include: {
        _count: { select: { redemptions: true } },
        account: {
          select: { preregistration: { select: { firstName: true, lastName: true } } },
        },
      },
      orderBy: { redemptions: { _count: 'desc' } },
      take: limit,
    });

    return rows
      .filter((r) => r._count.redemptions > 0)
      .map((r) => ({
        code: r.code,
        name:
          [r.account.preregistration?.firstName, r.account.preregistration?.lastName]
            .filter(Boolean)
            .join(' ') || null,
        invited: r._count.redemptions,
      }));
  }
}
