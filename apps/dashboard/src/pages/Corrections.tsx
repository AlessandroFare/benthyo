import { useExpertCorrectionQueue, useExpertResolveCorrection } from "@/hooks/useCorrections";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { TableSkeleton } from "@/components/shared/LoadingSkeleton";
import { EmptyState } from "@/components/shared/EmptyState";
import { ShieldCheck, Inbox } from "lucide-react";
import { formatDateTime } from "@/lib/utils";

export function CorrectionsPage() {
  const { data, isLoading, error } = useExpertCorrectionQueue();
  const resolve = useExpertResolveCorrection();

  if (isLoading) return <TableSkeleton rows={6} />;
  if (error) {
    return (
      <EmptyState
        icon={ShieldCheck}
        title="Expert queue unavailable"
        description="Enable taxonomy_expert on your user profile to review corrections."
      />
    );
  }

  return (
    <AnimatedPage>
      <AnimatedItem>
      {!data?.length ? (
        <EmptyState
          icon={Inbox}
          title="Queue empty"
          description="No open correction suggestions."
        />
      ) : (
        <div className="grid gap-3">
          <p className="label-chart text-muted-foreground">
            {data.length} open suggestion{data.length === 1 ? "" : "s"}
          </p>
          {data.map((row) => (
            <Card key={row.id}>
              <CardContent className="flex flex-wrap items-center gap-x-6 gap-y-3 p-4">
                <div className="min-w-0 flex-1">
                  <p className="label-chart text-muted-foreground">
                    Proposed identification
                  </p>
                  <p className="mt-1 font-display text-[17px] leading-tight text-foreground">
                    {row.proposed?.common_name ?? row.proposed?.scientific_name ?? "Species"}
                  </p>
                  <p className="mt-0.5 text-[13px] text-muted-foreground first-letter:uppercase">
                    {row.reason.replace(/_/g, " ")}
                  </p>
                  <p className="mt-1 text-[11px] text-muted-foreground">
                    Reported by @{row.reporter?.username ?? "unknown"} ·{" "}
                    {formatDateTime(row.created_at)}
                  </p>
                </div>
                <div className="flex w-full shrink-0 justify-end gap-2 sm:w-auto">
                  <Button
                    size="sm"
                    disabled={resolve.isPending}
                    onClick={() => resolve.mutate({ id: row.id, action: "accept" })}
                  >
                    Accept
                  </Button>
                  <Button
                    size="sm"
                    variant="outline"
                    disabled={resolve.isPending}
                    onClick={() => resolve.mutate({ id: row.id, action: "reject" })}
                  >
                    Reject
                  </Button>
                </div>
              </CardContent>
            </Card>
          ))}
        </div>
      )}
      </AnimatedItem>
    </AnimatedPage>
  );
}
