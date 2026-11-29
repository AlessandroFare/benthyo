import { useState } from "react";
import { BookOpen, Code2, MapPin, Plus, Trash2 } from "lucide-react";
import { useAddSite, useRemoveSite, useSites } from "@/hooks/useSites";
import { SiteBriefingDialog } from "@/components/sites/SiteBriefingDialog";
import { EmptyState } from "@/components/shared/EmptyState";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { DataTable, type DataTableColumn } from "@/components/shared/DataTable";
import { ShimmerButton } from "@/components/shared/ShimmerButton";
import { useToast } from "@/components/shared/Toast";
import { TableSkeleton } from "@/components/shared/LoadingSkeleton";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { formatDate, formatNumber } from "@/lib/utils";

type Site = NonNullable<ReturnType<typeof useSites>["data"]>[number];

export function SitesPage() {
  const { data: sites, isLoading, isError, refetch } = useSites();
  const addSite = useAddSite();
  const removeSite = useRemoveSite();
  const { toast } = useToast();

  const [dialogOpen, setDialogOpen] = useState(false);
  const [siteId, setSiteId] = useState("");
  const [removeId, setRemoveId] = useState<string | null>(null);
  const [search, setSearch] = useState("");
  const [briefingSite, setBriefingSite] = useState<Site | null>(null);

  async function handleAdd() {
    if (!siteId.trim()) return;
    try {
      await addSite.mutateAsync(siteId.trim());
      toast({ title: "Site added", description: "Linked to your operator account.", variant: "success" });
      setSiteId("");
      setDialogOpen(false);
    } catch (err) {
      toast({ title: "Could not add site", description: (err as Error).message, variant: "error" });
    }
  }

  async function handleRemove() {
    if (!removeId) return;
    const id = removeId;
    setRemoveId(null);
    try {
      await removeSite.mutateAsync(id);
      toast({ title: "Site removed", variant: "info" });
    } catch (err) {
      toast({ title: "Could not remove site", description: (err as Error).message, variant: "error" });
    }
  }

  if (isLoading) {
    return (
      <div className="space-y-6">
        <TableSkeleton rows={6} />
      </div>
    );
  }

  const columns: DataTableColumn<Site>[] = [
    {
      key: "name",
      header: "Name",
      cell: (s) => (
        <div className="flex items-center gap-2">
          <span className="font-medium text-foreground">{s.name}</span>
          {s.is_primary && (
            <Badge variant="outline" className="gap-1.5 border-foreground/45 text-foreground">
              <span className="h-1.5 w-1.5 bg-foreground" aria-hidden />
              Primary
            </Badge>
          )}
        </div>
      ),
      sortable: true,
      sortValue: (s) => s.name,
    },
    {
      key: "region",
      header: "Region",
      cell: (s) => `${s.region ?? ""}${s.country_code ? `, ${s.country_code}` : ""}`.replace(/^, /, "") || "—",
      sortable: true,
      sortValue: (s) => `${s.region} ${s.country_code}`,
    },
    {
      key: "difficulty",
      header: "Difficulty",
      cell: (s) => <Badge variant="outline">{s.difficulty}</Badge>,
      sortable: true,
      sortValue: (s) => s.difficulty,
    },
    {
      key: "depth_max",
      header: "Max Depth",
      cell: (s) => (s.depth_max ? `${s.depth_max}m` : "—"),
      sortable: true,
      align: "right",
      sortValue: (s) => s.depth_max,
    },
    {
      key: "sighting_count",
      header: "Sightings",
      cell: (s) => formatNumber(s.sighting_count),
      sortable: true,
      align: "right",
      sortValue: (s) => s.sighting_count,
    },
    {
      key: "added_at",
      header: "Added",
      cell: (s) => <span className="text-muted-foreground">{formatDate(s.added_at)}</span>,
      sortable: true,
      sortValue: (s) => s.added_at,
    },
    {
      key: "actions",
      header: "",
      cell: (s) => (
        <div className="flex items-center justify-end gap-1">
          <Button
            variant="ghost"
            size="icon"
            onClick={(e) => {
              e.stopPropagation();
              setBriefingSite(s);
            }}
            aria-label={`Edit briefing for ${s.name}`}
            title="Briefing"
          >
            <BookOpen className="h-4 w-4" />
          </Button>
          <Button
            variant="ghost"
            size="icon"
            onClick={(e) => {
              e.stopPropagation();
              window.open(`/embed/site/${s.dive_site_id}/generate`, "_blank");
            }}
            aria-label={`Get embed code for ${s.name}`}
            title="Get embed code"
          >
            <Code2 className="h-4 w-4" />
          </Button>
          <Button
            variant="ghost"
            size="icon"
            onClick={(e) => {
              e.stopPropagation();
              setRemoveId(s.id);
            }}
            aria-label={`Remove ${s.name}`}
            className="group"
          >
            <Trash2 className="h-4 w-4 text-muted-foreground transition-colors group-hover:text-signal" />
          </Button>
        </div>
      ),
      align: "right",
      className: "w-24",
    },
  ];

  const filteredSites = (sites ?? []).filter((s) =>
    `${s.name} ${s.region ?? ""} ${s.country_code}`
      .toLowerCase()
      .includes(search.trim().toLowerCase()),
  );

  return (
    <AnimatedPage>
      <AnimatedItem>
        <Card>
          <CardHeader className="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
            <div>
              <CardTitle>Linked sites</CardTitle>
              <CardDescription>
                {sites?.length ?? 0} dive site{(sites?.length ?? 0) !== 1 ? "s" : ""}{" "}
                in your portfolio
              </CardDescription>
            </div>
            <Dialog open={dialogOpen} onOpenChange={setDialogOpen}>
              <DialogTrigger asChild>
                <ShimmerButton>
                  <Plus className="h-4 w-4" />
                  Add site
                </ShimmerButton>
              </DialogTrigger>
              <DialogContent>
                <DialogHeader>
                  <DialogTitle>Add dive site</DialogTitle>
                  <DialogDescription>
                    Enter the dive site ID to link it to your operator account.
                  </DialogDescription>
                </DialogHeader>
                <div className="space-y-2">
                  <Label htmlFor="site-id">Dive site ID</Label>
                  <Input
                    id="site-id"
                    placeholder="e.g. 550e8400-e29b-41d4-a716-446655440000"
                    value={siteId}
                    onChange={(e) => setSiteId(e.target.value)}
                  />
                </div>
                <DialogFooter>
                  <Button
                    variant="signal"
                    onClick={handleAdd}
                    disabled={addSite.isPending || !siteId.trim()}
                  >
                    {addSite.isPending ? "Adding…" : "Add site"}
                  </Button>
                </DialogFooter>
              </DialogContent>
            </Dialog>
          </CardHeader>
          <CardContent>
            {isError ? (
              <EmptyState
                icon={MapPin}
                title="Failed to load sites"
                description="There was a problem fetching your dive sites."
                actionLabel="Retry"
                onAction={() => refetch()}
              />
            ) : (
              <>
                {/* Phones get stacked chart records; the table clips mid-column at 390. */}
                <div className="md:hidden">
                  <Input
                    value={search}
                    onChange={(e) => setSearch(e.target.value)}
                    placeholder="Search by name, region, country…"
                    className="mb-3"
                    aria-label="Search sites"
                  />
                  <ul className="divide-y divide-border border-y border-border">
                    {filteredSites.map((s) => (
                      <li key={s.id} className="py-3">
                        <div className="flex items-start justify-between gap-3">
                          <div className="min-w-0">
                            <div className="flex flex-wrap items-center gap-2">
                              <span className="font-medium text-foreground">{s.name}</span>
                              {s.is_primary && (
                                <Badge
                                  variant="outline"
                                  className="gap-1.5 border-foreground/45 text-foreground"
                                >
                                  <span className="h-1.5 w-1.5 bg-foreground" aria-hidden />
                                  Primary
                                </Badge>
                              )}
                            </div>
                            <p className="mt-0.5 text-[11px] text-muted-foreground">
                              {[s.region, s.country_code].filter(Boolean).join(", ") || "—"}
                            </p>
                          </div>
                          <div className="flex shrink-0 items-center gap-1">
                            <Button
                              variant="ghost"
                              size="icon"
                              onClick={() => setBriefingSite(s)}
                              aria-label={`Edit briefing for ${s.name}`}
                            >
                              <BookOpen className="h-4 w-4" />
                            </Button>
                            <Button
                              variant="ghost"
                              size="icon"
                              onClick={() =>
                                window.open(`/embed/site/${s.dive_site_id}/generate`, "_blank")
                              }
                              aria-label={`Get embed code for ${s.name}`}
                            >
                              <Code2 className="h-4 w-4" />
                            </Button>
                            <Button
                              variant="ghost"
                              size="icon"
                              onClick={() => setRemoveId(s.id)}
                              aria-label={`Remove ${s.name}`}
                            >
                              <Trash2 className="h-4 w-4 text-muted-foreground" />
                            </Button>
                          </div>
                        </div>
                        <dl className="mt-2 grid grid-cols-3 gap-3 border-t border-border pt-2">
                          <div>
                            <dt className="label-chart text-muted-foreground">Difficulty</dt>
                            <dd className="mt-0.5 text-[13px] text-foreground">{s.difficulty}</dd>
                          </div>
                          <div>
                            <dt className="label-chart text-muted-foreground">Max depth</dt>
                            <dd className="mt-0.5 text-[13px] tabular text-foreground">
                              {s.depth_max ? `${s.depth_max} m` : "—"}
                            </dd>
                          </div>
                          <div>
                            <dt className="label-chart text-muted-foreground">Sightings</dt>
                            <dd className="mt-0.5 text-[13px] tabular text-foreground">
                              {formatNumber(s.sighting_count)}
                            </dd>
                          </div>
                        </dl>
                      </li>
                    ))}
                  </ul>
                </div>
                <div className="hidden md:block">
                  <DataTable
                    data={sites ?? []}
                    columns={columns}
                    searchPlaceholder="Search by name, region, country…"
                    emptyState={
                      <EmptyState
                        icon={MapPin}
                        title="No dive sites yet"
                        description="Add your first dive site to start tracking sightings and analytics."
                        actionLabel="Add site"
                        onAction={() => setDialogOpen(true)}
                      />
                    }
                  />
                </div>
              </>
            )}
          </CardContent>
        </Card>
      </AnimatedItem>

      <Dialog open={Boolean(removeId)} onOpenChange={() => setRemoveId(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Remove dive site</DialogTitle>
            <DialogDescription>
              This will unlink the site from your operator account. Existing
              dive logs will not be deleted.
            </DialogDescription>
          </DialogHeader>
          <DialogFooter>
            <Button variant="outline" onClick={() => setRemoveId(null)}>
              Cancel
            </Button>
            <Button
              variant="destructive"
              onClick={handleRemove}
              disabled={removeSite.isPending}
            >
              {removeSite.isPending ? "Removing…" : "Remove"}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <SiteBriefingDialog
        siteId={briefingSite?.dive_site_id ?? null}
        siteName={briefingSite?.name ?? ""}
        onClose={() => setBriefingSite(null)}
      />
    </AnimatedPage>
  );
}
