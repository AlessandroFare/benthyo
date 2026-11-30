import { useState } from "react";
import { useMutation, useQuery, useQueryClient } from "@tanstack/react-query";
import { CreditCard } from "lucide-react";
import { api } from "@/lib/api-client";
import { useToast } from "@/components/shared/Toast";
import { Badge } from "@/components/ui/badge";
import { Button } from "@/components/ui/button";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

type PaymentSettings = {
  connected: boolean;
  publishable_key: string | null;
  updated_at: string | null;
};

/**
 * Bring-your-own Stripe. The centre pastes the key from its own Stripe
 * dashboard: money lands in the centre's account and Benthyo never touches it.
 * Without a key, a booking is confirmed and paid at the centre.
 */
export function OperatorPayments() {
  const { toast } = useToast();
  const queryClient = useQueryClient();
  const [secretKey, setSecretKey] = useState("");
  const [publishableKey, setPublishableKey] = useState("");

  const settings = useQuery({
    queryKey: ["operator-payment-settings"],
    queryFn: () => api.get<PaymentSettings>("/operators/me/payment-settings"),
  });

  const save = useMutation({
    mutationFn: () =>
      api.put<PaymentSettings>("/operators/me/payment-settings", {
        secret_key: secretKey,
        publishable_key: publishableKey || undefined,
      }),
    onSuccess: () => {
      setSecretKey("");
      queryClient.invalidateQueries({ queryKey: ["operator-payment-settings"] });
      toast({ title: "Stripe connected", description: "New bookings can be paid online." });
    },
    onError: (error: Error) =>
      toast({ title: "Stripe refused the key", description: error.message, variant: "error" }),
  });

  const remove = useMutation({
    mutationFn: () => api.delete<PaymentSettings>("/operators/me/payment-settings"),
    onSuccess: () => {
      queryClient.invalidateQueries({ queryKey: ["operator-payment-settings"] });
      toast({
        title: "Online payment disconnected",
        description: "Bookings are confirmed and paid at the centre.",
      });
    },
  });

  const connected = settings.data?.connected ?? false;

  return (
    <Card>
      <CardHeader>
        <CardTitle className="flex items-center gap-2">
          <CreditCard className="h-5 w-5" />
          Payments
          {connected ? (
            <Badge variant="success">Stripe connected</Badge>
          ) : (
            <Badge variant="outline">Pay at the centre</Badge>
          )}
        </CardTitle>
        <CardDescription>
          Take card payments on your own Stripe account. Benthyo never holds the money, and
          without a key a booking is simply confirmed and paid at the desk.
        </CardDescription>
      </CardHeader>
      <CardContent className="space-y-4">
        {connected ? (
          <div className="space-y-3">
            <p className="text-[13px] text-muted-foreground">
              Connected {settings.data?.updated_at ? new Date(settings.data.updated_at).toLocaleDateString() : ""}.
              Divers pay through Stripe Checkout and the seat confirms itself.
            </p>
            <Button
              variant="outline"
              onClick={() => remove.mutate()}
              disabled={remove.isPending}
            >
              Disconnect Stripe
            </Button>
          </div>
        ) : (
          <>
            <div className="space-y-2">
              <Label htmlFor="stripe-secret">Secret key</Label>
              <Input
                id="stripe-secret"
                type="password"
                autoComplete="off"
                placeholder="sk_live_…"
                value={secretKey}
                onChange={(event) => setSecretKey(event.target.value)}
              />
              <p className="text-[12px] text-muted-foreground">
                Stripe → Developers → API keys. The key is tested against Stripe before it is
                saved, then stored encrypted and never shown again.
              </p>
            </div>
            <div className="space-y-2">
              <Label htmlFor="stripe-public">Publishable key (optional)</Label>
              <Input
                id="stripe-public"
                placeholder="pk_live_…"
                value={publishableKey}
                onChange={(event) => setPublishableKey(event.target.value)}
              />
            </div>
            <Button
              onClick={() => save.mutate()}
              disabled={save.isPending || !secretKey.trim()}
            >
              {save.isPending ? "Checking with Stripe…" : "Connect Stripe"}
            </Button>
          </>
        )}
      </CardContent>
    </Card>
  );
}
