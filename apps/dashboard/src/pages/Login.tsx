import { useState } from "react";
import { Navigate, useLocation, useSearchParams } from "react-router-dom";
import { motion, useReducedMotion } from "framer-motion";
import {
  resendSignupConfirmation,
  signInWithEmail,
  signInWithGoogle,
  signUpWithEmail,
} from "@/lib/auth";
import { useAuth } from "@/contexts/AuthContext";
import { todayLocalISO } from "@/lib/utils";
import { Button } from "@/components/ui/button";
import { Input } from "@/components/ui/input";
import { Label } from "@/components/ui/label";

/** Chart linework: nested depth contours with one sounding. */
function ContourField({ animate }: { animate: boolean }) {
  const paths = [
    "M -40 300 C 120 300 180 268 300 268 C 420 268 480 300 640 300",
    "M -40 350 C 120 350 180 306 300 306 C 420 306 480 350 640 350",
    "M -40 402 C 120 402 180 344 300 344 C 420 344 480 402 640 402",
    "M -40 456 C 120 456 180 384 300 384 C 420 384 480 456 640 456",
    "M -40 512 C 120 512 180 428 300 428 C 420 428 480 512 640 512",
    "M -40 570 C 120 570 180 476 300 476 C 420 476 480 570 640 570",
    "M -40 630 C 120 630 180 528 300 528 C 420 528 480 630 640 630",
  ];

  return (
    <svg
      viewBox="0 0 600 760"
      className="absolute inset-0 h-full w-full"
      preserveAspectRatio="xMidYMid slice"
      aria-hidden="true"
    >
      <g fill="none" stroke="hsl(var(--contour))" strokeWidth="1">
        {paths.map((d, i) => (
          <motion.path
            key={d}
            d={d}
            initial={animate ? { pathLength: 0, opacity: 0 } : false}
            animate={{ pathLength: 1, opacity: 1 }}
            transition={{
              duration: 1.6,
              delay: i * 0.08,
              ease: [0.22, 1, 0.36, 1],
            }}
          />
        ))}
      </g>
      <g>
        <motion.circle
          cx="470"
          cy="170"
          r="5"
          fill="hsl(var(--foreground))"
          initial={animate ? { opacity: 0 } : false}
          animate={{ opacity: 1 }}
          transition={{ delay: 1.1, duration: 0.4 }}
        />
        <motion.line
          x1="470"
          y1="176"
          x2="470"
          y2="256"
          stroke="hsl(var(--foreground))"
          strokeWidth="1"
          initial={animate ? { pathLength: 0 } : false}
          animate={{ pathLength: 1 }}
          transition={{ delay: 1.1, duration: 0.7, ease: "easeOut" }}
        />
        <motion.text
          x="482"
          y="248"
          fill="hsl(var(--foreground))"
          fontSize="12"
          fontWeight="600"
          letterSpacing="1.5"
          initial={animate ? { opacity: 0 } : false}
          animate={{ opacity: 1 }}
          transition={{ delay: 1.5, duration: 0.4 }}
        >
          38 M
        </motion.text>
      </g>
      <g fill="hsl(var(--muted-foreground))" fontSize="10" letterSpacing="1.6">
        <text x="24" y="736">BENTHYO · SOUNDING 04</text>
        <text x="440" y="736">USTICA · 38°42′N</text>
      </g>
    </svg>
  );
}

/** Compact contour band for the phone login, where the split page is hidden. */
function MobileContour() {
  return (
    <svg
      viewBox="0 0 195 80"
      preserveAspectRatio="none"
      className="pointer-events-none absolute right-0 top-0 h-20 w-1/2"
      aria-hidden="true"
    >
      <g fill="none" stroke="hsl(var(--contour))" strokeWidth="1" opacity="0.6">
        <path d="M -10 40 C 35 40 45 24 85 24 C 125 24 140 40 205 40" />
        <path d="M -10 56 C 35 56 45 40 85 40 C 125 40 140 56 205 56" />
        <path d="M -10 72 C 35 72 45 56 85 56 C 125 56 140 72 205 72" />
      </g>
    </svg>
  );
}

