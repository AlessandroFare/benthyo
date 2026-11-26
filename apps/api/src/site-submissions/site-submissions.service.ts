import {
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { SupabaseService } from '../database/supabase.service';
import { assertNoError } from '../common/utils/supabase-error.util';
import { parseLocation, toGeoJsonPoint } from '../common/utils/geo.util';

/** A diver-proposed dive site awaiting a moderator's review. */
interface SiteSubmissionRow {
  id: string;
  submitter_id: string;
  name: string;
  country_code: string;
  region: string | null;
  description: string | null;
  location: string;
  depth_min: number;
  depth_max: number;
  difficulty: string;
  site_type: string;
  access_type: string;
  notes: string | null;
  photo_url: string | null;
  status: string;
}

@Injectable()
export class SiteSubmissionsService {
  constructor(private readonly supabase: SupabaseService) {}

  /**
   * The review queue. Moderators are `users.taxonomy_expert`, the role the
   * marketplace and species-correction queues already use.
   */
  async listOpenForModerator(token: string, userId: string) {
    const client = this.supabase.createClient(token);
    await this.assertModerator(client, userId);

    const rows = assertNoError(
      await client
        .from('site_submissions')
        .select(
          'id, submitter_id, name, country_code, region, description, location, depth_min, depth_max, difficulty, site_type, access_type, notes, photo_url, status, created_at, submitter:users!site_submissions_submitter_id_fkey(username, full_name)',
        )
        .eq('status', 'open')
        .order('created_at', { ascending: true })
        .limit(50),
    ) as (Record<string, unknown> & { location: string })[];

    // PostgREST hands back EWKB hex; reviewers read coordinates.
    return rows.map(({ location, ...rest }) => ({
      ...rest,
      ...(parseLocation(location) ?? {}),
    }));
  }

  async resolve(
    token: string,
    userId: string,
    submissionId: string,
    action: 'approve' | 'reject',
    note?: string,
  ) {
    const client = this.supabase.createClient(token);
    await this.assertModerator(client, userId);

    const submission = assertNoError(
      await client
        .from('site_submissions')
        .select('*')
        .eq('id', submissionId)
        .maybeSingle(),
    ) as SiteSubmissionRow | null;

    if (!submission || submission.status !== 'open') {
      throw new NotFoundException('Open submission not found');
    }

    const reviewed = {
      reviewer_id: userId,
      reviewed_at: new Date().toISOString(),
      review_note: note ?? null,
    };

    if (action === 'reject') {
      return assertNoError(
        await client
          .from('site_submissions')
          .update({ ...reviewed, status: 'rejected' })
          .eq('id', submissionId)
          .select('*')
          .single(),
      );
    }

    const coords = parseLocation(submission.location);
    if (!coords) {
      throw new NotFoundException('Submission has no coordinates');
    }

    // An approved submission becomes a public site owned by the diver who
    // found it. It is verified because a moderator checked the fixes.
    const site = assertNoError(
      await client
        .from('dive_sites')
        .insert({
          name: submission.name,
          slug: await this.uniqueSlug(client, submission.name),
          description: submission.description,
          location: toGeoJsonPoint(coords.lat, coords.lng),
          country_code: submission.country_code,
          region: submission.region,
          depth_min: submission.depth_min,
          depth_max: submission.depth_max,
          difficulty: submission.difficulty,
          site_type: submission.site_type,
          access_type: submission.access_type,
          created_by: submission.submitter_id,
          verified: true,
          metadata: {
            submission_id: submission.id,
            submitted_by: submission.submitter_id,
            submitter_note: submission.notes,
          },
        })
        .select('id, slug')
        .single(),
    ) as { id: string; slug: string };

    return assertNoError(
      await client
        .from('site_submissions')
        .update({
          ...reviewed,
          status: 'approved',
          created_site_id: site.id,
        })
        .eq('id', submissionId)
        .select('*')
        .single(),
    );
  }

  private async assertModerator(
    client: ReturnType<SupabaseService['createClient']>,
    userId: string,
  ) {
    const profile = assertNoError(
      await client
        .from('users')
        .select('taxonomy_expert')
        .eq('id', userId)
        .single(),
    );
    if (!profile?.taxonomy_expert) {
      throw new ForbiddenException('Moderator role required');
    }
  }

  /** `Ustica Secca della Colobbara` → `ustica-secca-della-colobbara`. */
  private slugify(name: string): string {
    const slug = name
      .toLowerCase()
      .normalize('NFD')
      .replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')
      .slice(0, 60);
    return slug || 'dive-site';
  }

  /** The dive-site catalogue keys on a unique slug; suffix on collision. */
  private async uniqueSlug(
    client: ReturnType<SupabaseService['createClient']>,
    name: string,
  ): Promise<string> {
    const base = this.slugify(name);
    for (let n = 0; n < 20; n += 1) {
      const candidate = n === 0 ? base : `${base}-${n + 1}`;
      const clash = assertNoError(
        await client
          .from('dive_sites')
          .select('id')
          .eq('slug', candidate)
          .maybeSingle(),
      );
      if (!clash) return candidate;
    }
    return `${base}-${Date.now().toString(36)}`;
  }
}
