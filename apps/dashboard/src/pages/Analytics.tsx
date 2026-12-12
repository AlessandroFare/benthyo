import { Fragment, useState } from "react";
import { BarChart3 } from "lucide-react";
import {
  Bar,
  BarChart,
  CartesianGrid,
  Cell,
  Legend,
  Pie,
  PieChart,
  ResponsiveContainer,
  Tooltip,
  XAxis,
  YAxis,
} from "recharts";
import { useAnalytics } from "@/hooks/useAnalytics";
import { useChartTheme } from "@/hooks/useChartTheme";
import { useDashboardCharts, useDashboardKpis, useOperatorStats } from "@/hooks/useDashboard";
import { MetricStrip } from "@/components/analytics/MetricStrip";
import { AnalyticsAreaChart } from "@/components/charts/AnalyticsAreaChart";
import { AnimatedPage, AnimatedItem } from "@/components/shared/AnimatedPage";
import { EmptyState } from "@/components/shared/EmptyState";
import { PageSkeleton } from "@/components/shared/LoadingSkeleton";
import {
  Card,
  CardContent,
  CardDescription,
  CardHeader,
  CardTitle,
} from "@/components/ui/card";
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from "@/components/ui/table";
import { cn, formatNumber } from "@/lib/utils";

const HEATMAP_COLORS = [
  "bg-card",
  "bg-primary/10",
  "bg-primary/25",
  "bg-primary/45",
  "bg-primary/70",
];

const PIE_COLORS = [
  "hsl(var(--primary))",
  "hsl(var(--primary) / 0.8)",
  "hsl(var(--primary) / 0.62)",
  "hsl(var(--contour))",
  "hsl(var(--contour) / 0.7)",
  "hsl(var(--water))",
];

const DAYS = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];

function getHeatmapIntensity(value: number, max: number): number {
  if (max === 0) return 0;
  const ratio = value / max;
  if (ratio === 0) return 0;
  if (ratio < 0.25) return 1;
  if (ratio < 0.5) return 2;
  if (ratio < 0.75) return 3;
  return 4;
}