const CHART_DRAWN_KEY = "benthyo:login-chart-drawn-day";

export function LoginPage() {
  const { session } = useAuth();
  const location = useLocation();
  const [searchParams] = useSearchParams();
  const reduceMotion = useReducedMotion();
  // S4: full contour draw once per day per browser; later logins open on the
  // finished chart (ContourField renders its final state when animate=false).
  const [chartDrawnToday] = useState(() => {
    try {
      const today = todayLocalISO();
      if (localStorage.getItem(CHART_DRAWN_KEY) === today) return true;
      localStorage.setItem(CHART_DRAWN_KEY, today);
      return false;
    } catch {
      return false;
    }
  });
  const from =
    (location.state as { from?: { pathname: string } })?.from?.pathname ?? "/";

  const [mode, setMode] = useState<"signin" | "signup">("signin");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [confirm, setConfirm] = useState("");
  const [error, setError] = useState<string | null>(null);
  const [info, setInfo] = useState<string | null>(
    searchParams.get("expired") === "1"
      ? "Your session expired. Sign in again to continue."
      : null,
  );
  const [loading, setLoading] = useState(false);
  const [showResend, setShowResend] = useState(false);

  if (session) {
    return <Navigate to={from} replace />;
  }

  function switchMode(next: "signin" | "signup") {
    setMode(next);
    setPassword("");
    setConfirm("");
    setError(null);
    setInfo(null);
    setShowResend(false);
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault();
    setError(null);
    setInfo(null);
    setShowResend(false);

    if (mode === "signup") {
      if (password.length < 8) {
        setError("Use a password of at least 8 characters.");
        return;
      }
      if (password !== confirm) {
        setError("The two passwords do not match.");
        return;
      }
    }

    setLoading(true);

    if (mode === "signup") {
      const result = await signUpWithEmail(email, password);
      setLoading(false);
      if (result.error) {
        setError(result.error);
        return;
      }
      if (!result.confirmEmail) return; // session picked up, the page redirects
      if (result.existing) {
        setMode("signin");
        setPassword("");
        setConfirm("");
        setInfo(
          "This email already has an account. Sign in instead, or resend the confirmation email if it was never confirmed.",
        );
        return;
      }
      setMode("signin");
      setPassword("");
      setConfirm("");
      setInfo(
        "Account created. Check your inbox and open the link in this browser, then sign in.",
      );
      return;
    }

    const result = await signInWithEmail(email, password);
    if (result.error) {
      setError(result.error);
      setShowResend(result.code === "email_not_confirmed");
    }
    setLoading(false);
  }

  async function handleGoogle() {
    setError(null);
    setLoading(true);
    const result = await signInWithGoogle();
    if (result.error) setError(result.error);
    setLoading(false);
  }

  async function handleResend() {
    setError(null);
    setInfo(null);
    setLoading(true);
    const result = await resendSignupConfirmation(email);
    if (result.error) {
      setError(result.error);
    } else {
      setInfo("Confirmation email sent. Check your inbox and spam folder.");
    }
    setLoading(false);
  }

  return (
    <div className="grid min-h-full bg-background lg:grid-cols-[1.1fr_1fr]">
      {/* Chart side */}
      <div className="relative hidden overflow-hidden border-r border-border lg:block">
        <ContourField animate={!reduceMotion && !chartDrawnToday} />
        <div className="relative z-10 flex h-full flex-col justify-between p-10 xl:p-14">
          <div className="flex items-center gap-3">
            <img
              src="/icon.png"
              alt="Benthyo"
              className="h-9 w-9 border border-border"
            />
            <span className="font-display text-xl text-foreground">Benthyo</span>
          </div>
          <div className="-m-4 max-w-md bg-background/85 p-4">
            <p className="label-chart text-muted-foreground">Operator chart desk</p>
            <p className="mt-3 font-display text-[28px] leading-[1.2] text-foreground">
              Every dive, every site, on one chart.
            </p>
            <p className="mt-4 max-w-sm text-sm leading-relaxed text-muted-foreground">
              Roster the day, read the season, and keep the logbook that your
              divers actually want to carry.
            </p>
          </div>
          <p className="label-chart text-muted-foreground">
            Benthyo · Hydrographic dive log
          </p>
        </div>
      </div>

      {/* Form side */}
      <div className="relative flex items-start justify-center overflow-hidden px-5 pb-10 pt-10 sm:px-8 lg:items-center lg:py-10">
        <MobileContour />
        <div className="relative w-full max-w-sm">
          <div className="mb-8 flex items-center gap-3 lg:hidden">
            <img
              src="/icon.png"
              alt="Benthyo"
              className="h-9 w-9 border border-border"
            />
            <span className="font-display text-xl text-foreground">Benthyo</span>
          </div>

          <p className="label-chart text-muted-foreground">Operator access</p>
          <h1 className="mt-2 font-display text-[22px] font-semibold leading-[1.18] tracking-[-0.44px] text-foreground">
            {mode === "signin" ? "Sign in" : "Create your account"}
          </h1>
          <p className="mt-2 text-[13px] leading-relaxed text-muted-foreground">
            {mode === "signin"
              ? "Use the account tied to your dive center or liveaboard."
              : "Set up the operator account for your dive centre or liveaboard."}
          </p>

          <form onSubmit={handleSubmit} className="mt-8 space-y-5">
            <div className="space-y-2">
              <Label htmlFor="email">Email</Label>
              <Input className="min-h-[40px]"
                id="email"
                type="email"
                placeholder="operator@divecenter.com"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
                required
                autoComplete="email"
              />
            </div>
            <div className="space-y-2">
              <Label htmlFor="password">Password</Label>
              <Input className="min-h-[40px]"
                id="password"
                type="password"
                value={password}
                onChange={(e) => setPassword(e.target.value)}
                required
                autoComplete={
                  mode === "signin" ? "current-password" : "new-password"
                }
              />
              {mode === "signup" && (
                <p className="text-[11px] text-muted-foreground">
                  At least 8 characters.
                </p>
              )}
            </div>

            {mode === "signup" && (
              <div className="space-y-2">
                <Label htmlFor="confirm">Confirm password</Label>
                <Input className="min-h-[40px]"
                  id="confirm"
                  type="password"
                  value={confirm}
                  onChange={(e) => setConfirm(e.target.value)}
                  required
                  autoComplete="new-password"
                />
              </div>
            )}

            {error && (
              <p className="border-l-2 border-status-err bg-status-err-bg px-3 py-2 text-[13px] text-status-err" role="alert">
                {error}
              </p>
            )}
            {info && (
              <p className="border-l-2 border-primary pl-3 text-[13px] text-primary" role="status">
                {info}
              </p>
            )}
            {showResend && (
              <Button
                type="button"
                variant="link"
                className="h-auto min-h-[40px] p-0 text-[13px]"
                onClick={handleResend}
                disabled={loading || !email}
              >
                Resend confirmation email
              </Button>
            )}

            <Button type="submit" variant="signal" className="min-h-[40px] w-full" disabled={loading}>
              {loading
                ? mode === "signin"
                  ? "Signing in…"
                  : "Creating account…"
                : mode === "signin"
                  ? "Sign in"
                  : "Create account"}
            </Button>
            <Button
              type="button"
              variant="outline"
              className="min-h-[40px] w-full"
              disabled={loading}
              onClick={handleGoogle}
            >
              Continue with Google
            </Button>
          </form>

          <p className="mt-5 text-center text-[13px] text-muted-foreground">
            {mode === "signin" ? "New to Benthyo? " : "Already have an account? "}
            <button
              type="button"
              onClick={() =>
                switchMode(mode === "signin" ? "signup" : "signin")
              }
              className="inline-flex min-h-[40px] items-center rounded-sm px-1 font-semibold text-primary underline underline-offset-4 focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2"
            >
              {mode === "signin" ? "Create an account" : "Sign in"}
            </button>
          </p>

          <p className="mt-6 text-[11px] leading-relaxed text-muted-foreground">
            Trouble signing in? Ask your operator admin to check your seat, or
            write to support@benthyo.com.
          </p>
        </div>
      </div>
    </div>
  );
}
