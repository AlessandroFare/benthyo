import { Injectable, BadRequestException, NotFoundException, ForbiddenException } from '@nestjs/common';
import { SupabaseService } from '../database/supabase.service';
import { Operator, OperatorDiveSite, OperatorUser, UserProfile } from '../database/database.types';
import { assertNoError } from '../common/utils/supabase-error.util';
import { paginated, PaginatedResult } from '../common/dto/pagination.dto';
import { toGeoJsonPoint } from '../common/utils/geo.util';

/**
 * Per-tier resource caps (README "Subscriptions & billing"). Enforced
 * server-side here; the DB trigger added in migration 045 is the
 * second line of defense for direct PostgREST writes.
 */
const TIER_SITE_LIMIT: Record<string, number> = { free: 3, starter: 10, pro: 100 };
const TIER_TEAM_LIMIT: Record<string, number> = { free: 1, starter: 5, pro: 20 };
import {
  CreateOperatorDto,
  LinkDiveSiteDto,
  ListOperatorCustomersDto,
  ListOperatorSpeciesDto,
  ListOperatorsDto,
  LogCustomerDiveDto,
  OperatorAnalyticsQueryDto,
  UpdateOperatorDto,
  InviteOperatorUserDto,
} from './dto/operator.dto';

/** A team member as the dashboard lists them: operator_users plus the name
 *  and email that live in users / auth.users. */
export interface OperatorMember extends OperatorUser {
  id: string;
  email: string | null;
  full_name: string | null;
  username: string | null;
}

export interface OperatorKpis {
  total_customers: number;
  dives_in_window: number;
  active_sites: number;
  top_species: Array<{
    species_id: string;
    common_name: string | null;
    scientific_name: string;
    sighting_count: number;
  }> | null;
}

export interface OperatorDivesByMonth {
  month: string;
  count: number;
}

@Injectable()
export class OperatorsService {
  constructor(private readonly supabase: SupabaseService) {}

  async list(
    token: string | undefined,
    query: ListOperatorsDto,
  ): Promise<PaginatedResult<Operator>> {
    const client = token
      ? this.supabase.createClient(token)
      : this.supabase.anonClient();

    let builder = client.from('operators').select('*', { count: 'exact' });

    if (query.country_code) builder = builder.eq('country_code', query.country_code);
    if (query.operator_type) builder = builder.eq('operator_type', query.operator_type);

    const result = await builder
      .order('name')
      .range(query.offset, query.offset + query.limit - 1);

    if (result.error) {
      assertNoError(result);
    }

    return paginated(
      (result.data ?? []) as Operator[],
      result.count ?? 0,
      query.page,
      query.limit,
    );
  }

  async getBySlug(token: string | undefined, slug: string): Promise<Operator> {
    const client = token
      ? this.supabase.createClient(token)
      : this.supabase.anonClient();

    const operator = assertNoError(
      await client.from('operators').select('*').eq('slug', slug).maybeSingle(),
    );

    if (!operator) {
      throw new NotFoundException(`Operator "${slug}" not found`);
    }

    return operator as Operator;
  }

  async create(token: string, userId: string, dto: CreateOperatorDto): Promise<Operator> {
    const client = this.supabase.createClient(token);

    const row: Record<string, unknown> = {
      name: dto.name,
      slug: dto.slug,
      description: dto.description ?? null,
      website: dto.website ?? null,
      email: dto.email ?? null,
      phone: dto.phone ?? null,
      address: dto.address ?? null,
      country_code: dto.country_code ?? null,
      operator_type: dto.operator_type,
    };

    if (dto.lat !== undefined && dto.lng !== undefined) {
      row.location = toGeoJsonPoint(dto.lat, dto.lng);
    }

    const operator = assertNoError(
      await client.from('operators').insert(row).select('*').single(),
    ) as Operator;

    assertNoError(
      await client.from('operator_users').insert({
        operator_id: operator.id,
        user_id: userId,
        role: 'owner',
        accepted_at: new Date().toISOString(),
      }),
    );

    return operator;
  }

  async update(token: string, operatorId: string, dto: UpdateOperatorDto): Promise<Operator> {
    const client = this.supabase.createClient(token);

    return assertNoError(
      await client
        .from('operators')
        .update(dto)
        .eq('id', operatorId)
        .select('*')
        .single(),
    ) as Operator;
  }