export function AnalyticsPage() {
  const [activeMetric, setActiveMetric] = useState("sightings");
  const kpisQuery = useDashboardKpis();
  const chartsQuery = useDashboardCharts();
  const statsQuery = useOperatorStats();
  const { data, isLoading, isError, refetch } = useAnalytics();
  const chart = useChartTheme();

  if (isLoading || kpisQuery.isLoading || chartsQuery.isLoading) {
    return <PageSkeleton />;
  }

  if (isError || !data || !kpisQuery.data || !chartsQuery.data) {
    return (
      <EmptyState
        icon={BarChart3}
        title="Analytics unavailable"
        description="Could not load analytics data. Check your API connection."
        actionLabel="Retry"
        onAction={() => {
          refetch();
          kpisQuery.refetch();
          chartsQuery.refetch();
        }}
      />
    );
  }

  const kpis = kpisQuery.data;
  const charts = chartsQuery.data;
  const maxHeatmap = Math.max(...data.heatmap.map((c) => c.value), 1);

  const heatmapGrid = Array.from({ length: 7 }, (_, day) =>
    Array.from({ length: 24 }, (_, hour) => {
      const cell = data.heatmap.find((c) => c.day === day && c.hour === hour);
      return cell?.value ?? 0;
    }),
  );

  const metrics = [
    {
      id: "sightings",
      label: "Sightings",
      value: formatNumber(kpis.total_sightings),
      active: activeMetric === "sightings",
      onClick: () => setActiveMetric("sightings"),
    },
    {
      id: "sites",
      label: "Active Sites",
      value: formatNumber(kpis.total_sites),
      active: activeMetric === "sites",
      onClick: () => setActiveMetric("sites"),
    },
    {
      id: "species",
      label: "Species",
      value: formatNumber(kpis.total_species),
    },
    {
      id: "customers",
      label: "Customers",
      value: formatNumber(kpis.total_customers),
    },
  ];

  const chartData =
    activeMetric === "sites"
      ? charts.dives_by_site
      : charts.sightings_trend;

  const chartLabel =
    activeMetric === "sites" ? "Dives by site" : "Sightings trend";

  return (
    <AnimatedPage>
      {statsQuery.data && (
        <AnimatedItem>
          <dl className="grid grid-cols-2 gap-x-6 gap-y-4 border-b border-border pb-5 sm:grid-cols-4">
            {[
              ["Followers", statsQuery.data.followers],
              ["Page views · 30d", statsQuery.data.views_30d],
              ["Bookings · 30d", statsQuery.data.bookings_30d],
              ["Departures · next 30d", statsQuery.data.trips_next_30d],
            ].map(([label, value]) => (
              <div key={label as string}>
                <dt className="label-chart text-muted-foreground">{label}</dt>
                <dd className="mt-1 font-mono text-[26px] leading-none tabular-nums">{formatNumber(value as number)}</dd>
              </div>
            ))}
          </dl>
        </AnimatedItem>
      )}

      <AnimatedItem>
        <MetricStrip metrics={metrics} />
      </AnimatedItem>

      <AnimatedItem>
      <Card>
        <CardHeader>
          <CardTitle>{chartLabel}</CardTitle>
          <CardDescription>
            Select a reading above to explore the trend
          </CardDescription>
        </CardHeader>
        <CardContent>
          {chartData.length === 0 ? (
            <EmptyState
              icon={BarChart3}
              title="No trend data"
              description="Trends will appear once activity is logged."
              className="py-8"
            />
          ) : activeMetric === "sites" ? (
            <ResponsiveContainer width="100%" height={320}>
              <BarChart data={chartData}>
                <CartesianGrid stroke={chart.gridStroke} vertical={false} />
                <XAxis dataKey="label" tick={{ fontSize: 11, fill: chart.tickFill }} axisLine={false} tickLine={false} />
                <YAxis tick={{ fontSize: 11, fill: chart.tickFill }} axisLine={false} tickLine={false} allowDecimals={false} />
                <Tooltip contentStyle={chart.tooltipStyle} labelStyle={chart.tooltipLabelStyle} cursor={{ fill: "transparent" }} />
                <Bar dataKey="value" fill={chart.dataStroke} />
              </BarChart>
            </ResponsiveContainer>
          ) : (
            <AnalyticsAreaChart data={chartData} label={chartLabel} />
          )}
        </CardContent>
      </Card>
      </AnimatedItem>

      <AnimatedItem>
      <Card>
        <CardHeader>
          <CardTitle>Activity heatmap</CardTitle>
          <CardDescription>
            Dive and sighting activity by day and hour
          </CardDescription>
        </CardHeader>
        <CardContent>
          {data.heatmap.length === 0 ? (
            <EmptyState
              icon={BarChart3}
              title="No activity data"
              description="Activity patterns will appear once divers start logging."
              className="py-8"
            />
          ) : (
            <div className="overflow-x-auto">
              <div className="min-w-[620px]">
                <div
                  className="mb-1 grid items-end gap-px"
                  style={{
                    gridTemplateColumns: "2.75rem repeat(24, minmax(0, 1fr))",
                  }}
                >
                  <span />
                  {Array.from({ length: 24 }, (_, h) => (
                    <span
                      key={h}
                      className="text-center text-[11px] text-muted-foreground"
                    >
                      {h % 6 === 0 ? `${h}h` : ""}
                    </span>
                  ))}
                </div>
                <div
                  className="grid gap-px border border-border bg-border"
                  style={{
                    gridTemplateColumns: "2.75rem repeat(24, minmax(0, 1fr))",
                  }}
                >
                  {heatmapGrid.map((row, day) => (
                    <Fragment key={day}>
                      <div className="flex items-center bg-card pl-2 text-[11px] text-muted-foreground">
                        {DAYS[day]}
                      </div>
                      {row.map((value, hour) => (
                        <div
                          key={hour}
                          title={`${DAYS[day]} ${hour}:00 — ${value} events`}
                          className={cn(
                            "h-7",
                            HEATMAP_COLORS[getHeatmapIntensity(value, maxHeatmap)],
                          )}
                        />
                      ))}
                    </Fragment>
                  ))}
                </div>
                <div className="mt-2 flex items-center gap-1.5 text-[11px] text-muted-foreground">
                  <span className="mr-1">Quiet</span>
                  {HEATMAP_COLORS.map((c) => (
                    <span key={c} className={cn("h-2.5 w-6 border border-border", c)} />
                  ))}
                  <span className="ml-1">Busy</span>
                </div>
              </div>
            </div>
          )}
        </CardContent>
      </Card>
      </AnimatedItem>

      <AnimatedItem>
      <div className="grid gap-6 lg:grid-cols-2">
        <Card>
          <CardHeader>
            <CardTitle>Species diversity</CardTitle>
            <CardDescription>
              Distribution by taxonomic family
            </CardDescription>
          </CardHeader>
          <CardContent>
            {data.diversity.length === 0 ? (
              <EmptyState
                icon={BarChart3}
                title="No diversity data"
                description="Species diversity charts will populate from sightings."
                className="py-8"
              />
            ) : (
              <ResponsiveContainer width="100%" height={300}>
                <PieChart>
                  <Pie
                    data={data.diversity}
                    dataKey="count"
                    nameKey="family"
                    cx="50%"
                    cy="50%"
                    outerRadius={100}
                  >
                    {data.diversity.map((_, i) => (
                      <Cell key={i} fill={PIE_COLORS[i % PIE_COLORS.length]} />
                    ))}
                  </Pie>
                  <Legend
                    verticalAlign="bottom"
                    height={28}
                    formatter={(value: string, entry) => {
                      const count = Number(
                        (entry.payload as { count?: number } | undefined)?.count ?? 0,
                      );
                      const total = data.diversity.reduce((n, d) => n + d.count, 0);
                      const share = total ? Math.round((count / total) * 100) : 0;
                      return `${value} · ${count} (${share}%)`;
                    }}
                    wrapperStyle={{ fontSize: 11, color: chart.tickFill }}
                  />
                  <Tooltip contentStyle={chart.tooltipStyle} labelStyle={chart.tooltipLabelStyle} />
                </PieChart>
              </ResponsiveContainer>
            )}
          </CardContent>
        </Card>

        <Card>
          <CardHeader>
            <CardTitle>Depth histogram</CardTitle>
            <CardDescription>
              Sighting depth distribution
            </CardDescription>
          </CardHeader>
          <CardContent>
            {data.depth_histogram.length === 0 ? (
              <EmptyState
                icon={BarChart3}
                title="No depth data"
                description="Depth histograms require sighting depth records."
                className="py-8"
              />
            ) : (
              <ResponsiveContainer width="100%" height={300}>
                <BarChart data={data.depth_histogram}>
                  <CartesianGrid stroke={chart.gridStroke} vertical={false} />
                  <XAxis dataKey="depth_range" tick={{ fontSize: 11, fill: chart.tickFill }} axisLine={false} tickLine={false} />
                  <YAxis tick={{ fontSize: 11, fill: chart.tickFill }} axisLine={false} tickLine={false} allowDecimals={false} />
                  <Tooltip contentStyle={chart.tooltipStyle} labelStyle={chart.tooltipLabelStyle} cursor={{ fill: "transparent" }} />
                  <Bar dataKey="count" fill={chart.dataStroke} />
                </BarChart>
              </ResponsiveContainer>
            )}
          </CardContent>
        </Card>
      </div>
      </AnimatedItem>

      <AnimatedItem>
      <Card>
        <CardHeader>
          <CardTitle>Customer retention</CardTitle>
          <CardDescription>
            Monthly cohort retention rates (%)
          </CardDescription>
        </CardHeader>
        <CardContent>
          {data.retention.length === 0 ? (
            <EmptyState
              icon={BarChart3}
              title="No retention data"
              description="Retention cohorts need at least one month of customer activity."
              className="py-8"
            />
          ) : (
            <Table>
              <TableHeader>
                <TableRow className="border-border hover:bg-transparent">
                  <TableHead className="text-muted-foreground">Cohort</TableHead>
                  <TableHead className="text-right text-muted-foreground">Month 0</TableHead>
                  <TableHead className="text-right text-muted-foreground">Month 1</TableHead>
                  <TableHead className="text-right text-muted-foreground">Month 2</TableHead>
                  <TableHead className="text-right text-muted-foreground">Month 3</TableHead>
                </TableRow>
              </TableHeader>
              <TableBody>
                {data.retention.map((row) => (
                  <TableRow key={row.cohort} className="border-border">
                    <TableCell className="font-medium text-foreground">{row.cohort}</TableCell>
                    <TableCell className="text-right font-mono tabular-nums text-muted-foreground">{formatNumber(row.month_0)}%</TableCell>
                    <TableCell className="text-right font-mono tabular-nums text-muted-foreground">{formatNumber(row.month_1)}%</TableCell>
                    <TableCell className="text-right font-mono tabular-nums text-muted-foreground">{formatNumber(row.month_2)}%</TableCell>
                    <TableCell className="text-right font-mono tabular-nums text-muted-foreground">{formatNumber(row.month_3)}%</TableCell>
                  </TableRow>
                ))}
              </TableBody>
            </Table>
          )}
        </CardContent>
      </Card>
      </AnimatedItem>
    </AnimatedPage>
  );
}
