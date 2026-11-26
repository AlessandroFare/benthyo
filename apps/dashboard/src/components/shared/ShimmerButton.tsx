import { forwardRef, type ButtonHTMLAttributes, type ReactNode } from "react";
import { type HTMLMotionProps } from "framer-motion";
import { Button } from "@/components/ui/button";
import { cn } from "@/lib/utils";

/**
 * The one action on a page. It is the signal-orange button; everything
 * else uses the default deep-water button.
 */
type ShimmerButtonProps = Omit<HTMLMotionProps<"button">, "children"> & {
  children: ReactNode;
  /** Ignored: the chart system has one action colour. */
  colorClass?: string;
};

export const ShimmerButton = forwardRef<HTMLButtonElement, ShimmerButtonProps>(
  ({ className, children, ...props }, ref) => (
    <Button
      ref={ref}
      variant="signal"
      className={cn(className)}
      {...(props as ButtonHTMLAttributes<HTMLButtonElement>)}
    >
      {children}
    </Button>
  ),
);
ShimmerButton.displayName = "ShimmerButton";