  async getMembers(token: string, operatorId: string): Promise<OperatorMember[]> {
    const client = this.supabase.createClient(token);

    const rows = assertNoError(
      await client
        .from('operator_users')
        .select('*, user:users(id, username, full_name)')
        .eq('operator_id', operatorId)
        .order('invited_at'),
    ) as Array<OperatorUser & { user: Pick<UserProfile, 'id' | 'username' | 'full_name'> | null }>;

    // operator_users stores no name or email, so the dashboard's team table
    // would list blank rows. Emails live in auth.users, reachable only with
    // the service role (same approach as the waiver signer lookup).
    const admin = this.supabase.serviceRole();
    return Promise.all(
      rows.map(async ({ user, ...row }) => {
        let email: string | null = null;
        try {
          email = (await admin.auth.admin.getUserById(row.user_id)).data?.user?.email ?? null;
        } catch {
          // A deployment without the service-role key still lists the member.
        }
        return {
          ...row,
          id: row.user_id,
          email,
          full_name: user?.full_name ?? null,
          username: user?.username ?? null,
        };
      }),
    );
  }

  /**
   * Enforce a per-tier row cap before an INSERT. Reads the operator's
   * current tier and the live row count for `table`; throws 403 when the
   * new row would exceed the cap. RLS already scopes the count to the
   * caller's operator.
   */
  private async assertUnderTierLimit(
    // eslint-disable-next-line @typescript-eslint/no-explicit-any
    client: any,
    operatorId: string,
    table: 'operator_dive_sites' | 'operator_users',
    limits: Record<string, number>,
    label: string,
  ): Promise<void> {
    const op = assertNoError(
      await client
        .from('operators')
        .select('subscription_tier')
        .eq('id', operatorId)
        .maybeSingle(),
    ) as { subscription_tier: string | null } | null;
    const tier = (op?.subscription_tier ?? 'free') as string;
    const cap = limits[tier] ?? limits['free'];

    const { count, error } = await client
      .from(table)
      .select('*', { count: 'exact', head: true })
      .eq('operator_id', operatorId);
    if (error) assertNoError({ data: null, error });

    if ((count ?? 0) >= cap) {
      throw new ForbiddenException(
        `${label} limit reached for the ${tier} tier (${cap}). Upgrade to add more.`,
      );
    }
  }

  async inviteMember(
    token: string,
    operatorId: string,
    dto: InviteOperatorUserDto,
  ): Promise<OperatorUser> {
    const client = this.supabase.createClient(token);

    await this.assertUnderTierLimit(
      client,
      operatorId,
      'operator_users',
      TIER_TEAM_LIMIT,
      'Team member',
    );

    return assertNoError(
      await client
        .from('operator_users')
        .insert({
          operator_id: operatorId,
          user_id: dto.user_id,
          role: dto.role,
        })
        .select('*')
        .single(),
    ) as OperatorUser;
  }

  async getSites(token: string, operatorId: string): Promise<Record<string, unknown>[]> {
    const client = this.supabase.createClient(token);
    const links = assertNoError(
      await client
        .from('operator_dive_sites')
        .select('operator_id, dive_site_id, is_primary, added_at, dive_sites(*)')
        .eq('operator_id', operatorId)
        .order('added_at', { ascending: false }),
    ) as Array<Record<string, unknown>>;
    // Batch the per-site sighting counts into a single query instead of
    // one round-trip per linked site (the previous loop was an N+1; the
    // SECURITY_AUDIT P-1 "single-query rewrite" had regressed). We sum
    // sighting_count per dive_site_id in memory after one IN() fetch.
    const siteIds = links.map((l) => l.dive_site_id as string);
    const countBySite = new Map<string, number>();
    if (siteIds.length > 0) {
      const stats = assertNoError(
        await client
          .from('species_dive_site_stats')
          .select('dive_site_id, sighting_count')
          .in('dive_site_id', siteIds),
      ) as Array<{ dive_site_id: string; sighting_count: number }>;
      for (const row of stats) {
        countBySite.set(
          row.dive_site_id,
          (countBySite.get(row.dive_site_id) ?? 0) + row.sighting_count,
        );
      }
    }

    return links.map((link) => {
      const site = link.dive_sites as Record<string, unknown>;
      return {
        id: link.dive_site_id,
        dive_site_id: link.dive_site_id,
        name: site.name,
        region: site.region,
        country_code: site.country_code,
        depth_max: site.depth_max,
        difficulty: site.difficulty,
        is_primary: link.is_primary,
        sighting_count: countBySite.get(link.dive_site_id as string) ?? 0,
        added_at: link.added_at,
      };
    });
  }

