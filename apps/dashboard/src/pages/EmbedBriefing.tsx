import { useQuery } from "@tanstack/react-query";
import { useParams } from "react-router-dom";
import { api } from "@/lib/api-client";

type Briefing = {
  operator: { name: string; slug: string; email: string | null; website: string | null };
  waiver: { title: string; excerpt: string } | null;
  links: { sign_waiver: string; medical_form: string };
};

export function EmbedBriefingPage() {
  const { slug } = useParams<{ slug: string }>();

  const { data, isLoading, error } = useQuery({
    queryKey: ["embed-briefing", slug],
    queryFn: () => api.get<Briefing>(`/public/operators/${slug}/briefing`),
    enabled: Boolean(slug),
  });

  if (isLoading) {
    return (
      <p className="bg-background p-6 font-sans text-[13px] text-muted-foreground">
        Loading…
      </p>
    );
  }
  if (error || !data) {
    return (
      <p className="bg-background p-6 font-sans text-[13px] text-signal">
        Operator not found
      </p>
    );
  }

  const base = window.location.origin.replace(/:\d+$/, ":5173");

  return (
    <div className="mx-auto max-w-[420px] bg-background p-6 font-sans text-foreground">
      <p className="label-chart text-muted-foreground">Pre-dive briefing</p>
      <h1 className="mt-1 font-display text-[26px] leading-tight">
        {data.operator.name}
      </h1>

      {data.waiver && (
        <div className="mt-4 border-l-2 border-border bg-card p-3">
          <p className="text-[13px] font-semibold text-foreground">
            {data.waiver.title}
          </p>
          <p className="mt-1 text-[13px] leading-relaxed text-muted-foreground">
            {data.waiver.excerpt}…
          </p>
        </div>
      )}

      <div className="mt-5 flex flex-col gap-2">
        <a
          href={`${base}${data.links.sign_waiver}`}
          className="block rounded-sm bg-signal px-4 py-3 text-center text-[13px] font-medium text-signal-foreground transition-colors hover:bg-signal/90"
        >
          Sign liability waiver
        </a>
        <a
          href={`${base}${data.links.medical_form}`}
          className="block rounded-sm border border-border bg-card px-4 py-3 text-center text-[13px] font-medium text-foreground transition-colors hover:bg-water/60"
        >
          Complete medical form
        </a>
      </div>

      <p className="mt-5 text-[11px] text-muted-foreground">Powered by Benthyo</p>
      <p className="mt-1 text-[11px] text-muted-foreground">
        <code className="rounded-sm border border-border bg-card px-1 py-0.5 font-mono text-[11px]">
          {`<iframe src="${window.location.origin}/embed/briefing/${slug}" width="420" height="360" />`}
        </code>
      </p>
    </div>
  );
}
