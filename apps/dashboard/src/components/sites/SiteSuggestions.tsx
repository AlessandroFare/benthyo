import { useState, type FormEvent } from "react";
import { Loader2, MapPinned } from "lucide-react";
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
} from "@/components/ui/dialog";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";
import { Textarea } from "@/components/ui/textarea";
import { useToast } from "@/components/shared/Toast";
import { useAuth } from "@/contexts/AuthContext";
import {
  useMySiteSuggestions,
  useSubmitSiteSuggestion,
  type SiteSuggestionInput,
} from "@/hooks/useSites";
import { formatDate } from "@/lib/utils";

const DIFFICULTIES = ["beginner", "intermediate", "advanced", "technical"];
const SITE_TYPES = ["reef", "wall", "wreck", "cave", "pinnacle", "muck", "other"];
const ACCESS_TYPES = ["shore", "boat", "liveaboard"];

const EMPTY = {
  name: "",
  country_code: "",
  region: "",
  description: "",
  lat: "",
  lng: "",
  depth_min: "",
  depth_max: "",
  difficulty: "beginner",
  site_type: "reef",
  access_type: "boat",
  notes: "",
};

/**
 * The dashboard reads the catalogue to link an existing site; this is the other
 * half — a centre can propose one that is missing. It writes to
 * `site_submissions` exactly like the app, so a moderator reviews it before it
 * becomes public.
 */
