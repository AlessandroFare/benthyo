import { useEffect } from "react";
import { NavLink } from "react-router-dom";
import {
  Anchor,
  BarChart3,
  CalendarDays,
  CalendarRange,
  Fish,
  Globe,
  ListChecks,
  MapPin,
  MessageSquare,
  Package,
  Settings,
  ShieldCheck,
  Store,
  Ticket,
  Users,
} from "lucide-react";
import { cn } from "@/lib/utils";
import { useOperator } from "@/hooks/useOperator";

// The public chart lives on the landing deployment, not inside the operator app.
const EXPLORE_URL = "https://benthyo.pages.dev/explore";

const navGroups: {
  heading: string | null;
  items: {
    to: string;
    label: string;
    icon: typeof MapPin;
    end?: boolean;
    external?: boolean;
  }[];
}[] = [
  {
    heading: null,
    items: [{ to: "/", label: "Today", icon: CalendarDays, end: true }],
  },
  {
    heading: "Operations",
    items: [
      { to: "/customers", label: "Customers", icon: Users },
      { to: "/messages", label: "Messages", icon: MessageSquare },
      { to: "/slots", label: "Trip slots", icon: CalendarRange },
      { to: "/packages", label: "Packages", icon: Ticket },
      { to: "/rental-gear", label: "Rental gear", icon: Package },
      { to: "/analytics", label: "Analytics", icon: BarChart3 },
    ],
  },
  {
    heading: "Catalog",
    items: [
      { to: "/sites", label: "Sites", icon: MapPin },
      { to: "/site-suggestions", label: "Site suggestions", icon: ListChecks },
      { to: "/listing-claims", label: "Listing claims", icon: Anchor },
      { to: "/species", label: "Species", icon: Fish },
      { to: "/marketplace", label: "Marketplace", icon: Store },
      { to: EXPLORE_URL, label: "Explore chart", icon: Globe, external: true },
    ],
  },
  {
    heading: "Compliance",
    items: [{ to: "/corrections", label: "Corrections", icon: ShieldCheck }],
  },
  {
    heading: null,
    items: [{ to: "/settings", label: "Settings", icon: Settings }],
  },
];

function SidebarBody({
  forceLabels = false,
  onNavigate,
}: {
  forceLabels?: boolean;
  onNavigate?: () => void;
}) {
  const { data: operator } = useOperator();
  const labelClass = forceLabels ? "block" : "hidden xl:block";

  return (
    <>
      <div className="flex h-16 items-center justify-center gap-3 border-b border-sidebar-border px-3 xl:justify-start xl:px-5">
        <img
          src="/icon.png"
          alt="Benthyo"
          className="h-8 w-8 shrink-0 rounded-md border border-sidebar-border"
        />
        <div className={cn("min-w-0", labelClass)}>
          <p className="truncate font-display text-lg leading-none text-sidebar-foreground">
            Benthyo
          </p>
          <p className="label-chart mt-1 truncate text-sidebar-muted">
            Operator
          </p>
        </div>
      </div>

      <nav
        className="flex flex-1 flex-col gap-4 overflow-y-auto px-2 py-4 xl:px-3"
        aria-label="Primary navigation"
      >
        {navGroups.map((group, gi) => (
          <div key={group.heading ?? `group-${gi}`}>
            {group.heading && (
              <p
                className={cn(
                  "label-chart mb-1.5 px-2 text-sidebar-muted",
                  labelClass,
                )}
              >
                {group.heading}
              </p>
            )}
            <div className="flex flex-col">
              {group.items.map(({ to, label, icon: Icon, end, external }) =>
                external ? (
                  <a
                    key={to}
                    href={to}
                    target="_blank"
                    rel="noopener noreferrer"
                    title={label}
                    onClick={onNavigate}
                    className="relative flex h-9 items-center justify-center gap-2.5 px-2 text-[13px] text-sidebar-muted transition-colors hover:bg-sidebar-hover-bg hover:text-sidebar-foreground focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset xl:justify-start"
                  >
                    <Icon className="h-4 w-4 shrink-0" strokeWidth={1.5} />
                    <span className={cn("truncate", labelClass)}>{label}</span>
                  </a>
                ) : (
                  <NavLink
                    key={to}
                    to={to}
                    end={end}
                    title={label}
                    onClick={onNavigate}
                    className={({ isActive }) =>
                      cn(
                        "relative flex h-9 items-center justify-center gap-2.5 px-2 text-[13px] transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset xl:justify-start",
                        isActive
                          ? "bg-sidebar-active-bg font-medium text-sidebar-foreground"
                          : "text-sidebar-muted hover:bg-sidebar-hover-bg hover:text-sidebar-foreground",
                      )
                    }
                  >
                    {({ isActive }) => (
                      <>
                        {isActive && (
                          <span className="absolute inset-y-1 left-0 w-0.5 bg-foreground" />
                        )}
                        <Icon className="h-4 w-4 shrink-0" strokeWidth={1.5} />
                        <span className={cn("truncate", labelClass)}>{label}</span>
                      </>
                    )}
                  </NavLink>
                ),
              )}
            </div>
          </div>
        ))}
      </nav>

      <div className="border-t border-sidebar-border p-2 xl:p-3">
        <div className="flex items-center justify-center gap-2.5 px-2 py-2 xl:justify-start">
          <Anchor
            className="h-4 w-4 shrink-0 text-sidebar-muted"
            strokeWidth={1.5}
          />
          <div className={cn("min-w-0", labelClass)}>
            <p className="truncate text-xs font-medium text-sidebar-foreground">
              {operator?.name ?? "Dive Center"}
            </p>
            <p className="label-chart mt-0.5 truncate text-sidebar-muted">
              B2B portal
            </p>
          </div>
        </div>
      </div>
    </>
  );
}

interface SidebarProps {
  mobileOpen: boolean;
  onNavigate?: () => void;
}

export function Sidebar({ mobileOpen, onNavigate }: SidebarProps) {
  useEffect(() => {
    if (!mobileOpen) return;
    const onKeyDown = (event: KeyboardEvent) => {
      if (event.key === "Escape") onNavigate?.();
    };
    document.addEventListener("keydown", onKeyDown);
    return () => document.removeEventListener("keydown", onKeyDown);
  }, [mobileOpen, onNavigate]);

  return (
    <>
      <aside className="hidden h-full w-[72px] shrink-0 flex-col border-r border-sidebar-border bg-sidebar text-sidebar-foreground sm:flex xl:w-[236px]">
        <SidebarBody onNavigate={onNavigate} />
      </aside>

      <div
        className={cn(
          "fixed inset-0 z-40 bg-foreground/40 transition-opacity duration-200 sm:hidden",
          mobileOpen ? "opacity-100" : "pointer-events-none opacity-0",
        )}
        onClick={onNavigate}
        aria-hidden="true"
      />

      <aside
        className={cn(
          "fixed inset-y-0 left-0 z-50 flex w-72 max-w-[85vw] flex-col border-r border-sidebar-border bg-sidebar text-sidebar-foreground shadow-[0_24px_64px_-24px_rgba(19,37,42,0.4)] transition-transform duration-200 ease-out sm:hidden",
          mobileOpen ? "visible translate-x-0" : "invisible -translate-x-full",
        )}
        aria-label="Primary navigation"
        aria-hidden={!mobileOpen}
      >
        <SidebarBody forceLabels onNavigate={onNavigate} />
      </aside>
    </>
  );
}
