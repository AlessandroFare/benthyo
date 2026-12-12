import { type ReactNode } from "react";
import { motion, useReducedMotion } from "framer-motion";
import { cn } from "@/lib/utils";

/**
 * A status stamp: a word, a shape and a dot. Hue is reserved for what
 * needs attention; everything else stays ink on paper.
 */
export type StatusTone = "success" | "warning" | "error" | "info" | "neutral";

interface StatusPillProps {
  tone?: StatusTone;
  children: ReactNode;
  /** Show the live dot. Default true. */
  pulse?: boolean;
  className?: string;
}

const TONE_STYLES: Record<
  StatusTone,
  { dot: string; border: string; bg: string; text: string }
> = {
  success: {
    dot: "bg-status-ok",
    border: "border-status-ok",
    bg: "bg-status-ok-bg",
    text: "text-status-ok",
  },
  warning: {
    dot: "bg-status-warn",
    border: "border-status-warn",
    bg: "bg-status-warn-bg",
    text: "text-status-warn",
  },
  error: {
    dot: "bg-status-err",
    border: "border-status-err",
    bg: "bg-status-err-bg",
    text: "text-status-err",
  },
  info: {
    dot: "bg-contour",
    border: "border-border",
    bg: "bg-transparent",
    text: "text-muted-foreground",
  },
  neutral: {
    dot: "bg-muted-foreground/60",
    border: "border-border",
    bg: "bg-transparent",
    text: "text-muted-foreground",
  },
};

export function StatusPill({
  tone = "neutral",
  children,
  pulse = true,
  className,
}: StatusPillProps) {
  const styles = TONE_STYLES[tone];
  // MotionConfig only stops transform/layout values; this pulse animates
  // opacity on a loop, so it needs its own reduced-motion gate.
  const reduceMotion = useReducedMotion();
  return (
    <span
      className={cn(
        "inline-flex items-center gap-1.5 rounded-sm border px-1.5 py-0.5 text-[11px] font-semibold uppercase leading-none tracking-[0.08em]",
        styles.border,
        styles.bg,
        styles.text,
        className,
      )}
    >
      <span className="relative flex h-1 w-1">
        {pulse && !reduceMotion && (
          <motion.span
            className={cn("absolute inline-flex h-full w-full", styles.dot)}
            animate={{ opacity: [1, 0.25] }}
            transition={{ duration: 2.4, repeat: Infinity, ease: "easeInOut" }}
          />
        )}
        <span className={cn("relative inline-flex h-1 w-1", styles.dot)} />
      </span>
      {children}
    </span>
  );
}
