import { useMemo, useState } from "react";
import { Anchor, CalendarDays, CheckCircle2, Clock, MapPin, Users } from "lucide-react";
import { useTodayRoster, type RosterTrip } from "@/hooks/useRoster";
import { todayLocalISO } from "@/lib/utils";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { StatusPill, type StatusTone } from "@/components/shared/StatusPill";
import { Card, CardContent } from "@/components/ui/card";
import { Button } from "@/components/ui/button";
import { Link } from "react-router-dom";

const STATUS_TONE: Record<RosterTrip["status"], StatusTone> = {
  planned: "neutral",
  confirmed: "info",
  departed: "info",
  completed: "success",
  cancelled: "error",
};

function formatTime(iso: string | null): string {
  if (!iso) return "—";
  return new Intl.DateTimeFormat("en-US", {
    hour: "2-digit",
    minute: "2-digit",
    hour12: false,
  }).format(new Date(iso));
}

function TripCard({ trip }: { trip: RosterTrip }) {
  const capacity = trip.boat_capacity ?? null;
  const overbooked = capacity != null && trip.booked_count > capacity;
  const capacityPct = capacity != null ? Math.min(100, (trip.booked_count / capacity) * 100) : null;

  return (
    <Card className="overflow-hidden">
      <CardContent className="p-5">
        <div className="flex items-start justify-between gap-4">
          <div className="min-w-0">
            <div className="flex items-center gap-2">
              <Clock className="h-3.5 w-3.5 shrink-0 text-muted-foreground" strokeWidth={1.5} />
              <p className="font-mono text-[22px] leading-none tabular-nums text-foreground">
                {formatTime(trip.depart_at)}
              </p>
            </div>
            <p className="mt-2 flex items-center gap-1.5 text-[13px] text-muted-foreground">
              <MapPin className="h-3.5 w-3.5 shrink-0" strokeWidth={1.5} />
              <span className="truncate">{trip.site_name ?? "Site TBD"}</span>
            </p>
          </div>
          <StatusPill tone={STATUS_TONE[trip.status]} pulse={trip.status === "departed"}>
            {trip.status}
          </StatusPill>
        </div>

        <div className="mt-4 grid grid-cols-3 gap-3 border-t border-border pt-3">
          <div className="flex items-center gap-2 text-muted-foreground">
            <Anchor className="h-3.5 w-3.5 shrink-0" strokeWidth={1.5} />
            <span className="truncate text-[11px]">{trip.boat_name ?? "No boat"}</span>
          </div>
          <div className="flex items-center gap-2 text-muted-foreground">
            <Users className="h-3.5 w-3.5 shrink-0" strokeWidth={1.5} />
            <span className={`font-mono text-[11px] font-medium tabular-nums ${overbooked ? "text-status-err" : ""}`}>
              {capacity != null ? `${trip.booked_count}/${capacity}` : trip.booked_count}
            </span>
          </div>
          <div className="flex items-center gap-2 text-muted-foreground">
            <CheckCircle2 className="h-3.5 w-3.5 shrink-0" strokeWidth={1.5} />
            <span className="font-mono text-[11px] tabular-nums">{trip.checked_in_count} in</span>
          </div>
        </div>

        {capacityPct !== null && (
          <div className="mt-3 h-0.5 w-full bg-border" role="presentation">
            <div
              className={`h-full transition-all duration-500 ${overbooked ? "bg-status-err" : "bg-foreground/70"}`}
              style={{ width: `${capacityPct}%` }}
            />
          </div>
        )}

        <p className="mt-3 text-[11px] text-muted-foreground">
          Guide: <span className="font-medium text-foreground/80">{trip.guide_name ?? "Unassigned"}</span>
        </p>
      </CardContent>
    </Card>
  );
}

export default function Today() {
  const [date, setDate] = useState<string>(() => todayLocalISO());
  const { data, isLoading, isError } = useTodayRoster(date);

  const totals = useMemo(() => {
    const trips = data ?? [];
    return {
      trips: trips.length,
      divers: trips.reduce((sum, t) => sum + t.booked_count, 0),
      checkedIn: trips.reduce((sum, t) => sum + t.checked_in_count, 0),
    };
  }, [data]);

  return (
    <AnimatedPage>
      <AnimatedItem>
        <header className="flex flex-wrap items-end justify-between gap-4">
          <div>
            <p className="label-chart text-muted-foreground">Roster</p>
            <p className="mt-1 font-display text-[26px] leading-tight text-foreground">
              {totals.trips} {totals.trips === 1 ? "trip" : "trips"},{" "}
              {totals.divers} {totals.divers === 1 ? "diver" : "divers"},{" "}
              {totals.checkedIn} checked in.
            </p>
          </div>
          <input
            type="date"
            value={date}
            onChange={(e) => setDate(e.target.value)}
            className="h-9 rounded-sm border border-border bg-card px-3 text-[13px] text-foreground [color-scheme:light] dark:[color-scheme:dark]"
            aria-label="Roster date"
          />
        </header>
      </AnimatedItem>

      {isLoading && (
        <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
          {[0, 1, 2].map((i) => (
            <div
              key={i}
              className="h-44 animate-pulse rounded-sm border border-border bg-card"
            />
          ))}
        </div>
      )}

      {isError && (
        <div className="border border-status-err bg-status-err-bg p-6 text-[13px] text-status-err">
          Couldn’t load the roster. Check your connection and try again.
        </div>
      )}

      {!isLoading && !isError && (data?.length ?? 0) === 0 && (
        <div className="border border-dashed border-border bg-card p-12 text-center">
          <CalendarDays className="mx-auto h-8 w-8 text-muted-foreground" strokeWidth={1.5} />
          <p className="mt-3 font-display text-lg text-foreground">No trips scheduled</p>
          <p className="mt-1 text-[13px] text-muted-foreground">
            Nothing on the water for this date yet.
          </p>
          <Button variant="outline" size="sm" className="mt-4" asChild>
            <Link to="/slots">Publish a departure</Link>
          </Button>
        </div>
      )}

      {!isLoading && !isError && (data?.length ?? 0) > 0 && (
        <div className="grid gap-4 sm:grid-cols-2">
          {data!.map((trip) => (
            <TripCard key={trip.trip_id} trip={trip} />
          ))}
        </div>
      )}
    </AnimatedPage>
  );
}
