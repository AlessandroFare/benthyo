import { useState } from "react";
import { Outlet, useLocation } from "react-router-dom";
import { motion, useReducedMotion } from "framer-motion";
import { Anchor } from "lucide-react";
import type { AuthUser } from "@/lib/auth";
import { Sidebar } from "@/components/layout/Sidebar";
import { TopBar } from "@/components/layout/TopBar";
import { ToastProvider } from "@/components/shared/Toast";
import { EmptyState } from "@/components/shared/EmptyState";
import { PageSkeleton } from "@/components/shared/LoadingSkeleton";
import { useOperator } from "@/hooks/useOperator";
import { useIsModerator } from "@/hooks/useIsModerator";
import { ApiClientError } from "@/lib/api-client";
import { OperatorOnboarding } from "@/components/onboarding/OperatorOnboarding";

/** Pages a moderator can use without owning a centre. */
const MODERATION_PATHS = ["/listing-claims", "/corrections", "/site-suggestions"];

interface DashboardLayoutProps {
  user: AuthUser | null;
}

export function DashboardLayout({ user }: DashboardLayoutProps) {
  const location = useLocation();
  const [mobileNavOpen, setMobileNavOpen] = useState(false);
  const reduceMotion = useReducedMotion();

  // Every page below reads the operator; when it does not load, the pages would
  // otherwise describe an empty dive center instead of an unreachable one.
  const operator = useOperator();

  // A 404 means the account has no dive centre yet — offer the way in. Any
  // other error (offline, 5xx) is a real failure, so it keeps the Retry.
  const noOperator =
    operator.error instanceof ApiClientError && operator.error.statusCode === 404;

  // A moderator reviews claims/corrections without owning a centre, so those
  // few pages stay reachable; everything else still offers the onboarding.
  const isModerator = useIsModerator(user?.id);
  const onModerationRoute = MODERATION_PATHS.some((p) =>
    location.pathname.startsWith(p),
  );

  return (
    <ToastProvider>
      <div className="flex h-full bg-background text-foreground">
        <Sidebar
          mobileOpen={mobileNavOpen}
          onNavigate={() => setMobileNavOpen(false)}
        />
        <div className="flex min-w-0 flex-1 flex-col overflow-hidden">
          <TopBar user={user} onOpenMobileNav={() => setMobileNavOpen(true)} />
          <main className="flex-1 overflow-y-auto">
            <motion.div
              key={location.pathname}
              initial={reduceMotion ? false : { opacity: 0 }}
              animate={{ opacity: 1 }}
              transition={{ duration: 0.18, ease: "easeOut" }}
              className="mx-auto w-full max-w-[1440px] px-4 py-5 sm:px-6 sm:py-6 lg:px-8 lg:py-8"
            >
              {operator.isError ? (
                noOperator ? (
                  isModerator.data && onModerationRoute ? (
                    <Outlet />
                  ) : (
                    <OperatorOnboarding user={user} isModerator={isModerator.data} />
                  )
                ) : (
                  <EmptyState
                    icon={Anchor}
                    title="Couldn't load your dive center"
                    description="The operator details did not load, so there is nothing to show here yet."
                    actionLabel="Retry"
                    onAction={() => operator.refetch()}
                  />
                )
              ) : operator.isPending ? (
                <PageSkeleton />
              ) : (
                <Outlet />
              )}
            </motion.div>
          </main>
        </div>
      </div>
    </ToastProvider>
  );
}
