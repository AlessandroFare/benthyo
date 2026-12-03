import { useState } from "react";
import { Copy, Ticket } from "lucide-react";
import { useCreateCredit, useCredits, type CreditRow } from "@/hooks/useCredits";
import { Button } from "@/components/ui/button";
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from "@/components/ui/select";
import { Badge } from "@/components/ui/badge";
import { EmptyState } from "@/components/shared/EmptyState";
import { PageSkeleton } from "@/components/shared/LoadingSkeleton";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { useToast } from "@/components/shared/Toast";

function divesLabel(row: CreditRow) {
  const left = Math.max(0, row.dives_total - row.dives_used);
  return `${left} of ${row.dives_total} left`;
}

export function PackagesPage() {
  const { toast } = useToast();
  const { data, isLoading, isError, refetch } = useCredits();
  const createCredit = useCreateCredit();

  const [label, setLabel] = useState("");
  const [kind, setKind] = useState<"package" | "voucher">("package");
  const [dives, setDives] = useState("5");
  const [expires, setExpires] = useState("");

  if (isLoading) return <PageSkeleton />;

  const create = () => {
    createCredit.mutate(
      { label: label.trim(), kind, dives: Number(dives) || 1, expires_at: expires || null },
      {
        onSuccess: (result) => {
          toast({
            title: 'Package created',
            description: `Code ${result.code}. Give it to the diver to redeem in the app.`,
          });
          setLabel("");
          setDives("5");
          setExpires("");
        },
        onError: (error: Error) =>
          toast({ title: "Could not create", description: error.message, variant: "error" }),
      },
    );
  };

  return (
    <AnimatedPage>
      <AnimatedItem>
        <Card>
          <CardHeader>
            <CardTitle>New package or voucher</CardTitle>
            <CardDescription>
              A package is a bundle of dives; a voucher is a single gift dive. The diver
              redeems the code in the app and pays a booking with it.
            </CardDescription>
          </CardHeader>
          <CardContent className="grid gap-3 sm:grid-cols-4">
            <div className="sm:col-span-2">
              <Label htmlFor="label">Name</Label>
              <Input
                id="label"
                value={label}
                onChange={(e) => setLabel(e.target.value)}
                placeholder="10-dive card"
              />
            </div>
            <div>
              <Label htmlFor="kind">Type</Label>
              <Select
                value={kind}
                onValueChange={(v) => setKind(v as "package" | "voucher")}
              >
                <SelectTrigger id="kind">
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  <SelectItem value="package">Package (bundle of dives)</SelectItem>
                  <SelectItem value="voucher">Voucher (single gift dive)</SelectItem>
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label htmlFor="dives">Dives</Label>
              <Input
                id="dives"
                inputMode="numeric"
                value={dives}
                onChange={(e) => setDives(e.target.value)}
                placeholder="5"
              />
            </div>
            <div>
              <Label htmlFor="expires">Expires (optional)</Label>
              <Input
                id="expires"
                type="date"
                value={expires}
                onChange={(e) => setExpires(e.target.value)}
              />
            </div>
            <div className="flex items-end sm:col-span-1">
              <Button disabled={!label.trim() || createCredit.isPending} onClick={create}>
                {createCredit.isPending ? "Creating…" : "Create"}
              </Button>
            </div>
          </CardContent>
        </Card>
      </AnimatedItem>

      <AnimatedItem>
        {isError ? (
          <EmptyState
            icon={Ticket}
            title="Couldn't load packages"
            description="There was a problem fetching your packages and vouchers."
            actionLabel="Retry"
            onAction={() => refetch()}
          />
        ) : !data?.length ? (
          <EmptyState
            icon={Ticket}
            title="No packages yet"
            description="Create a package or a gift voucher and hand its code to the diver."
          />
        ) : (
          <div className="grid gap-3">
            {data.map((row) => (
              <Card key={row.id} className="transition-colors hover:bg-water/30">
                <CardContent className="flex flex-wrap items-center justify-between gap-3 py-4">
                  <div className="min-w-0">
                    <div className="flex flex-wrap items-center gap-2">
                      <span className="font-medium">{row.label}</span>
                      <Badge variant="outline">{row.kind}</Badge>
                      {row.claimed_by ? (
                        <Badge variant="success">@{row.claimed_by}</Badge>
                      ) : (
                        <Badge variant="warning">unclaimed</Badge>
                      )}
                    </div>
                    <p className="text-[13px] text-muted-foreground">
                      {divesLabel(row)}
                      {row.expires_at ? ` · expires ${row.expires_at.slice(0, 10)}` : ""}
                    </p>
                  </div>
                  <div className="flex items-center gap-2">
                    <code className="border border-border bg-muted px-2 py-1 text-[13px] tracking-[0.15em]">
                      {row.code}
                    </code>
                    <Button
                      size="sm"
                      variant="outline"
                      onClick={() => {
                        navigator.clipboard?.writeText(row.code);
                        toast({ title: "Code copied", description: row.code });
                      }}
                    >
                      <Copy className="mr-1 h-3.5 w-3.5" />
                      Copy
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