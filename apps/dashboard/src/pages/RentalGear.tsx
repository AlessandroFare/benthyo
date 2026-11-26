import { useState } from "react";
import { useCheckinRentalGear, useCreateRentalGear, useRentalGear } from "@/hooks/useRentalGear";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { TableSkeleton } from "@/components/shared/LoadingSkeleton";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { EmptyState } from "@/components/shared/EmptyState";
import { ApiClientError } from "@/lib/api-client";
import { Lock, Package } from "lucide-react";

export function RentalGearPage() {
  const { data, isLoading, isError, error, refetch } = useRentalGear();
  const createGear = useCreateRentalGear();
  const checkin = useCheckinRentalGear();
  const [label, setLabel] = useState("");
  const [gearType, setGearType] = useState("bcd");

  if (isLoading) return <TableSkeleton rows={6} />;

  // Rental gear is Pro-only server-side; a 403 here means "not on your plan",
  // not "something went wrong", so retrying would never help and the form
  // could not save anything.
  if (error instanceof ApiClientError && error.statusCode === 403) {
    return (
      <AnimatedPage>
        <AnimatedItem>
          <EmptyState
            icon={Lock}
            title="Rental gear is a Pro feature"
            description="Inventory tracking and QR checkout are included in the Pro plan. Upgrade under Settings → Subscription."
          />
        </AnimatedItem>
      </AnimatedPage>
    );
  }

  return (
    <AnimatedPage>
      <AnimatedItem>
      <Card>
        <CardHeader>
          <CardTitle>Add gear</CardTitle>
          <CardDescription>
            Register inventory with QR codes for checkout tracking.
          </CardDescription>
        </CardHeader>
        <CardContent className="grid gap-3 sm:grid-cols-3">
          <div>
            <Label htmlFor="label">Label</Label>
            <Input id="label" value={label} onChange={(e) => setLabel(e.target.value)} />
          </div>
          <div>
            <Label htmlFor="type">Type</Label>
            <Input id="type" value={gearType} onChange={(e) => setGearType(e.target.value)} />
          </div>
          <div className="flex items-end">
            <Button
              disabled={!label.trim() || createGear.isPending}
              onClick={() => {
                createGear.mutate({ gear_type: gearType, label: label.trim() });
                setLabel("");
              }}
            >
              Register
            </Button>
          </div>
        </CardContent>
      </Card>
      </AnimatedItem>

      <AnimatedItem>
      {isError ? (
        <EmptyState
          icon={Package}
          title="Couldn’t load rental gear"
          description="There was a problem fetching your rental inventory."
          actionLabel="Retry"
          onAction={() => refetch()}
        />
      ) : !data?.length ? (
        <EmptyState
          icon={Package}
          title="No rental gear"
          description="Register your first BCD or regulator."
        />
      ) : (
        <div className="grid gap-3">
          {data.map((item) => (
            <Card key={item.id} className="transition-colors hover:bg-water/30">
              <CardContent className="flex flex-wrap items-center justify-between gap-3 py-4">
                <div>
                  <p className="font-medium">{item.label}</p>
                  <p className="text-[13px] text-muted-foreground">
                    {item.gear_type} · QR {item.qr_code} · {item.dives_since_service}{" "}
                    {item.dives_since_service === 1 ? "dive" : "dives"} since service
                  </p>
                  {item.checked_out_to && (
                    <p className="mt-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-signal">
                      Checked out
                    </p>
                  )}
                </div>
                {item.checked_out_to && (
                  <Button
                    size="sm"
                    variant="outline"
                    disabled={checkin.isPending}
                    onClick={() => checkin.mutate(item.qr_code)}
                  >
                    Check in
                  </Button>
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
