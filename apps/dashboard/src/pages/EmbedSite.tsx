import { useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { useParams } from "react-router-dom";
import { api } from "@/lib/api-client";
import { formatDate, formatNumber, escapeHtml } from "@/lib/utils";

/** The app's public dive-site page. There is no per-site page on the landing
 * or the dashboard, so "View full site" opens the app route (hash routing). */
const APP_WEB_URL =
  (import.meta.env.VITE_PUBLIC_WEB_URL as string | undefined) ??
  "https://benthyo-app.pages.dev";

// ─── Types ───────────────────────────────────────────────────────────────────

type SiteCard = {
  site_id: string;
  name: string;
  slug: string;
  region: string | null;
  country_code: string;
  difficulty: string | null;
  depth_max: number | null;
  total_dives: number;
  total_species: number;
  verified_sightings: number;
  last_dive_at: string | null;
  avg_depth_m: number | null;
  avg_visibility_m: number | null;
};

// ─── Helpers ─────────────────────────────────────────────────────────────────

function fmt(n: number | null | undefined): string {
  if (n == null) return "—";
  return formatNumber(n);
}

function fmtDate(iso: string | null | undefined): string {
  if (!iso) return "—";
  return formatDate(iso);
}

function difficultyLabel(d: string | null): string | null {
  if (!d) return null;
  const map: Record<string, string> = {
    beginner: "Beginner",
    intermediate: "Intermediate",
    advanced: "Advanced",
    technical: "Technical",
  };
  return map[d.toLowerCase()] ?? d;
}

// ─── Shared card shell (used both in the standalone widget and the prep card) ─

function SiteCardShell({
  data,
  showSnippet = false,
  embedUrl,
}: {
  data: SiteCard;
  showSnippet?: boolean;
  embedUrl?: string;
}) {
  const [copied, setCopied] = useState(false);

  const snippet = embedUrl
    ? `<iframe\n  src="${escapeHtml(embedUrl)}"\n  width="380"\n  height="300"\n  frameborder="0"\n  style="border:none;"\n  title="${escapeHtml(data.name)} — Benthyo dive site"\n></iframe>`
    : null;

  function copySnippet() {
    if (!snippet) return;
    navigator.clipboard.writeText(snippet).then(() => {
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    });
  }

  const difficulty = difficultyLabel(data.difficulty);

  return (
    <div className="w-full max-w-[380px] overflow-hidden rounded-sm border border-border bg-card font-sans text-foreground">
      <div className="flex items-start justify-between gap-3 border-b border-border px-5 py-4">
        <div className="min-w-0">
          <p className="label-chart text-muted-foreground">Dive site</p>
          <h2 className="mt-1 truncate font-display text-[22px] leading-tight">
            {data.name}
          </h2>
          <p className="mt-0.5 text-[11px] text-muted-foreground">
            {[data.region, data.country_code].filter(Boolean).join(", ")}
          </p>
        </div>
        <img
          src="/logo-mark.svg"
          alt=""
          aria-hidden="true"
          className="h-9 w-9 shrink-0 border border-border"
        />
      </div>

      {(difficulty || data.depth_max != null) && (
        <div className="flex flex-wrap gap-1.5 px-5 pt-3">
          {difficulty && (
            <span className="rounded-sm border border-border px-1.5 py-0.5 text-[11px] font-semibold uppercase tracking-[0.08em] text-muted-foreground">
              {difficulty}
            </span>
          )}
          {data.depth_max != null && (
            <span className="rounded-sm border border-border px-1.5 py-0.5 text-[11px] font-semibold uppercase tracking-[0.08em] text-muted-foreground">
              Max {data.depth_max} m
            </span>
          )}
        </div>
      )}

      <div className="mx-5 my-4 grid grid-cols-3 gap-px border border-border bg-border">
        <StatCell label="Dives logged" value={fmt(data.total_dives)} />
        <StatCell label="Species" value={fmt(data.total_species)} />
        <StatCell label="Verified" value={fmt(data.verified_sightings)} />
        {data.avg_depth_m != null && (
          <StatCell label="Avg depth" value={`${data.avg_depth_m} m`} />
        )}
        {data.avg_visibility_m != null && (
          <StatCell label="Avg vis." value={`${data.avg_visibility_m} m`} />
        )}
        {data.last_dive_at && (
          <StatCell label="Last dive" value={fmtDate(data.last_dive_at)} small />
        )}
      </div>

      <div className="flex items-center justify-between border-t border-border px-5 py-3">
        <span className="text-[11px] text-muted-foreground">
          Powered by <strong className="font-semibold text-foreground">Benthyo</strong>
        </span>
        {data.site_id && (
          <a
            href={`${APP_WEB_URL}/#/dive-sites/${data.site_id}`}
            target="_blank"
            rel="noopener noreferrer"
            className="text-[11px] font-semibold uppercase tracking-[0.08em] text-primary underline underline-offset-4 hover:text-foreground"
          >
            View full site →
          </a>
        )}
      </div>

      {showSnippet && snippet && (
        <div className="border-t border-border px-5 py-4">
          <p className="label-chart mb-2 text-muted-foreground">
            Embed on your website
          </p>
          <div className="relative rounded-sm border border-border bg-background p-3">
            <pre className="m-0 whitespace-pre-wrap break-all font-mono text-[11px] leading-relaxed text-foreground">
              {snippet}
            </pre>
            <button
              onClick={copySnippet}
              className="absolute right-2 top-2 rounded-sm border border-border bg-card px-2 py-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-foreground transition-colors hover:bg-water/60"
            >
              {copied ? "Copied" : "Copy"}
            </button>
          </div>
        </div>
      )}
    </div>
  );
}

function StatCell({
  label,
  value,
  small = false,
}: {
  label: string;
  value: string;
  small?: boolean;
}) {
  return (
    <div className="bg-card px-2.5 py-2">
      <div
        className={`font-display leading-none tabular text-foreground ${
          small ? "text-[13px]" : "text-[20px]"
        }`}
      >
        {value}
      </div>
      <div className="mt-1 text-[11px] uppercase tracking-[0.08em] text-muted-foreground">
        {label}
      </div>
    </div>
  );
}

// ─── Loading / Error shells ───────────────────────────────────────────────────

function LoadingShell() {
  return (
    <div className="flex min-h-[140px] items-center justify-center bg-background p-6 text-[13px] text-muted-foreground">
      Loading site data…
    </div>
  );
}

function ErrorShell({ message }: { message: string }) {
  return (
    <div className="flex min-h-[140px] items-center justify-center bg-background p-6 text-[13px] text-signal">
      {message}
    </div>
  );
}

// ─── Public embed widget (/embed/site/:slug) ──────────────────────────────────

export function EmbedSitePage() {
  const { slug } = useParams<{ slug: string }>();

  const { data, isLoading, error } = useQuery({
    queryKey: ["embed-site", slug],
    queryFn: () => api.get<SiteCard>(`/public/sites/${slug}/card`),
    enabled: Boolean(slug),
    staleTime: 5 * 60_000,
  });

  if (isLoading) return <LoadingShell />;
  if (error || !data) return <ErrorShell message="Site not found." />;

  return (
    <div className="bg-background p-2">
      <SiteCardShell data={data} />
    </div>
  );
}

// ─── Generator / preview page (/embed/site/:slug/generate) ───────────────────

export function EmbedSiteGeneratorPage() {
  const { slug } = useParams<{ slug: string }>();

  const { data, isLoading, error } = useQuery({
    queryKey: ["embed-site", slug],
    queryFn: () => api.get<SiteCard>(`/public/sites/${slug}/card`),
    enabled: Boolean(slug),
    staleTime: 5 * 60_000,
  });

  const embedUrl = `${window.location.origin}/embed/site/${slug}`;

  return (
    <div className="flex min-h-screen flex-col items-center justify-center gap-6 bg-background p-6">
      <div className="max-w-[440px] text-center">
        <p className="label-chart text-muted-foreground">Embed</p>
        <h1 className="mt-1 font-display text-[26px] leading-tight text-foreground">
          Dive site card
        </h1>
        <p className="mt-2 text-[13px] leading-relaxed text-muted-foreground">
          Copy the code below to embed live dive stats on any website.
        </p>
      </div>

      {isLoading && <LoadingShell />}
      {(error || (!isLoading && !data)) && <ErrorShell message="Site not found." />}
      {data && (
        <SiteCardShell data={data} showSnippet embedUrl={embedUrl} />
      )}
    </div>
  );
}

// ─── Prep card (/embed/site/:slug/prep) ──────────────────────────────────────

type PrepCard = {
  site: SiteCard;
  recent_reviews: Array<{ body: string; rating: number; username: string }>;
  recent_species: Array<{ common_name: string | null; scientific_name: string }>;
};

export function EmbedPrepPage() {
  const { slug } = useParams<{ slug: string }>();

  const { data, isLoading, error } = useQuery({
    queryKey: ["embed-prep", slug],
    queryFn: () => api.get<PrepCard>(`/public/sites/${slug}/prep-card`),
    enabled: Boolean(slug),
    staleTime: 5 * 60_000,
  });

  if (isLoading) return <LoadingShell />;
  if (error || !data) return <ErrorShell message="Prep card not found." />;

  const site = data.site;

  return (
    <div className="mx-auto max-w-[520px] bg-background p-6 font-sans text-foreground">
      <SiteCardShell data={site} />

      {data.recent_reviews?.length > 0 && (
        <section className="mt-6">
          <h3 className="label-chart border-b border-border pb-2 text-muted-foreground">
            Recent diver reviews
          </h3>
          <div>
            {data.recent_reviews.slice(0, 5).map((r, i) => (
              <div key={i} className="border-b border-border py-3">
                <p className="text-[13px] leading-relaxed text-foreground">
                  {r.body ?? "No notes left."}
                </p>
                <p className="mt-1 text-[11px] uppercase tracking-[0.08em] text-muted-foreground">
                  @{r.username} · {r.rating}/5
                </p>
              </div>
            ))}
          </div>
        </section>
      )}

      {data.recent_species?.length > 0 && (
        <section className="mt-5">
          <h3 className="label-chart mb-2 text-muted-foreground">
            Spotted recently
          </h3>
          <div className="flex flex-wrap gap-1.5">
            {data.recent_species.map((s, i) => (
              <span
                key={i}
                className="rounded-sm border border-border bg-card px-1.5 py-0.5 text-[11px] font-semibold uppercase tracking-[0.06em] text-foreground"
              >
                {s.common_name ?? s.scientific_name}
              </span>
            ))}
          </div>
        </section>
      )}

      <p className="mt-6 text-[11px] text-muted-foreground">
        Powered by <strong className="font-semibold text-foreground">Benthyo</strong>
      </p>
    </div>
  );
}