  async linkSite(
    token: string,
    operatorId: string,
    dto: LinkDiveSiteDto,
  ): Promise<OperatorDiveSite> {
    const client = this.supabase.createClient(token);

    await this.assertUnderTierLimit(
      client,
      operatorId,
      'operator_dive_sites',
      TIER_SITE_LIMIT,
      'Dive site',
    );

    return assertNoError(
      await client
        .from('operator_dive_sites')
        .insert({
          operator_id: operatorId,
          dive_site_id: dto.dive_site_id,
          is_primary: dto.is_primary,
        })
        .select('*')
        .single(),
    ) as OperatorDiveSite;
  }

  async unlinkSite(
    token: string,
    operatorId: string,
    diveSiteId: string,
  ): Promise<{ deleted: true }> {
    const client = this.supabase.createClient(token);

    assertNoError(
      await client
        .from('operator_dive_sites')
        .delete()
        .eq('operator_id', operatorId)
        .eq('dive_site_id', diveSiteId),
    );

    return { deleted: true };
  }

  async getKpis(
    token: string,
    operatorId: string,
    query: OperatorAnalyticsQueryDto,
  ): Promise<OperatorKpis> {
    const client = this.supabase.createClient(token);

    const kpis = assertNoError(
      await client.rpc('operator_kpis', {
        p_operator_id: operatorId,
        p_window_days: query.window_days,
      }),
    );

    return kpis as OperatorKpis;
  }

  async getDivesByMonth(
    token: string,
    operatorId: string,
  ): Promise<OperatorDivesByMonth[]> {
    const client = this.supabase.createClient(token);
    return assertNoError(
      await client.rpc('operator_dives_by_month', {
        p_operator_id: operatorId,
      }),
    ) as OperatorDivesByMonth[];
  }

  async getMyOperator(token: string, userId: string): Promise<Operator & { role: string }> {
    const client = this.supabase.createClient(token);
    const membership = assertNoError(
      await client
        .from('operator_users')
        .select('role, operators(*)')
        .eq('user_id', userId)
        .limit(1)
        .maybeSingle(),
    ) as { role: string; operators: Operator } | null;
    if (!membership?.operators) {
      throw new NotFoundException('No operator profile linked to this account');
    }
    return { ...membership.operators, role: membership.role };
  }

  /**
   * Soft-delete the caller's primary operator. Goes through the
   * SECURITY DEFINER `soft_delete_row` RPC so the column-level RLS
   * policy on operators doesn't block the write. The caller's
   * operator-role guard must already have verified `role = owner`.
   */
  async softDeleteMyOperator(
    token: string,
    operatorId: string,
    reason?: string,
  ): Promise<{ soft_deleted: true; operator_id: string }> {
    const client = this.supabase.createClient(token);
    const { error } = await client.rpc('soft_delete_row', {
      p_table: 'operators',
      p_id: operatorId,
      p_reason: reason ?? 'user_requested',
    });
    assertNoError({ data: null, error });
    return { soft_deleted: true, operator_id: operatorId };
  }