export function SuggestSiteDialog({
  open,
  onOpenChange,
}: {
  open: boolean;
  onOpenChange: (open: boolean) => void;
}) {
  const { user } = useAuth();
  const { toast } = useToast();
  const submit = useSubmitSiteSuggestion(user?.id);
  const [form, setForm] = useState(EMPTY);
  const [error, setError] = useState<string | null>(null);

  function set<K extends keyof typeof EMPTY>(key: K, value: string) {
    setForm((prev) => ({ ...prev, [key]: value }));
  }

  function close() {
    setForm(EMPTY);
    setError(null);
    onOpenChange(false);
  }

  function useMyLocation() {
    if (!navigator.geolocation) {
      setError("This browser cannot read your location. Type the coordinates.");
      return;
    }
    navigator.geolocation.getCurrentPosition(
      (pos) => {
        set("lat", pos.coords.latitude.toFixed(5));
        set("lng", pos.coords.longitude.toFixed(5));
      },
      () => setError("Location permission was denied. Type the coordinates."),
      { enableHighAccuracy: true, timeout: 10_000 },
    );
  }

  async function handleSubmit(e: FormEvent) {
    e.preventDefault();
    setError(null);

    const lat = Number(form.lat);
    const lng = Number(form.lng);
    const depthMin = Number(form.depth_min);
    const depthMax = Number(form.depth_max);

    if (form.name.trim().length < 3) return setError("Name the site");
    if (!/^[A-Za-z]{2}$/.test(form.country_code.trim())) {
      return setError("Use the 2-letter country code, e.g. IT");
    }
    if (!form.lat.trim() || !form.lng.trim()) {
      return setError("Add the site coordinates");
    }
    if (!Number.isFinite(lat) || lat < -90 || lat > 90) {
      return setError("Latitude must be between -90 and 90");
    }
    if (!Number.isFinite(lng) || lng < -180 || lng > 180) {
      return setError("Longitude must be between -180 and 180");
    }
    if (!form.depth_min.trim() || !form.depth_max.trim()) {
      return setError("Add the depth range");
    }
    if (!Number.isFinite(depthMin) || depthMin < 0) {
      return setError("Minimum depth must be a number");
    }
    if (!Number.isFinite(depthMax) || depthMax < depthMin) {
      return setError("Maximum depth must be at least the minimum");
    }

    const input: SiteSuggestionInput = {
      name: form.name.trim(),
      country_code: form.country_code.trim().toUpperCase(),
      region: form.region.trim(),
      description: form.description.trim(),
      lat,
      lng,
      depth_min: depthMin,
      depth_max: depthMax,
      difficulty: form.difficulty,
      site_type: form.site_type,
      access_type: form.access_type,
      notes: form.notes.trim(),
    };

    try {
      await submit.mutateAsync(input);
      toast({
        title: "Site sent for review",
        description: "A moderator checks it before it appears in the catalogue.",
        variant: "success",
      });
      close();
    } catch (err) {
      setError(err instanceof Error ? err.message : "Could not send the site.");
    }
  }

  return (
    <Dialog open={open} onOpenChange={(next) => (next ? onOpenChange(true) : close())}>
      <DialogContent className="max-h-[85vh] overflow-y-auto">
        <DialogHeader>
          <DialogTitle>Suggest a new dive site</DialogTitle>
          <DialogDescription>
            Missing from the catalogue? Add it here. A moderator reviews the
            coordinates and details before the site goes live.
          </DialogDescription>
        </DialogHeader>

        <form onSubmit={handleSubmit} className="grid gap-3 sm:grid-cols-2">
          <div className="space-y-1.5 sm:col-span-2">
            <Label htmlFor="suggest-name">Site name</Label>
            <Input
              id="suggest-name"
              value={form.name}
              onChange={(e) => set("name", e.target.value)}
              placeholder="Secca del Bue"
              autoFocus
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="suggest-region">Region</Label>
            <Input
              id="suggest-region"
              value={form.region}
              onChange={(e) => set("region", e.target.value)}
              placeholder="Sicily"
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="suggest-country">Country code</Label>
            <Input
              id="suggest-country"
              value={form.country_code}
              onChange={(e) => set("country_code", e.target.value)}
              maxLength={2}
              placeholder="IT"
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="suggest-lat">Latitude</Label>
            <Input
              id="suggest-lat"
              value={form.lat}
              onChange={(e) => set("lat", e.target.value)}
              inputMode="decimal"
              placeholder="38.70780"
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="suggest-lng">Longitude</Label>
            <div className="flex gap-2">
              <Input
                id="suggest-lng"
                value={form.lng}
                onChange={(e) => set("lng", e.target.value)}
                inputMode="decimal"
                placeholder="13.17730"
              />
              <Button type="button" variant="outline" onClick={useMyLocation}>
                <MapPinned className="h-4 w-4" />
                Use mine
              </Button>
            </div>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="suggest-depth-min">Min depth (m)</Label>
            <Input
              id="suggest-depth-min"
              value={form.depth_min}
              onChange={(e) => set("depth_min", e.target.value)}
              inputMode="decimal"
              placeholder="12"
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="suggest-depth-max">Max depth (m)</Label>
            <Input
              id="suggest-depth-max"
              value={form.depth_max}
              onChange={(e) => set("depth_max", e.target.value)}
              inputMode="decimal"
              placeholder="32"
            />
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="suggest-difficulty">Difficulty</Label>
            <select
              id="suggest-difficulty"
              value={form.difficulty}
              onChange={(e) => set("difficulty", e.target.value)}
              className="h-10 w-full rounded-sm border border-border bg-background px-3 text-[13px] text-foreground"
            >
              {DIFFICULTIES.map((d) => (
                <option key={d} value={d}>
                  {d}
                </option>
              ))}
            </select>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="suggest-type">Site type</Label>
            <select
              id="suggest-type"
              value={form.site_type}
              onChange={(e) => set("site_type", e.target.value)}
              className="h-10 w-full rounded-sm border border-border bg-background px-3 text-[13px] text-foreground"
            >
              {SITE_TYPES.map((t) => (
                <option key={t} value={t}>
                  {t}
                </option>
              ))}
            </select>
          </div>

          <div className="space-y-1.5">
            <Label htmlFor="suggest-access">Access</Label>
            <select
              id="suggest-access"
              value={form.access_type}
              onChange={(e) => set("access_type", e.target.value)}
              className="h-10 w-full rounded-sm border border-border bg-background px-3 text-[13px] text-foreground"
            >
              {ACCESS_TYPES.map((a) => (
                <option key={a} value={a}>
                  {a}
                </option>
              ))}
            </select>
          </div>

          <div className="space-y-1.5 sm:col-span-2">
            <Label htmlFor="suggest-description">What is the site like?</Label>
            <Textarea
              id="suggest-description"
              value={form.description}
              onChange={(e) => set("description", e.target.value)}
              placeholder="Entry, depth, marine life, hazards…"
            />
          </div>

          <div className="space-y-1.5 sm:col-span-2">
            <Label htmlFor="suggest-notes">How do you know it? (for the reviewer)</Label>
            <Textarea
              id="suggest-notes"
              value={form.notes}
              onChange={(e) => set("notes", e.target.value)}
              placeholder="Local name, who dives it, chart reference…"
            />
          </div>

          {error && <p className="text-[13px] text-signal sm:col-span-2">{error}</p>}

          <DialogFooter className="sm:col-span-2">
            <Button type="button" variant="outline" onClick={close}>
              Cancel
            </Button>
            <Button type="submit" variant="signal" disabled={submit.isPending}>
              {submit.isPending ? (
                <>
                  <Loader2 className="h-4 w-4 animate-spin" />
                  Sending…
                </>
              ) : (
                "Send for review"
              )}
            </Button>
          </DialogFooter>
        </form>
      </DialogContent>
    </Dialog>
  );
}

