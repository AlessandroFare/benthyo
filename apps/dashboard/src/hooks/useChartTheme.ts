import { useTheme } from "@/contexts/ThemeContext";

/**
 * Theme-aware chart styling for Recharts, in the app's own tokens: the light
 * ground is ice blue with ink rules, the dark ground is abyss with teal data.
 */
export function useChartTheme() {
  const { resolvedTheme } = useTheme();
  const isDark = resolvedTheme === "dark";

  return {
    isDark,
    gridStroke: isDark ? "#16414C" : "#D7EAF0",
    tickFill: isDark ? "#A9C7CA" : "#42646A",
    dataStroke: isDark ? "#67E0D2" : "#0E7C86",
    dataFill: isDark ? "#112E36" : "#E6F8FF",
    accent: "#FF7A55",
    tooltipStyle: {
      backgroundColor: isDark ? "#05232B" : "#FFFFFF",
      border: isDark ? "1px solid #16414C" : "1px solid #D7EAF0",
      borderRadius: 2,
      color: isDark ? "#EAF6F7" : "#08262E",
      boxShadow: "none",
      fontSize: 12,
      fontFamily: '"Plus Jakarta Sans", "Segoe UI", sans-serif',
    } as React.CSSProperties,
    tooltipLabelStyle: {
      color: isDark ? "#A9C7CA" : "#42646A",
      fontSize: 11,
      letterSpacing: "0.1em",
      textTransform: "uppercase" as const,
    } as React.CSSProperties,
  };
}
