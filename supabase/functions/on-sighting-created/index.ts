import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.47.10";

const corsHeaders = {
  "Access-Control-Allow-Origin": Deno.env.get("APP_ORIGIN") ?? "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type, x-cron-secret",
};

/**
 * Constant-time string comparison (length mismatch short-circuits, which only
 * leaks length, not content).
 */
function safeEqual(a: string, b: string): boolean {
  const ab = new TextEncoder().encode(a);
  const bb = new TextEncoder().encode(b);
  if (ab.length !== bb.length) return false;
  let diff = 0;
  for (let i = 0; i < ab.length; i++) diff |= ab[i] ^ bb[i];
  return diff === 0;
}

/**
 * The role claim of a Supabase JWT, if the bearer looks like one. The edge
 * runtime already verifies the signature (verify_jwt is on by default), so
 * reading the claim is enough to tell a service-role caller from an anon or
 * authenticated one.
 */
function jwtRole(auth: string): string | null {
  const token = auth.replace(/^Bearer\s+/i, "");
  const parts = token.split(".");
  if (parts.length !== 3) return null;
  try {
    const padded = parts[1].replace(/-/g, "+").replace(/_/g, "/");
    const payload = JSON.parse(atob(padded));
    return typeof payload.role === "string" ? payload.role : null;
  } catch {
    return null;
  }
}

/**
 * Only the database webhook may call this. The committed trigger sends the
 * project's service-role key as a bearer, so accept either that exact key or
 * (after verify_jwt) a token whose role claim is service_role. A CRON_SHARED_SECRET
 * header is the third accepted credential.
 */
function isAuthorized(req: Request): boolean {
  const auth = req.headers.get("authorization") ?? "";

  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  if (serviceKey && safeEqual(auth, `Bearer ${serviceKey}`)) return true;
  if (jwtRole(auth) === "service_role") return true;

  const cron = Deno.env.get("CRON_SHARED_SECRET");
  const provided = req.headers.get("x-cron-secret");
  return !!cron && !!provided && safeEqual(provided, cron);
}

interface BadgeRow {
  id: string;
  code: string;
  name: string;
  criteria_type: string;
  criteria_value: Record<string, unknown>;
  tier: number;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (!isAuthorized(req)) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), {
      status: 401,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  }

  try {
    const payload = await req.json();
    const sighting = payload.record ?? payload;

    if (!sighting?.user_id) {
      return new Response(JSON.stringify({ error: "Missing user_id in payload" }), {
        status: 400,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const supabase = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );

    const userId = sighting.user_id as string;
    const awarded: BadgeRow[] = [];

    const { data: badges } = await supabase.from("badges").select("*");
    if (!badges?.length) {
      return new Response(JSON.stringify({ awarded: [] }), {
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      });
    }

    const { data: existingBadges } = await supabase
      .from("user_badges")
      .select("badge_id")
      .eq("user_id", userId);

    const earnedIds = new Set((existingBadges ?? []).map((b) => b.badge_id));

    const { data: userStats } = await supabase.rpc("user_dive_stats", {
      p_user_id: userId,
    });

    for (const badge of badges as BadgeRow[]) {
      if (earnedIds.has(badge.id)) continue;

      const criteria = badge.criteria_value ?? {};
      let qualifies = false;
      const context: Record<string, unknown> = {};

      switch (badge.criteria_type) {
        case "dive_count": {
          const threshold = Number(criteria.count ?? 0);
          qualifies = (userStats?.total_dives ?? 0) >= threshold;
          context.total_dives = userStats?.total_dives;
          break;
        }
        case "species_count": {
          const threshold = Number(criteria.count ?? 0);
          qualifies = (userStats?.total_species ?? 0) >= threshold;
          context.total_species = userStats?.total_species;
          break;
        }
        case "site_count": {
          const threshold = Number(criteria.count ?? 0);
          qualifies = (userStats?.total_sites ?? 0) >= threshold;
          context.total_sites = userStats?.total_sites;
          break;
        }
        case "region": {
          const regions = (criteria.regions ?? []) as string[];
          if (regions.includes("mediterranean")) {
            const { count } = await supabase
              .from("dive_logs")
              .select("id", { count: "exact", head: true })
              .eq("user_id", userId)
              .not("dive_site_id", "is", null);
            qualifies = (count ?? 0) > 0;
          }
          break;
        }
        default:
          break;
      }

      if (!qualifies) continue;

      const { error } = await supabase.from("user_badges").upsert(
        {
          user_id: userId,
          badge_id: badge.id,
          context_json: context,
        },
        { onConflict: "user_id,badge_id", ignoreDuplicates: true },
      );

      if (!error) awarded.push(badge);
    }

    return new Response(JSON.stringify({ awarded }), {
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (err) {
    console.error('on-sighting-created failed', err);
    return new Response(
      JSON.stringify({ error: 'Internal server error' }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      },
    );
  }
});