/**
 * The centre's own suggestions and where each one stands. Approved rows can be
 * linked to the centre with one click, which closes the loop without a second
 * search.
 */
export function MySiteSuggestions({
  linkedSiteIds,
  onLink,
}: {
  linkedSiteIds: Set<string>;
  onLink: (diveSiteId: string) => Promise<void>;
}) {
  const { user } = useAuth();
  const { data, isLoading } = useMySiteSuggestions(user?.id);
  const [linking, setLinking] = useState<string | null>(null);

  if (isLoading || !data?.length) return null;

  async function link(id: string) {
    setLinking(id);
    try {
      await onLink(id);
    } finally {
      setLinking(null);
    }
  }

  return (
    <Card>
      <CardHeader>
        <CardTitle>Your site suggestions</CardTitle>
        <CardDescription>
          Sites you proposed, waiting for review or already published.
        </CardDescription>
      </CardHeader>
      <CardContent>
        <ul className="divide-y divide-border border-y border-border">
          {data.map((row) => {
            const approved = row.status === "approved";
            const rejected = row.status === "rejected";
            const canLink =
              approved &&
              row.created_site_id &&
              !linkedSiteIds.has(row.created_site_id);

            return (
              <li key={row.id} className="flex flex-wrap items-center gap-3 py-3">
                <div className="min-w-0 flex-1">
                  <p className="font-medium text-foreground">{row.name}</p>
                  <p className="mt-0.5 text-[11px] text-muted-foreground">
                    {[row.region, row.country_code].filter(Boolean).join(", ") ||
                      "—"}{" "}
                    · {formatDate(row.created_at)}
                  </p>
                  {rejected && row.review_note && (
                    <p className="mt-1 text-[12px] text-signal">{row.review_note}</p>
                  )}
                </div>
                <Badge
                  variant="outline"
                  className={
                    approved
                      ? "border-primary/45 text-foreground"
                      : rejected
                        ? "border-signal/45 text-signal"
                        : "text-muted-foreground"
                  }
                >
                  {row.status}
                </Badge>
                {canLink && (
                  <Button
                    size="sm"
                    variant="outline"
                    disabled={linking === row.created_site_id}
                    onClick={() => link(row.created_site_id as string)}
                  >
                    {linking === row.created_site_id ? "Linking…" : "Link to my centre"}
                  </Button>
                )}
              </li>
            );
          })}
        </ul>
      </CardContent>
    </Card>
  );
}
