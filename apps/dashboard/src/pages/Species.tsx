import { useState } from "react";
import { Link } from "react-router-dom";
import { ChevronRight, Fish } from "lucide-react";
import { useSpecies } from "@/hooks/useSpecies";
import { EmptyState } from "@/components/shared/EmptyState";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { DataTable, type DataTableColumn } from "@/components/shared/DataTable";
import { TableSkeleton } from "@/components/shared/LoadingSkeleton";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { formatDate, formatNumber } from "@/lib/utils";

type SpeciesRow = NonNullable<ReturnType<typeof useSpecies>["data"]>["data"][number];

export function SpeciesPage() {
  const [page, setPage] = useState(1);
  const [search, setSearch] = useState("");
  const [searchInput, setSearchInput] = useState("");

  const { data, isLoading, isError, refetch } = useSpecies(page, search);

  function handleSearch(e: React.FormEvent<HTMLFormElement>) {
    e.preventDefault();
    setSearch(searchInput);
    setPage(1);
  }

  if (isLoading) {
    return <TableSkeleton rows={10} />;
  }

  const species = data?.data ?? [];
  const totalPages = data ? Math.ceil(data.total / data.page_size) : 0;

  const columns: DataTableColumn<SpeciesRow>[] = [
    {
      key: "scientific_name",
      header: "Species",
      cell: (s) => (
        <div>
          <p className="font-medium text-foreground">
            {s.common_name ?? s.scientific_name}
          </p>
          {s.common_name && (
            <p className="text-sm italic text-muted-foreground">{s.scientific_name}</p>
          )}
        </div>
      ),
      sortable: true,
      sortValue: (s) => s.common_name ?? s.scientific_name,
    },
    {
      key: "family",
      header: "Family",
      cell: (s) => s.family ?? "—",
      sortable: true,
      sortValue: (s) => s.family,
    },
    {
      key: "sighting_count",
      header: "Sightings",
      cell: (s) => formatNumber(s.sighting_count),
      sortable: true,
      align: "right",
      numeric: true,
      sortValue: (s) => s.sighting_count,
    },
    {
      key: "site_count",
      header: "Sites",
      cell: (s) => formatNumber(s.site_count),
      sortable: true,
      align: "right",
      numeric: true,
      sortValue: (s) => s.site_count,
    },
    {
      key: "last_seen_at",
      header: "Last Seen",
      cell: (s) => <span className="text-muted-foreground">{formatDate(s.last_seen_at)}</span>,
      sortable: true,
      sortValue: (s) => s.last_seen_at,
    },
    {
      key: "conservation_status",
      header: "Status",
      cell: (s) =>
        s.conservation_status ? <Badge variant="outline">{s.conservation_status}</Badge> : "—",
      sortable: true,
      sortValue: (s) => s.conservation_status,
    },
    {
      key: "actions",
      header: "",
      cell: (s) => (
        <Button variant="ghost" size="sm" asChild>
          <Link to={`/species/${s.id}`}>
            View
            <ChevronRight className="ml-1 h-4 w-4" />
          </Link>
        </Button>
      ),
      align: "right",
    },
  ];

  return (
    <AnimatedPage>
      <AnimatedItem>
        <Card>
          <CardHeader className="flex flex-col gap-4 sm:flex-row sm:items-end sm:justify-between">
            <div>
              <CardTitle>Ranked species</CardTitle>
              <CardDescription>
                {data ? `${formatNumber(data.total)} species recorded` : "—"}
              </CardDescription>
            </div>
            <form onSubmit={handleSearch} className="relative w-full sm:w-64">
              <Input
                placeholder="Search species…"
                aria-label="Search species"
                className="pl-3"
                value={searchInput}
                onChange={(e) => setSearchInput(e.target.value)}
              />
            </form>
          </CardHeader>
          <CardContent>
            {isError ? (
              <EmptyState
                icon={Fish}
                title="Failed to load species"
                description="There was a problem fetching species data."
                actionLabel="Retry"
                onAction={() => refetch()}
              />
            ) : (
              <DataTable
                data={species}
                columns={columns}
                emptyState={
                  <EmptyState
                    icon={Fish}
                    title={search ? "No matches found" : "No species recorded"}
                    description={
                      search
                        ? "Try a different search term."
                        : "Species will appear as divers log sightings at your sites."
                    }
                    actionLabel={search ? "Clear search" : undefined}
                    onAction={search ? () => { setSearch(""); setSearchInput(""); } : undefined}
                  />
                }
              />
            )}

            {totalPages > 1 && (
              <div className="mt-4 flex items-center justify-between">
                <p className="text-sm text-muted-foreground">
                  Page {page} of {totalPages}
                </p>
                <div className="flex gap-2">
                  <Button
                    variant="outline"
                    size="sm"
                    disabled={page <= 1}
                    onClick={() => setPage((p) => p - 1)}
                  >
                    Previous
                  </Button>
                  <Button
                    variant="outline"
                    size="sm"
                    disabled={page >= totalPages}
                    onClick={() => setPage((p) => p + 1)}
                  >
                    Next
                  </Button>
                </div>
              </div>
            )}
          </CardContent>
        </Card>
      </AnimatedItem>
    </AnimatedPage>
  );
}
