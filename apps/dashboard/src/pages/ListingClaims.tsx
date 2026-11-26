import { useState } from "react";
import {
  useOperatorClaimQueue,
  useResolveOperatorClaim,
} from "@/hooks/useOperatorClaims";
import { Button } from "@/components/ui/button";
import { Card, CardContent } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { TableSkeleton } from "@/components/shared/LoadingSkeleton";
import { EmptyState } from "@/components/shared/EmptyState";
import { Inbox, Anchor } from "lucide-react";
import { formatDateTime } from "@/lib/utils";

/**
 * Dive centres someone has asked to manage. Approving grants owner access, so
 * the reviewer checks the evidence against the centre before they do.
 */
export function ListingClaimsPage() {
  const { data, isLoading, error } = useOperatorClaimQueue();
  const resolve = useResolveOperatorClaim();
  const [rejecting, setRejecting] = useState<string | null>(null);
  const [note, setNote] = useState("");

  if (isLoading) return <TableSkeleton rows={6} />;
  if (error) {
    return (
      <EmptyState
        icon={Anchor}
        title="Claim queue unavailable"
        description="Enable taxonomy_expert on your user profile to review listing claims."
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
            description="No dive centres waiting to be claimed."
          />
        ) : (
          <div className="grid gap-3">
            <p className="label-chart text-muted-foreground">
              {data.length} claim{data.length === 1 ? "" : "s"} awaiting review
            </p>
            {data.map((row) => (
              <Card key={row.id}>
                <CardContent className="flex flex-wrap items-start gap-x-6 gap-y-3 p-4">
                  <div className="min-w-0 flex-1">
                    <p className="font-display text-[17px] leading-tight text-foreground">
                      {row.operator?.name ?? "Unknown centre"}
                    </p>
                    <p className="mt-0.5 text-[13px] text-muted-foreground">
                      Claimed as {row.role_title} by @
                      {row.claimant?.username ?? "unknown"}
                      {row.full_name ? ` · ${row.full_name}` : ""}
                    </p>
                    {(row.email || row.phone) && (
                      <p className="mt-1 font-mono text-[11px] text-muted-foreground">
                        {[row.email, row.phone].filter(Boolean).join(" · ")}
                      </p>
                    )}
                    {row.evidence && (
                      <p className="mt-1 text-[13px] text-foreground">
                        {row.evidence}
                      </p>
                    )}
                    <p className="mt-1 text-[11px] text-muted-foreground">
                      Filed {formatDateTime(row.created_at)}
                    </p>
                  </div>

                  {rejecting === row.id ? (
                    <div className="flex w-full shrink-0 flex-col gap-2 sm:w-72">
                      <Input
                        autoFocus
                        value={note}
                        onChange={(e) => setNote(e.target.value)}
                        placeholder="Why is this rejected?"
                        aria-label="Rejection reason"
                        className="h-9"
                      />
                      <div className="flex justify-end gap-2">
                        <Button
                          size="sm"
                          variant="outline"
                          onClick={() => {
                            setRejecting(null);
                            setNote("");
                          }}
                        >
                          Cancel
                        </Button>
                        <Button
                          size="sm"
                          disabled={resolve.isPending}
                          onClick={() =>
                            resolve.mutate(
                              { id: row.id, action: "reject", note },
                              {
                                onSuccess: () => {
                                  setRejecting(null);
                                  setNote("");
                                },
                              },
                            )
                          }
                        >
                          Reject
                        </Button>
                      </div>
                    </div>
                  ) : (
                    <div className="flex w-full shrink-0 justify-end gap-2 sm:w-auto">
                      <Button
                        size="sm"
                        disabled={resolve.isPending}
                        onClick={() =>
                          resolve.mutate({ id: row.id, action: "approve" })
                        }
                      >
                        Grant access
                      </Button>
                      <Button
                        size="sm"
                        variant="outline"
                        disabled={resolve.isPending}
                        onClick={() => setRejecting(row.id)}
                      >
                        Reject
                      </Button>
                    </div>
                  )}
                </CardContent>
              </Card>
            ))}
          </div>
        )}
      </AnimatedItem>
    </AnimatedPage>
  );
}
