import { useState } from "react";
import { useCheckinRentalGear, useCreateRentalGear, useRentalGear, type RentalGearRow } from "@/hooks/useRentalGear";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { TableSkeleton } from "@/components/shared/LoadingSkeleton";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { EmptyState } from "@/components/shared/EmptyState";
import { useToast } from "@/components/shared/Toast";
import { ApiClientError } from "@/lib/api-client";
import { Lock, Package } from "lucide-react";

// A cylinder's legal checks: hydrostatic test every 5 years, visual inspection
// every 12 months. Past either date the tank must not be filled.
const CYLINDER_CYCLES: [keyof RentalGearRow, string, number][] = [
  ["last_hydro_date", "Hydro", 5],
  ["last_vip_date", "VIP", 1],
];

function overdueCylinderFlags(item: RentalGearRow): string[] {
  const today = new Date();
  today.setHours(0, 0, 0, 0);
  const flags: string[] = [];
  for (const [field, label, years] of CYLINDER_CYCLES) {
    const iso = item[field] as string | null;
    if (!iso) continue;
    const due = new Date(iso);
    due.setFullYear(due.getFullYear() + years);
    if (due <= today) flags.push(`${label} overdue`);
  }
  return flags;
}

export function RentalGearPage() {
  const { data, isLoading, isError, error, refetch } = useRentalGear();
  const createGear = useCreateRentalGear();
  const { toast } = useToast();
  const checkin = useCheckinRentalGear();
  const [label, setLabel] = useState("");
  const [gearType, setGearType] = useState("bcd");
  const [size, setSize] = useState("");
  const [material, setMaterial] = useState("");
  const [hydro, setHydro] = useState("");
  const [vip, setVip] = useState("");
  const isCylinder = gearType.trim().toLowerCase() === "tank";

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
              onClick={() =>
                createGear.mutate(
                  {
                    gear_type: gearType.trim() || "bcd",
                    label: label.trim(),
                    ...(isCylinder
                      ? {
                          tank_size_l: size.trim() ? Number(size) : undefined,
                          cylinder_material: material.trim() || undefined,
                          last_hydro_date: hydro || undefined,
                          last_vip_date: vip || undefined,
                        }
                      : {}),
                  },
                  {
                    // Clear only once the row is really saved: a failed
                    // register used to wipe the typed dates with no message.
                    onSuccess: () => {
                      setLabel("");
                      setSize("");
                      setMaterial("");
                      setHydro("");
                      setVip("");
                    },
                    onError: (err) =>
                      toast({
                        title: "Could not register this gear",
                        description: (err as Error).message,
                        variant: "error",
                      }),
                  },
                )
              }
            >
              Register
            </Button>
          </div>
          {isCylinder && (
            <>
              <div>
                <Label htmlFor="size">Cylinder size (L)</Label>
                <Input
                  id="size"
                  inputMode="decimal"
                  value={size}
                  onChange={(e) => setSize(e.target.value)}
                  placeholder="12"
                />
              </div>
              <div>
                <Label htmlFor="material">Material</Label>
                <Input
                  id="material"
                  value={material}
                  onChange={(e) => setMaterial(e.target.value)}
                  placeholder="steel"
                />
              </div>
              <div>
                <Label htmlFor="hydro">Last hydro test</Label>
                <Input
                  id="hydro"
                  type="date"
                  value={hydro}
                  onChange={(e) => setHydro(e.target.value)}
                />
              </div>
              <div>
                <Label htmlFor="vip">Last visual inspection</Label>
                <Input
                  id="vip"
                  type="date"
                  value={vip}
                  onChange={(e) => setVip(e.target.value)}
                />
              </div>
            </>
          )}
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
                    {item.gear_type}
                    {item.tank_size_l ? ` · ${item.tank_size_l} L` : ""}
                    {item.cylinder_material ? ` · ${item.cylinder_material}` : ""}
                    {" · "}QR {item.qr_code} · {item.dives_since_service}{" "}
                    {item.dives_since_service === 1 ? "dive" : "dives"} since service
                  </p>
                  {overdueCylinderFlags(item).map((flag) => (
                    <p
                      key={flag}
                      className="mt-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-status-err"
                    >
                      {flag}
                    </p>
                  ))}
                  {item.checked_out_to && (
                    <p className="mt-1 text-[11px] font-semibold uppercase tracking-[0.08em] text-status-err">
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
