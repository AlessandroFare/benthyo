import { motion, useReducedMotion } from "framer-motion";
import { cn } from "@/lib/utils";

interface MetricStripProps {
  metrics: Array<{
    id: string;
    label: string;
    value: string;
    active?: boolean;
    onClick?: () => void;
  }>;
}

/** A row of chart readings used as filters, not a row of KPI cards. */
export function MetricStrip({ metrics }: MetricStripProps) {
  const reduceMotion = useReducedMotion();
  return (
    <div className="grid gap-px overflow-hidden rounded-lg border border-border bg-border grid-cols-2 xl:grid-cols-4">
      {metrics.map((metric, i) => (
        <motion.button
          key={metric.id}
          type="button"
          onClick={metric.onClick}
          initial={reduceMotion ? false : { opacity: 0 }}
          animate={{ opacity: 1 }}
          transition={{
            delay: reduceMotion ? 0 : i * 0.04,
            duration: reduceMotion ? 0 : 0.2,
            ease: "easeOut",
          }}
          className={cn(
            "relative bg-card px-4 py-3 text-left transition-colors",
            metric.onClick && "hover:bg-water/40",
            metric.active && "bg-water/50",
          )}
        >
          <p className="label-chart text-muted-foreground">{metric.label}</p>
          <p className="mt-1 font-mono text-xl leading-none text-foreground tabular-nums">
            {metric.value}
          </p>
          {metric.active && (
            <motion.span
              layoutId="metric-strip-indicator"
              className="absolute inset-x-0 bottom-0 h-0.5 bg-foreground"
            />
          )}
        </motion.button>
      ))}
    </div>
  );
}