  async getDashboardKpis(
    token: string,
    operatorId: string,
    windowDays = 30,
  ): Promise<Record<string, unknown>> {
    const client = this.supabase.createClient(token);
    const kpis = await this.getKpis(token, operatorId, { window_days: windowDays });
    const topSpecies = kpis.top_species?.[0];

    const monthStart = new Date();
    monthStart.setUTCDate(1);
    monthStart.setUTCHours(0, 0, 0, 0);
    const prevMonthStart = new Date(monthStart);
    prevMonthStart.setUTCMonth(prevMonthStart.getUTCMonth() - 1);

    const [divesBySiteResult, siteRowsResult, speciesRowsResult] = await Promise.all([
      client.rpc('operator_dives_by_site', { p_operator_id: operatorId }),
      client.from('operator_dive_sites').select('dive_site_id').eq('operator_id', operatorId),
      // The KPI RPC only returns the top 5 species; this one carries the
      // real distinct count in total_count.
      client.rpc('operator_species_ranked', {
        p_operator_id: operatorId,
        p_limit: 1,
        p_offset: 0,
        p_search: null,
      }),
    ]);

    const divesBySite = assertNoError(divesBySiteResult) as Array<{
      site_id: string;
      name: string;
      dive_count: number;
    }>;
    const topSite = divesBySite?.[0];
    const siteIds = (assertNoError(siteRowsResult) as Array<{ dive_site_id: string }>).map(
      (row) => row.dive_site_id,
    );
    const totalSpecies = Number(
      (assertNoError(speciesRowsResult) as Array<{ total_count?: number }>)[0]?.total_count ??
        kpis.top_species?.length ??
        0,
    );

    let totalSightings = 0;
    let sightingsThisMonth = 0;
    let sightingsLastMonth = 0;
    if (siteIds.length > 0) {
      const [all, current, previous] = await Promise.all([
        client
          .from('sightings')
          .select('id', { count: 'exact', head: true })
          .in('dive_site_id', siteIds),
        client
          .from('sightings')
          .select('id', { count: 'exact', head: true })
          .in('dive_site_id', siteIds)
          .gte('observed_at', monthStart.toISOString()),
        client
          .from('sightings')
          .select('id', { count: 'exact', head: true })
          .in('dive_site_id', siteIds)
          .gte('observed_at', prevMonthStart.toISOString())
          .lt('observed_at', monthStart.toISOString()),
      ]);
      totalSightings = all.count ?? 0;
      sightingsThisMonth = current.count ?? 0;
      sightingsLastMonth = previous.count ?? 0;
    }

    const sightingChangePct =
      sightingsLastMonth === 0
        ? sightingsThisMonth > 0
          ? 100
          : 0
        : Math.round(
            ((sightingsThisMonth - sightingsLastMonth) / sightingsLastMonth) * 100,
          );

    return {
      total_sites: kpis.active_sites,
      total_species: totalSpecies,
      total_sightings: totalSightings,
      total_customers: kpis.total_customers,
      sightings_this_month: sightingsThisMonth,
      sighting_change_pct: sightingChangePct,
      top_site: topSite
        ? { id: topSite.site_id, name: topSite.name, sighting_count: topSite.dive_count }
        : null,
      top_species: topSpecies
        ? {
            id: topSpecies.species_id,
            name: topSpecies.common_name ?? topSpecies.scientific_name,
            sighting_count: topSpecies.sighting_count,
          }
        : null,
    };
  }

  async getDashboardCharts(
    token: string,
    operatorId: string,
  ): Promise<Record<string, unknown>> {
    const client = this.supabase.createClient(token);
    const [byMonth, bySite] = await Promise.all([
      this.getDivesByMonth(token, operatorId),
      assertNoError(
        await client.rpc('operator_dives_by_site', { p_operator_id: operatorId }),
      ) as Array<{ name: string; dive_count: number }>,
    ]);
    return {
      sightings_trend: byMonth.map((row) => ({
        label: row.month.slice(0, 7),
        value: row.count,
      })),
      dives_by_site: (bySite ?? []).map((row) => ({
        label: row.name,
        value: row.dive_count,
      })),
    };
  }

  async getAnalyticsBundle(
    token: string,
    operatorId: string,
  ): Promise<Record<string, unknown>> {
    const client = this.supabase.createClient(token);
    const [heatmap, diversity, depthHistogram, retention] = await Promise.all([
      client.rpc('operator_activity_heatmap', { p_operator_id: operatorId }),
      client.rpc('operator_species_diversity', { p_operator_id: operatorId }),
      client.rpc('operator_depth_histogram', { p_operator_id: operatorId }),
      client.rpc('operator_customer_retention', { p_operator_id: operatorId }),
    ]);
    return {
      heatmap: assertNoError(heatmap) ?? [],
      diversity: assertNoError(diversity) ?? [],
      depth_histogram: (assertNoError(depthHistogram) ?? []).filter(
        (row: { depth_range: string }) => row.depth_range !== 'unknown',
      ),
      retention: assertNoError(retention) ?? [],
    };
  }

