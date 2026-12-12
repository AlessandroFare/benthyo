import { ArrowDown, ArrowUp, type LucideIcon } from "lucide-react";
import { motion, useReducedMotion } from "framer-motion";
import { AnimatedNumber } from "@/components/shared/AnimatedNumber";
import { cn } from "@/lib/utils";

interface KpiCardProps {
  label: string;
  value: string | number;
  sub?: string;
  icon: LucideIcon;
  /** Optional sparkline data points (numbers, e.g. last 12 months). */
  spark?: number[];
  /** Percent change vs. previous period. */
  trend?: number;
  /** Kept for API compatibility; the chart system uses one data tone. */
  accent?: "primary" | "success" | "warning" | "info";
  onClick?: () => void;
  decimals?: number;
}

/**
 * DataTile (02 §C.4): uppercase label, JetBrains Mono figure/trend,
 * one hairline of history. No colored caps, no lifted cards.
 */
export function KpiCard({
  label,
  value,
  sub,
  icon: Icon,
  spark,
  trend,
  onClick,
  decimals = 0,
}: KpiCardProps) {
  const positive = (trend ?? 0) >= 0;
  // The count-up itself is AnimatedNumber, already reduced-motion gated;
  // only this sparkline draw (pathLength, not a transform) needs a gate.
  const reduceMotion = useReducedMotion();

  const sparkline = (spark ?? []).slice(-12);
  const max = Math.max(1, ...sparkline);
  const w = 120;
  const h = 28;
  const stepX = sparkline.length > 1 ? w / (sparkline.length - 1) : w;
  const points = sparkline
    .map((v, i) => {
      const x = i * stepX;
      const y = h - (v / max) * h;
      return `${x.toFixed(1)},${y.toFixed(1)}`;
    })
    .join(" ");

  return (
    <div
      onClick={onClick}
      className={cn(
        "bg-card p-4",
        onClick && "cursor-pointer transition-colors hover:bg-water/30",
      )}
    >
      <div className="flex items-start justify-between gap-3">
        <p className="label-chart pt-0.5 text-muted-foreground">{label}</p>
        <Icon className="h-3.5 w-3.5 shrink-0 text-muted-foreground" />
      </div>
      <div className="mt-2 flex items-baseline gap-2">
        <span className="font-mono text-[30px] leading-none tabular-nums text-foreground">
          {typeof value === "number" ? (
            <AnimatedNumber value={value} decimals={decimals} />
          ) : (
            value
          )}
        </span>
        {typeof trend === "number" && (
          <span
            className={cn(
              "inline-flex items-center gap-0.5 font-mono text-[11px] font-semibold tabular-nums",
              positive ? "text-primary" : "text-status-err",
            )}
          >
            {positive ? (
              <ArrowUp className="h-3 w-3" />
            ) : (
              <ArrowDown className="h-3 w-3" />
            )}
            {Math.abs(trend).toFixed(0)}%
          </span>
        )}
      </div>
      {sub && (
        <p className="mt-1 text-xs leading-relaxed text-muted-foreground">
          {sub}
        </p>
      )}
      {sparkline.length > 1 && (
        <svg
          className="mt-3 h-7 w-full"
          viewBox={`0 0 ${w} ${h}`}
          preserveAspectRatio="none"
          aria-hidden="true"
        >
          <motion.polyline
            points={points}
            fill="none"
            stroke="hsl(var(--primary))"
            strokeWidth={1}
            strokeLinejoin="round"
            initial={reduceMotion ? false : { pathLength: 0 }}
            animate={{ pathLength: 1 }}
            transition={{ duration: 0.9, ease: "easeOut", delay: 0.1 }}
          />
        </svg>
      )}
    </div>
  );
}
