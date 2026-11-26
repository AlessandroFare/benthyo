import {
  Area,
  AreaChart,
  CartesianGrid,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { useChartTheme } from "@/hooks/useChartTheme";
import { monthLabel } from "@/lib/utils";
import type { TimeSeriesPoint } from "@/lib/types";

interface AnalyticsAreaChartProps {
  data: TimeSeriesPoint[];
  label?: string;
}

export function AnalyticsAreaChart({
  data,
  label = "Sightings",
}: AnalyticsAreaChartProps) {
  const { gridStroke, tickFill, dataStroke, dataFill, tooltipStyle, tooltipLabelStyle } =
    useChartTheme();

  return (
    <ResponsiveContainer width="100%" height={320}>
      <AreaChart data={data} margin={{ top: 8, right: 8, bottom: 0, left: -16 }}>
        <CartesianGrid stroke={gridStroke} vertical={false} />
        <XAxis
          dataKey="label"
          tickFormatter={(v: string) => monthLabel(v)}
          tick={{ fontSize: 11, fill: tickFill, letterSpacing: "0.06em" }}
          axisLine={{ stroke: gridStroke }}
          tickLine={false}
        />
        <YAxis
          tick={{ fontSize: 11, fill: tickFill }}
          axisLine={false}
          tickLine={false}
          width={48}
          allowDecimals={false}
        />
        <Tooltip
          contentStyle={tooltipStyle}
          labelStyle={tooltipLabelStyle}
          labelFormatter={(v: string) => monthLabel(v, { month: "long", year: "numeric" })}
          cursor={{ stroke: gridStroke, strokeWidth: 1 }}
        />
        <Area
          type="monotone"
          dataKey="value"
          name={label}
          stroke={dataStroke}
          strokeWidth={1.5}
          fill={dataFill}
          fillOpacity={0.55}
          dot={{ r: 2, fill: dataStroke, strokeWidth: 0 }}
          activeDot={{ r: 3, fill: dataStroke, strokeWidth: 0 }}
        />
      </AreaChart>
    </ResponsiveContainer>
  );
}