  async getCustomers(
    token: string,
    operatorId: string,
    query: ListOperatorCustomersDto,
  ): Promise<PaginatedResult<Record<string, unknown>>> {
    const client = this.supabase.createClient(token);
    const rows = assertNoError(
      await client.rpc('operator_customers', {
        p_operator_id: operatorId,
        p_limit: query.limit,
        p_offset: query.offset,
        p_search: query.q ?? null,
      }),
    ) as Array<Record<string, unknown>>;

    const total = rows.length > 0 ? Number(rows[0].total_count ?? 0) : 0;
    const data = rows.map((row) => {
      const fullName = String(row.full_name ?? '');
      const parts = fullName.trim().split(/\s+/);
      const firstName = parts[0] || String(row.username ?? 'Diver');
      const lastName = parts.length > 1 ? parts.slice(1).join(' ') : '';
      return {
        id: row.user_id,
        operator_id: operatorId,
        email: String(row.username ?? ''),
        first_name: firstName,
        last_name: lastName,
        certification_level: row.certification_level ?? null,
        total_dives: Number(row.operator_dive_count ?? 0),
        last_dive_at: row.last_dive_at ?? null,
        tags: [],
        created_at: row.last_dive_at ?? new Date().toISOString(),
        updated_at: row.last_dive_at ?? new Date().toISOString(),
      };
    });

    return paginated(data, total, query.page, query.limit);
  }

  async getSpeciesRanked(
    token: string,
    operatorId: string,
    query: ListOperatorSpeciesDto,
  ): Promise<PaginatedResult<Record<string, unknown>>> {
    const client = this.supabase.createClient(token);
    const rows = assertNoError(
      await client.rpc('operator_species_ranked', {
        p_operator_id: operatorId,
        p_limit: query.limit,
        p_offset: query.offset,
        p_search: query.q ?? null,
      }),
    ) as Array<Record<string, unknown>>;

    const total = rows.length > 0 ? Number(rows[0].total_count ?? 0) : 0;
    const data = rows.map((row) => ({
      id: row.species_id,
      scientific_name: row.scientific_name,
      common_name: row.common_name ?? null,
      family: row.family ?? null,
      sighting_count: Number(row.sighting_count ?? 0),
      site_count: Number(row.site_count ?? 0),
      last_seen_at: row.last_seen_at ?? null,
      conservation_status: row.conservation_status ?? null,
      photo_url: row.image_url ?? null,
    }));

    return paginated(data, total, query.page, query.limit);
  }

