import { useEffect, useState } from "react";
import { Loader2 } from "lucide-react";
import { Button } from "@/components/ui/button";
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
import {
  useSaveBriefing,
  useSaveBriefingPoints,
  useSiteBriefing,
} from "@/hooks/useSites";

const LANGUAGES = [
  { value: "en", label: "English" },
  { value: "it", label: "Italiano" },
  { value: "es", label: "Español" },
  { value: "fr", label: "Français" },
];

interface SiteBriefingDialogProps {
  siteId: string | null;
  siteName: string;
  onClose: () => void;
}

interface FormState {
  language: string;
  entry_notes: string;
  exit_notes: string;
  mooring_notes: string;
  hazards: string;
  entry_lat: string;
  entry_lng: string;
  exit_lat: string;
  exit_lng: string;
  mooring_lat: string;
  mooring_lng: string;
}

const EMPTY: FormState = {
  language: "en",
  entry_notes: "",
  exit_notes: "",
  mooring_notes: "",
  hazards: "",
  entry_lat: "",
  entry_lng: "",
  exit_lat: "",
  exit_lng: "",
  mooring_lat: "",
  mooring_lng: "",
};

function num(value: string): number | null {
  const n = Number.parseFloat(value);
  return Number.isFinite(n) ? n : null;
}

export function SiteBriefingDialog({ siteId, siteName, onClose }: SiteBriefingDialogProps) {
  const { toast } = useToast();
  const [language, setLanguage] = useState("en");
  const [form, setForm] = useState<FormState>(EMPTY);
  const briefing = useSiteBriefing(siteId, language);
  const saveBriefing = useSaveBriefing();
  const savePoints = useSaveBriefingPoints();

  useEffect(() => {
    if (!briefing.data) return;
    const b = briefing.data;
    setForm({
      language,
      entry_notes: b.entry_notes ?? "",
      exit_notes: b.exit_notes ?? "",
      mooring_notes: b.mooring_notes ?? "",
      hazards: b.hazards ?? "",
      entry_lat: b.entry_lat?.toString() ?? "",
      entry_lng: b.entry_lng?.toString() ?? "",
      exit_lat: b.exit_lat?.toString() ?? "",
      exit_lng: b.exit_lng?.toString() ?? "",
      mooring_lat: b.mooring_lat?.toString() ?? "",
      mooring_lng: b.mooring_lng?.toString() ?? "",
    });
  }, [briefing.data, language]);

  const set = (key: keyof FormState) => (event: { target: { value: string } }) =>
    setForm((prev) => ({ ...prev, [key]: event.target.value }));

  async function handleSave() {
    if (!siteId) return;
    try {
      await saveBriefing.mutateAsync({
        siteId,
        input: {
          language,
          entry_notes: form.entry_notes || undefined,
          exit_notes: form.exit_notes || undefined,
          mooring_notes: form.mooring_notes || undefined,
          hazards: form.hazards || undefined,
        },
      });
      await savePoints.mutateAsync({
        siteId,
        points: {
          entry_lat: num(form.entry_lat),
          entry_lng: num(form.entry_lng),
          exit_lat: num(form.exit_lat),
          exit_lng: num(form.exit_lng),
          mooring_lat: num(form.mooring_lat),
          mooring_lng: num(form.mooring_lng),
        },
      });
      toast({
        title: "Briefing saved",
        description: "Divers see it on the site page before they book.",
        variant: "success",
      });
      onClose();
    } catch (err) {
      toast({
        title: "Could not save briefing",
        description: (err as Error).message,
        variant: "error",
      });
    }
  }

  const saving = saveBriefing.isPending || savePoints.isPending;

  return (
    <Dialog open={Boolean(siteId)} onOpenChange={(open) => !open && onClose()}>
      <DialogContent className="max-h-[90vh] overflow-y-auto sm:max-w-2xl">
        <DialogHeader>
          <DialogTitle>Briefing — {siteName || "this site"}</DialogTitle>
          <DialogDescription>
            How to get in, where the mooring is and what to watch for. This is the text divers
            read on the boat.
          </DialogDescription>
        </DialogHeader>

        <div className="space-y-2">
          <Label htmlFor="briefing-language">Language</Label>
          <select
            id="briefing-language"
            className="h-9 w-full rounded-sm border border-input bg-card px-3 text-[13px]"
            value={language}
            onChange={(e) => {
              setLanguage(e.target.value);
              setForm((prev) => ({ ...prev, language: e.target.value }));
            }}
          >
            {LANGUAGES.map((lang) => (
              <option key={lang.value} value={lang.value}>
                {lang.label}
              </option>
            ))}
          </select>
          {briefing.isLoading && (
            <p className="text-[11px] text-muted-foreground">Loading existing briefing…</p>
          )}
        </div>

        <div className="grid gap-4 sm:grid-cols-2">
          <div className="space-y-2">
            <Label htmlFor="briefing-entry">Entry</Label>
            <Textarea
              id="briefing-entry"
              rows={4}
              value={form.entry_notes}
              onChange={set("entry_notes")}
              placeholder="Giant stride from the stern, descend on the line."
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="briefing-exit">Exit</Label>
            <Textarea
              id="briefing-exit"
              rows={4}
              value={form.exit_notes}
              onChange={set("exit_notes")}
              placeholder="Blue-green buoy at 5 m, safety stop, ladder on the port side."
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="briefing-mooring">Mooring</Label>
            <Textarea
              id="briefing-mooring"
              rows={4}
              value={form.mooring_notes}
              onChange={set("mooring_notes")}
              placeholder="Mooring line north of the wreck, avoid anchoring on the seagrass."
            />
          </div>
          <div className="space-y-2">
            <Label htmlFor="briefing-hazards">Hazards</Label>
            <Textarea
              id="briefing-hazards"
              rows={4}
              value={form.hazards}
              onChange={set("hazards")}
              placeholder="Fishing nets on the south side, current picks up after noon."
            />
          </div>
        </div>

        <div className="space-y-3 rounded-sm border border-border p-3">
          <p className="text-[11px] uppercase tracking-[0.08em] text-muted-foreground">
            Map markers — optional, decimal degrees
          </p>
          {(
            [
              ["Entry", "entry_lat", "entry_lng"],
              ["Exit", "exit_lat", "exit_lng"],
              ["Mooring", "mooring_lat", "mooring_lng"],
            ] as const
          ).map(([label, latKey, lngKey]) => (
            <div key={label} className="grid grid-cols-[70px_1fr_1fr] items-center gap-2">
              <span className="text-[12px] text-muted-foreground">{label}</span>
              <Input
                aria-label={`${label} latitude`}
                placeholder="Lat"
                value={form[latKey]}
                onChange={set(latKey)}
                inputMode="decimal"
              />
              <Input
                aria-label={`${label} longitude`}
                placeholder="Lng"
                value={form[lngKey]}
                onChange={set(lngKey)}
                inputMode="decimal"
              />
            </div>
          ))}
        </div>

        <DialogFooter>
          <Button variant="outline" onClick={onClose} disabled={saving}>
            Cancel
          </Button>
          <Button variant="signal" onClick={handleSave} disabled={saving}>
            {saving && <Loader2 className="mr-1 h-4 w-4 animate-spin" />}
            Save briefing
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}