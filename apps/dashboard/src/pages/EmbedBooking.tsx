import { useQuery } from "@tanstack/react-query";
import { useParams } from "react-router-dom";
import { api } from "@/lib/api-client";
import type { Operator } from "@/lib/types";

export function EmbedBookingPage() {
  const { slug } = useParams<{ slug: string }>();

  const { data, isLoading, error } = useQuery({
    queryKey: ["embed-operator", slug],
    queryFn: () => api.get<Operator>(`/operators/${slug}`),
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

  return (
    <div className="mx-auto max-w-[480px] bg-background p-6 font-sans text-foreground">
      <p className="label-chart text-muted-foreground">Book a dive</p>
      <h1 className="mt-1 font-display text-[28px] leading-tight">{data.name}</h1>
      <p className="mt-2 text-[13px] leading-relaxed text-muted-foreground">
        {data.region
          ? `Dive with us in ${data.region}.`
          : "Book your next dive with us."}
      </p>
      {data.website && /^https?:\/\//i.test(data.website) && (
        <a
          href={data.website}
          target="_blank"
          rel="noopener noreferrer"
          className="mt-3 inline-block text-[13px] text-primary underline underline-offset-4 hover:text-foreground"
        >
          Visit website
        </a>
      )}

      <div className="mt-6 border border-border bg-card p-4">
        <p className="font-display text-lg text-foreground">Ready to dive?</p>
        <p className="mt-1 text-[13px] leading-relaxed text-muted-foreground">
          Download Benthyo to log dives, sign the digital waiver, and explore our sites.
        </p>
      </div>

      <p className="mt-4 text-[11px] text-muted-foreground">Powered by Benthyo</p>
    </div>
  );
}