  /**
   * Customer detail for the operator. The caller's membership is checked
   * by `getMyOperator` in the controller; this method uses the service
   * role so it can read another user's dive logs, which RLS correctly
   * hides from operator members.
   */
  async getCustomerDetail(
    operatorId: string,
    customerId: string,
  ): Promise<Record<string, unknown>> {
    const admin = this.supabase.serviceRole();
    const siteRows = assertNoError(
      await admin
        .from('operator_dive_sites')
        .select('dive_site_id')
        .eq('operator_id', operatorId),
    ) as Array<{ dive_site_id: string }>;
    const siteIds = siteRows.map((row) => row.dive_site_id);

    const noRows = Promise.resolve({ data: [], error: null, count: 0 });
    const [userResult, divesResult, sightingsResult, noShowResult] = await Promise.all([
      admin
        .from('users')
        .select('id, username, full_name, certification_level, created_at, updated_at')
        .eq('id', customerId)
        .maybeSingle(),
      siteIds.length
        ? admin
            .from('dive_logs')
            .select(
              'id, dive_date, max_depth_m, duration_min, operator_id, logged_by_operator_id, verified_at, verified_by_operator_id, dive_sites(name)',
              { count: 'exact' },
            )
            .eq('user_id', customerId)
            .in('dive_site_id', siteIds)
            .order('dive_date', { ascending: false })
            .limit(20)
        : noRows,
      siteIds.length
        ? admin
            .from('sightings')
            .select(
              'species_id, observed_at, species(id, scientific_name, common_name)',
            )
            .eq('user_id', customerId)
            .in('dive_site_id', siteIds)
            .order('observed_at', { ascending: false })
            .limit(1000)
        : noRows,
      admin
        .from('bookings')
        .select('id', { count: 'exact', head: true })
        .eq('user_id', customerId)
        .eq('operator_id', operatorId)
        .not('no_show_at', 'is', null),
    ]);

    const user = assertNoError(userResult) as {
      id: string;
      username: string | null;
      full_name: string | null;
      certification_level: string | null;
      created_at: string;
      updated_at: string;
    } | null;
    if (!user) {
      throw new NotFoundException('Customer not found');
    }

    const dives = assertNoError(divesResult) as unknown as Array<{
      id: string;
      dive_date: string;
      max_depth_m: number | string;
      duration_min: number | string;
      operator_id: string | null;
      logged_by_operator_id: string | null;
      verified_at: string | null;
      verified_by_operator_id: string | null;
      dive_sites: { name: string } | null;
    }>;
    const sightings = assertNoError(sightingsResult) as unknown as Array<{
      species_id: string;
      observed_at: string;
      species: {
        id: string;
        scientific_name: string;
        common_name: string | null;
      } | null;
    }>;

    const speciesById = new Map<
      string,
      { id: string; name: string; sighting_count: number; last_seen_at: string }
    >();
    for (const row of sightings) {
      const existing = speciesById.get(row.species_id);
      if (existing) {
        existing.sighting_count += 1;
        if (row.observed_at > existing.last_seen_at) {
          existing.last_seen_at = row.observed_at;
        }
        continue;
      }
      speciesById.set(row.species_id, {
        id: row.species_id,
        name:
          row.species?.common_name ??
          row.species?.scientific_name ??
          'Unknown species',
        sighting_count: 1,
        last_seen_at: row.observed_at,
      });
    }

    const fullName = String(user.full_name ?? '').trim();
    const parts = fullName.split(/\s+/);
    const firstName = parts[0] || String(user.username ?? 'Diver');
    const lastName = parts.length > 1 ? parts.slice(1).join(' ') : '';
    const lastDiveAt = dives[0]?.dive_date ?? null;

    return {
      id: user.id,
      operator_id: operatorId,
      email: String(user.username ?? ''),
      first_name: firstName,
      last_name: lastName,
      certification_level: user.certification_level ?? null,
      total_dives: divesResult.count ?? dives.length,
      last_dive_at: lastDiveAt,
      no_show_count: noShowResult.count ?? 0,
      tags: [],
      created_at: user.created_at,
      updated_at: user.updated_at,
      recent_dives: dives.map((dive) => ({
        id: dive.id,
        dive_site_name: dive.dive_sites?.name ?? 'Unknown site',
        dive_date: dive.dive_date,
        max_depth_m: Number(dive.max_depth_m),
        duration_min: Number(dive.duration_min),
        // A dive is the centre's to verify when it happened with that centre,
        // or was entered by its staff on the diver's behalf.
        verifiable:
          dive.operator_id === operatorId || dive.logged_by_operator_id === operatorId,
        verified_at: dive.verified_at,
        verified_by_operator_id: dive.verified_by_operator_id,
      })),
      species_seen: Array.from(speciesById.values())
        .sort((a, b) => b.sighting_count - a.sighting_count)
        .slice(0, 20),
    };
  }

