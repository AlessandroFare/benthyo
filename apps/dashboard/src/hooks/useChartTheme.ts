import { useTheme } from "@/contexts/ThemeContext";

/**
 * Theme-aware chart styling for Recharts. The chart is drawn in ink on
 * paper: hairline grid, serif-free ticks, deep-water data.
 */
export function useChartTheme() {
  const { resolvedTheme } = useTheme();
  const isDark = resolvedTheme === "dark";

  return {
    isDark,
    gridStroke: isDark ? "hsl(183 20% 21%)" : "hsl(130 11% 80%)",
    tickFill: isDark ? "hsl(163 10% 62%)" : "hsl(170 9% 36%)",
    dataStroke: isDark ? "hsl(175 40% 52%)" : "hsl(176 52% 24%)",
    dataFill: isDark ? "hsl(182 48% 14%)" : "hsl(150 20% 86%)",
    accent: isDark ? "hsl(14 84% 62%)" : "hsl(9 72% 44%)",
    tooltipStyle: {
      backgroundColor: isDark ? "hsl(185 25% 12%)" : "hsl(80 26% 96%)",
      border: isDark ? "1px solid hsl(183 20% 21%)" : "1px solid hsl(130 11% 80%)",
      borderRadius: 2,
      color: isDark ? "hsl(100 13% 91%)" : "hsl(190 38% 12%)",
      boxShadow: "none",
      fontSize: 12,
      fontFamily: "Barlow, Segoe UI, sans-serif",
    } as React.CSSProperties,
    tooltipLabelStyle: {
      color: isDark ? "hsl(163 10% 62%)" : "hsl(170 9% 36%)",
      fontSize: 11,
      letterSpacing: "0.1em",
      textTransform: "uppercase" as const,
    } as React.CSSProperties,
  };
}
