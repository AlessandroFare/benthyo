import { useLocation } from "react-router-dom";
import { LogOut, Menu } from "lucide-react";
import { motion, useReducedMotion } from "framer-motion";
import type { AuthUser } from "@/lib/auth";
import { signOut } from "@/lib/auth";
import { Button } from "@/components/ui/button";
import { Separator } from "@/components/ui/separator";
import { ThemeToggle } from "@/components/layout/ThemeToggle";

const pageTitles: Record<string, string> = {
  "/": "Today",
  "/overview": "Overview",
  "/sites": "Dive sites",
  "/customers": "Customers",
  "/slots": "Trip slots",
  "/rental-gear": "Rental gear",
  "/analytics": "Analytics",
  "/species": "Species",
  "/marketplace": "Marketplace",
  "/corrections": "Corrections",
  "/settings": "Settings",
  "/messages": "Messages",
  "/packages": "Packages",
  "/site-suggestions": "Site suggestions",
  "/listing-claims": "Listing claims",
};

function getPageTitle(pathname: string): string {
  if (pathname.startsWith("/customers/")) return "Customer detail";
  if (pathname.startsWith("/species/")) return "Species detail";
  return pageTitles[pathname] ?? "Benthyo";
}

interface TopBarProps {
  user: AuthUser | null;
  onOpenMobileNav: () => void;
}

export function TopBar({ user, onOpenMobileNav }: TopBarProps) {
  const { pathname } = useLocation();
  const title = getPageTitle(pathname);
  const reduceMotion = useReducedMotion();

  async function handleSignOut() {
    await signOut();
  }

  return (
    <header className="sticky top-0 z-30 border-b border-border bg-background">
      <div className="flex h-16 items-center justify-between gap-2 px-4 sm:px-6 lg:px-8">
        <div className="flex min-w-0 items-center gap-2">
          <Button
            variant="ghost"
            size="icon"
            onClick={onOpenMobileNav}
            aria-label="Open navigation menu"
            className="-ml-2 sm:hidden"
          >
            <Menu className="h-5 w-5" strokeWidth={1.5} />
          </Button>
          <img
            src="/icon.png"
            alt=""
            aria-hidden="true"
            className="h-7 w-7 shrink-0 rounded-md border border-border sm:hidden"
          />
          <div className="min-w-0">
            <p className="label-chart hidden text-muted-foreground sm:block">
              Benthyo Operator
            </p>
            <h1 className="truncate font-display text-[22px] leading-tight text-foreground sm:text-[26px]">
              {title}
            </h1>
          </div>
        </div>

        <div className="flex items-center gap-1.5">
          <ThemeToggle />

          <Separator orientation="vertical" className="mx-1 h-7" />

          <div className="flex items-center gap-2.5">
            <div className="hidden text-right sm:block">
              <p className="text-[13px] font-medium leading-none text-foreground">
                {user?.user_metadata?.full_name ?? user?.email ?? "Operator"}
              </p>
              <p className="mt-1 text-[11px] leading-none text-muted-foreground">
                {user?.email}
              </p>
            </div>
            <div className="flex h-8 w-8 shrink-0 items-center justify-center border border-border bg-card text-[11px] font-semibold text-foreground">
              {(user?.user_metadata?.full_name ?? user?.email ?? "O")
                .charAt(0)
                .toUpperCase()}
            </div>
            <Button
              variant="ghost"
              size="icon"
              onClick={handleSignOut}
              aria-label="Sign out"
            >
              <LogOut className="h-4 w-4" strokeWidth={1.5} />
            </Button>
          </div>
        </div>
      </div>

      {/* The signature: a chart rule draws under the title on every move. */}
      <div className="relative h-px w-full overflow-hidden bg-border" aria-hidden="true">
        <motion.div
          key={pathname}
          initial={reduceMotion ? false : { scaleX: 0 }}
          animate={{ scaleX: 1 }}
          transition={{ duration: 0.52, ease: [0.22, 1, 0.36, 1] }}
          className="h-px w-full origin-left bg-foreground/50"
        />
        <span className="absolute left-4 top-1/2 h-2.5 w-0.5 -translate-y-1/2 bg-signal sm:left-6 lg:left-8" />
      </div>
    </header>
  );
}