  /**
   * The centre enters a dive for a customer. It lands verified and attributed
   * to the centre in one step: the divers' logbook says who wrote it, and the
   * customer never has to retype the day.
   */
  async logCustomerDive(
    operatorId: string,
    customerId: string,
    dto: LogCustomerDiveDto,
  ) {
    const admin = this.supabase.serviceRole();

    // A centre may only write into the logbook of someone who actually dived
    // with it, or already appears in its customer list. A booking is the direct
    // proof; otherwise the diver must already have a logged dive at one of the
    // centre's sites (the same definition `operator_customers` uses). Without
    // either, any centre could write a "verified" dive into any user's logbook
    // just by naming one of its own sites.
    const booking = assertNoError(
      await admin
        .from('bookings')
        .select('id')
        .eq('operator_id', operatorId)
        .eq('user_id', customerId)
        .limit(1)
        .maybeSingle(),
    );

    let isCustomer = !!booking;
    if (!isCustomer) {
      const sites = assertNoError(
        await admin
          .from('operator_dive_sites')
          .select('dive_site_id')
          .eq('operator_id', operatorId),
      ) as Array<{ dive_site_id: string }> | null;
      const siteIds = (sites ?? []).map((s) => s.dive_site_id);
      if (siteIds.length > 0) {
        const prior = assertNoError(
          await admin
            .from('dive_logs')
            .select('id')
            .eq('user_id', customerId)
            .in('dive_site_id', siteIds)
            .limit(1)
            .maybeSingle(),
        );
        isCustomer = !!prior;
      }
    }

    const linkedSite = dto.dive_site_id
      ? assertNoError(
          await admin
            .from('operator_dive_sites')
            .select('dive_site_id')
            .eq('operator_id', operatorId)
            .eq('dive_site_id', dto.dive_site_id)
            .maybeSingle(),
        )
      : { dive_site_id: dto.dive_site_id };
    if (!isCustomer) {
      throw new NotFoundException('This diver has no booking with you');
    }
    if (dto.dive_site_id && !linkedSite) {
      throw new BadRequestException('That site is not one of your dive sites');
    }

    const inserted = assertNoError(
      await admin
        .from('dive_logs')
        .insert({
          user_id: customerId,
          operator_id: operatorId,
          logged_by_operator_id: operatorId,
          dive_site_id: dto.dive_site_id ?? null,
          dive_date: dto.dive_date,
          max_depth_m: dto.max_depth_m,
          duration_min: dto.duration_min,
          notes: dto.notes ?? null,
          // The centre is the source: it needs no second confirmation.
          verified_by_operator_id: operatorId,
          verified_at: new Date().toISOString(),
        })
        .select('id')
        .single(),
    ) as { id: string };

    return { id: inserted.id };
  }

  /**
   * Species detail scoped to the operator's sites. Uses the
   * trigger-maintained `species_dive_site_stats` aggregate so the totals
   * are exact without scanning every sighting.
   */
  async getSpeciesDetail(
    operatorId: string,
    speciesId: string,
  ): Promise<Record<string, unknown>> {
    const admin = this.supabase.serviceRole();
    const species = assertNoError(
      await admin.from('species').select('*').eq('id', speciesId).maybeSingle(),
    ) as Record<string, unknown> | null;
    if (!species) {
      throw new NotFoundException('Species not found');
    }

    const siteRows = assertNoError(
      await admin
        .from('operator_dive_sites')
        .select('dive_site_id')
        .eq('operator_id', operatorId),
    ) as Array<{ dive_site_id: string }>;
    const siteIds = siteRows.map((row) => row.dive_site_id);

    const stats = siteIds.length
      ? (assertNoError(
          await admin
            .from('species_dive_site_stats')
            .select(
              'dive_site_id, sighting_count, last_seen_at, avg_depth_m, best_season',
            )
            .eq('species_id', speciesId)
            .in('dive_site_id', siteIds),
        ) as Array<{
          dive_site_id: string;
          sighting_count: number;
          last_seen_at: string | null;
          avg_depth_m: number | string | null;
          best_season: number[] | null;
        }>)
      : [];

    const activeStats = stats.filter((row) => Number(row.sighting_count) > 0);
    const names = activeStats.length
      ? (assertNoError(
          await admin
            .from('dive_sites')
            .select('id, name')
            .in(
              'id',
              activeStats.map((row) => row.dive_site_id),
            ),
        ) as Array<{ id: string; name: string }>)
      : [];
    const nameById = new Map(names.map((row) => [row.id, row.name]));

    let sightingCount = 0;
    let depthWeighted = 0;
    let lastSeenAt: string | null = null;
    const months = new Set<number>();
    for (const row of activeStats) {
      const count = Number(row.sighting_count);
      sightingCount += count;
      if (row.avg_depth_m != null) {
        depthWeighted += Number(row.avg_depth_m) * count;
      }
      if (row.last_seen_at && (!lastSeenAt || row.last_seen_at > lastSeenAt)) {
        lastSeenAt = row.last_seen_at;
      }
      for (const month of row.best_season ?? []) {
        months.add(month);
      }
    }

    return {
      ...species,
      photo_url: species.image_url ?? null,
      class: species.class_name ?? null,
      order: species.order_name ?? null,
      sighting_count: sightingCount,
      site_count: activeStats.length,
      avg_depth_m:
        sightingCount > 0 ? Math.round((depthWeighted / sightingCount) * 10) / 10 : null,
      last_seen_at: lastSeenAt,
      top_sites: activeStats
        .map((row) => ({
          id: row.dive_site_id,
          name: nameById.get(row.dive_site_id) ?? 'Unknown site',
          count: Number(row.sighting_count),
        }))
        .sort((a, b) => b.count - a.count)
        .slice(0, 10),
      best_months: Array.from(months).sort((a, b) => a - b),
    };
  }

