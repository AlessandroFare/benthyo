import { AlertTriangle, CheckCircle2, ShieldAlert } from "lucide-react";
import type { SlotReadiness } from "@/hooks/useSlots";
import { cn } from "@/lib/utils";

/**
 * Display-only readiness summary (02 §C.3). Reads the backend outcomes
 * from `useSlotReadiness` as-is; it never mutates bookings or diver state.
 */
export type ReadinessLevel = "ok" | "attention" | "blocking";

export function readinessLevel(diver: SlotReadiness): ReadinessLevel {
  if (
    !diver.cert_ok ||
    (diver.nitrox_required && !diver.nitrox_ok) ||
    !diver.insurance_ok ||
    !diver.medical_ok
  ) {
    return "blocking";
  }
  return diver.rusty ? "attention" : "ok";
}

const LEVEL_META: Record<
  ReadinessLevel,
  { word: string; Icon: typeof CheckCircle2; classes: string }
> = {
  ok: {
    word: "Ready",
    Icon: CheckCircle2,
    classes: "border-status-ok bg-status-ok-bg text-status-ok",
  },
  attention: {
    word: "Needs attention",
    Icon: AlertTriangle,
    classes: "border-status-warn bg-status-warn-bg text-status-warn",
  },
  blocking: {
    word: "Blocked",
    Icon: ShieldAlert,
    classes: "border-status-err bg-status-err-bg text-status-err",
  },
};

const RANK: Record<ReadinessLevel, number> = { ok: 0, attention: 1, blocking: 2 };

export function ReadinessLevelBadge({ diver }: { diver: SlotReadiness }) {
  const level = readinessLevel(diver);
  const { word, Icon, classes } = LEVEL_META[level];
  return (
    <span
      className={cn(
        "inline-flex items-center gap-1 rounded-sm border px-1.5 py-0.5 text-[11px] font-semibold uppercase leading-none tracking-[0.08em]",
        classes,
      )}
    >
      <Icon className="h-3 w-3" aria-hidden="true" />
      {word}
    </span>
  );
}

export function ReadinessBanner({ readiness }: { readiness: SlotReadiness[] }) {
  if (readiness.length === 0) return null;

  const counts: Record<ReadinessLevel, number> = { ok: 0, attention: 0, blocking: 0 };
  let worst: ReadinessLevel = "ok";
  for (const diver of readiness) {
    const level = readinessLevel(diver);
    counts[level] += 1;
    if (RANK[level] > RANK[worst]) worst = level;
  }
  const { word, Icon, classes } = LEVEL_META[worst];

  return (
    <section
      role="region"
      aria-label="Readiness summary"
      className={cn("flex flex-wrap items-center gap-x-3 gap-y-1 border px-3 py-2.5 text-[13px]", classes)}
    >
      <span className="inline-flex items-center gap-1.5 font-semibold">
        <Icon className="h-4 w-4" aria-hidden="true" />
        {worst === "ok"
          ? "All divers ready"
          : worst === "attention"
            ? "Some divers need attention"
            : "Some divers are blocked"}
      </span>
      <span className="font-mono tabular-nums">
        {word}: {counts[worst]} · Ready {counts.ok} · Attention {counts.attention} · Blocked{" "}
        {counts.blocking}
      </span>
    </section>
  );
}
