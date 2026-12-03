import * as Sentry from "@sentry/react";

const sentryDsn = import.meta.env.VITE_SENTRY_DSN as string | undefined;
const posthogKey = import.meta.env.VITE_POSTHOG_KEY as string | undefined;
const posthogHost =
  (import.meta.env.VITE_POSTHOG_HOST as string | undefined) ??
  "https://eu.i.posthog.com";

export function initObservability(): void {
  if (sentryDsn) {
    Sentry.init({
      dsn: sentryDsn,
      environment: import.meta.env.MODE,
      tracesSampleRate: 0.1,
    });
  }

  if (posthogKey) {
    void import("posthog-js").then(({ default: posthog }) => {
      posthog.init(posthogKey, {
        api_host: posthogHost,
        capture_pageview: true,
        // No autocapture: it grabs clicks and input values we never intend to
        // ship to a third party.
        autocapture: false,
        disable_session_recording: true,
        // Query strings can carry tokens/ids; only the path goes to analytics.
        before_send: (event) => {
          if (event) {
            const url = event.properties?.["$current_url"];
            if (typeof url === "string") {
              event.properties["$current_url"] = url.split("?")[0];
            }
          }
          return event;
        },
      });
    });
  }
}