  async getRecentActivity(
    token: string,
    operatorId: string,
    limit = 10,
  ): Promise<Array<Record<string, unknown>>> {
    const client = this.supabase.createClient(token);
    const siteRows = assertNoError(
      await client
        .from('operator_dive_sites')
        .select('dive_site_id')
        .eq('operator_id', operatorId),
    ) as Array<{ dive_site_id: string }>;
    const siteIds = siteRows.map((row) => row.dive_site_id);
    if (siteIds.length === 0) {
      return [];
    }
    const logs = assertNoError(
      await client
        .from('dive_logs')
        .select('id, dive_date, users!dive_logs_user_id_fkey(username)')
        .in('dive_site_id', siteIds)
        .order('dive_date', { ascending: false })
        .limit(limit),
    ) as Array<Record<string, unknown>>;
    return logs.map((log) => ({
      id: log.id,
      type: 'dive',
      title: 'Dive logged',
      description: String((log.users as { username?: string })?.username ?? 'Diver'),
      occurred_at: log.dive_date,
    }));
  }

  /**
   * Today's roster for an operator: scheduled trips with boat, guide, site
   * and booked / checked-in counts. Backed by the operator_today_roster()
   * RPC (SECURITY DEFINER, authz enforced inside the function via
   * is_operator_member). `date` is an optional YYYY-MM-DD override; when
   * omitted the RPC defaults to current_date.
   */
  async getTodayRoster(
    token: string,
    operatorId: string,
    date?: string,
  ): Promise<Array<Record<string, unknown>>> {
    const client = this.supabase.createClient(token);
    const params: Record<string, unknown> = { p_operator_id: operatorId };
    if (date) {
      params.p_date = date;
    }
    const rows = assertNoError(
      await client.rpc('operator_today_roster', params),
    ) as Array<Record<string, unknown>> | null;
    return rows ?? [];
  }

  // ─── Followers, views, bookings stats ───────────────────────────────────

  async getOperatorStats(token: string, operatorId: string) {
    const client = this.supabase.createClient(token);
    const { data, error } = await client.rpc('operator_stats', {
      p_operator_id: operatorId,
    });
    if (error) throw new ForbiddenException(error.message);
    return data;
  }

  async getFollowState(token: string | null, operatorId: string) {
    const client = token ? this.supabase.createClient(token) : this.supabase.anonClient();
    const followers = assertNoError(
      await client.rpc('operator_follower_count', { p_operator_id: operatorId }),
    ) as number | null;

    let following = false;
    if (token) {
      const { data } = await client.auth.getUser(token);
      const userId = data.user?.id;
      if (userId) {
        const row = await client
          .from('operator_follows')
          .select('operator_id')
          .eq('operator_id', operatorId)
          .eq('user_id', userId)
          .maybeSingle();
        following = Boolean(row.data);
      }
    }
    return { followers: followers ?? 0, following };
  }

  async setFollowing(token: string, operatorId: string, userId: string, following: boolean) {
    const client = this.supabase.createClient(token);
    if (following) {
      const { error } = await client
        .from('operator_follows')
        .upsert({ operator_id: operatorId, user_id: userId });
      if (error) throw new ForbiddenException(error.message);
    } else {
      const { error } = await client
        .from('operator_follows')
        .delete()
        .eq('operator_id', operatorId)
        .eq('user_id', userId);
      if (error) throw new ForbiddenException(error.message);
    }
    return this.getFollowState(token, operatorId);
  }

  /** Best effort: a profile view must never fail the page it measures. */
  async recordView(token: string | null, operatorId: string) {
    const client = token ? this.supabase.createClient(token) : this.supabase.anonClient();
    await client.from('operator_page_views').insert({ operator_id: operatorId });
    return { ok: true };
  }
}
