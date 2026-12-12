import { type ReactNode } from "react";
import { Link } from "react-router-dom";

const EFFECTIVE = "16 November 2026";

function LegalShell({
  eyebrow,
  title,
  children,
}: {
  eyebrow: string;
  title: string;
  children: ReactNode;
}) {
  return (
    <main className="min-h-screen bg-background text-foreground">
      <div className="mx-auto max-w-3xl px-6 py-16 sm:px-8">
        <Link
          to="/login"
          className="text-xs uppercase tracking-[0.18em] text-muted-foreground hover:text-foreground"
        >
          ← Benthyo
        </Link>
        <p className="mt-12 text-xs uppercase tracking-[0.18em] text-muted-foreground">
          {eyebrow}
        </p>
        <h1 className="mt-3 font-display text-[22px] font-semibold leading-[1.18] tracking-[-0.44px]">
          {title}
        </h1>
        <p className="mt-3 text-sm text-muted-foreground">
          Effective {EFFECTIVE}
        </p>
        <div className="legal mt-10 space-y-6 text-[15px] leading-7 text-foreground/90">
          {children}
        </div>
        <footer className="mt-16 border-t border-border pt-6 text-sm text-muted-foreground">
          Questions:{" "}
          <a className="underline" href="mailto:privacy@benthyo.com">
            privacy@benthyo.com
          </a>{" "}
          ·{" "}
          <a className="underline" href="mailto:support@benthyo.com">
            support@benthyo.com
          </a>
        </footer>
      </div>
    </main>
  );
}

function H2({ children }: { children: ReactNode }) {
  return <h2 className="font-display text-2xl pt-4">{children}</h2>;
}

export function PrivacyPage() {
  return (
    <LegalShell eyebrow="Legal" title="Privacy Policy">
      <p>
        Benthyo is a dive logbook, dive-site chart and marine-life observation
        app. This policy explains what we collect, why, who processes it and
        how you control it. It covers the Benthyo mobile app and this
        dashboard.
      </p>

      <H2>What we collect</H2>
      <ul className="list-disc space-y-2 pl-5">
        <li>
          <strong>Account:</strong> email address, username, full name, avatar,
          bio, certification level and agency. Passwords are handled by our
          authentication provider and are never visible to us.
        </li>
        <li>
          <strong>Dive logs:</strong> dates and times, depths, temperatures,
          tank pressures and sizes, gas mix, buddy name, notes, ratings, site
          and dive-computer profile samples you import.
        </li>
        <li>
          <strong>Sightings and photos:</strong> species, count, depth,
          confidence, notes, site, timestamp, and the photos you attach.
        </li>
        <li>
          <strong>Community content:</strong> messages, feed posts, reviews and
          the report or block actions you take.
        </li>
        <li>
          <strong>Location:</strong> with your permission, your device location
          is used to centre the chart and show distance to sites. Coordinates
          are only stored when you attach them to a log, sighting or review.
        </li>
        <li>
          <strong>Device and diagnostics:</strong> app version, device model,
          operating system and crash reports, used to keep the app working.
        </li>
      </ul>

      <H2>Why we use it</H2>
      <ul className="list-disc space-y-2 pl-5">
        <li>To run your account, sync your logbook offline and across devices.</li>
        <li>To show dive sites, sea conditions and safety prep for your dives.</li>
        <li>
          To identify species from photos you choose to submit. The app asks
          for your permission before the first photo is sent to Groq and
          iNaturalist.
        </li>
        <li>To publish the community feed, messages and reviews you create.</li>
        <li>To moderate abuse, investigate reports and keep people safe.</li>
        <li>
          To build public biodiversity records when you opt in to citizen
          science sharing.
        </li>
        <li>To fix crashes and improve the app.</li>
      </ul>

      <H2>Who receives it</H2>
      <p>We use service providers that process data on our instructions:</p>
      <ul className="list-disc space-y-2 pl-5">
        <li>
          <strong>Supabase</strong> — authentication, database and file
          metadata hosting.
        </li>
        <li>
          <strong>Cloudflare R2</strong> — storage and delivery of photos you
          upload.
        </li>
        <li>
          <strong>Sentry</strong> — crash and error diagnostics, when enabled
          in the build.
        </li>
        <li>
          <strong>Groq</strong> — receives the photo you submit for AI-assisted
          species identification, and returns a candidate species.
        </li>
        <li>
          <strong>iNaturalist</strong> — receives the photo you submit for
          species identification.
        </li>
        <li>
          <strong>Esri, EMODnet, OpenSeaMap and Open-Meteo</strong> — receive
          map tile or coordinate requests so the chart and marine forecast can
          load.
        </li>
        <li>
          <strong>Stripe</strong> — processes payments for real-world services
          sold by dive operators through the dashboard.
        </li>
        <li>
          <strong>GBIF</strong> — receives verified occurrence records when you
          opt in to public biodiversity sharing.
        </li>
      </ul>
      <p>
        We do not sell personal data and we do not use advertising or tracking
        SDKs. We disclose data only when the law requires it or when it is
        necessary to protect someone's safety.
      </p>

      <H2>What is public</H2>
      <p>
        Your profile and logbook are private by default. If you enable a public
        logbook, other people can see your username, avatar, certification
        level, dive summaries and life list — never your email, notes or exact
        location unless you add them yourself. Verified sightings shared with
        GBIF are published as occurrence records under CC BY 4.0 with
        contributor attribution.
      </p>

      <H2>How long we keep it</H2>
      <p>
        Account data and logs are kept while your account exists. Reports and
        moderation records are kept for as long as needed to investigate and
        prevent repeat abuse. Backups rotate on a rolling schedule. When you
        delete your account, we remove your profile, logs, sightings, photos,
        messages and feed posts, except records we must keep for legal or
        security reasons.
      </p>

      <H2>Your choices and rights</H2>
      <ul className="list-disc space-y-2 pl-5">
        <li>
          <strong>Access and export:</strong> Settings → Download my data gives
          you a JSON copy of what we store.
        </li>
        <li>
          <strong>Delete:</strong> Settings → Delete my account erases your
          account and content. You can also use{" "}
          <Link className="underline" to="/account-deletion">
            this page
          </Link>{" "}
          or email us.
        </li>
        <li>
          <strong>Correct:</strong> edit your profile, logs and sightings in the
          app.
        </li>
        <li>
          <strong>Object or restrict:</strong> email privacy@benthyo.com. If you
          are in the EEA or UK you may also complain to your data-protection
          authority.
        </li>
      </ul>

      <H2>Children</H2>
      <p>
        Benthyo is not directed to children under 13. Junior divers should use
        the app with a parent or guardian. If you believe a child under 13 has
        created an account, contact us and we will remove it.
      </p>

      <H2>Security and changes</H2>
      <p>
        Data is encrypted in transit with TLS and access is restricted with
        row-level security. No system is perfect; report a concern to
        privacy@benthyo.com. If we make a material change to this policy we
        will announce it in the app before it takes effect.
      </p>
    </LegalShell>
  );
}

export function AccountDeletionPage() {
  return (
    <LegalShell eyebrow="Account" title="Delete your account">
      <p>
        You can delete your Benthyo account and its data at any time. There is
        no charge and no reason needed.
      </p>

      <H2>In the app (fastest)</H2>
      <ol className="list-decimal space-y-2 pl-5">
        <li>Open Benthyo and sign in.</li>
        <li>Go to Profile → Settings → Delete my account.</li>
        <li>Type DELETE to confirm.</li>
      </ol>
      <p>
        The account and its content are erased immediately. Sign in with Apple
        tokens are revoked as part of the same step.
      </p>

      <H2>By email</H2>
      <p>
        If you cannot sign in, email{" "}
        <a className="underline" href="mailto:privacy@benthyo.com?subject=Delete%20my%20account">
          privacy@benthyo.com
        </a>{" "}
        from the address on the account with the subject “Delete my account”.
        We verify the request and complete it within 30 days.
      </p>

      <H2>What is deleted</H2>
      <ul className="list-disc space-y-2 pl-5">
        <li>Your profile, email, username, avatar and bio.</li>
        <li>Dive logs, sightings, photos, life list and certifications.</li>
        <li>Feed posts, messages, reviews and reports you created.</li>
        <li>Saved sites and device-local logbook data on your next sign-in.</li>
      </ul>
      <p>
        We may keep a limited record of moderation reports and security events
        where the law requires it. Backups rotate on a rolling schedule. Nothing
        in this process cancels a trip, course or rental you booked with an
        independent dive operator; contact that operator directly.
      </p>
    </LegalShell>
  );
}

export function TermsPage() {
  return (
    <LegalShell eyebrow="Legal" title="Terms & Community Rules">
      <p>
        These terms are an agreement between you and Benthyo. By creating an
        account or using the app you accept them. If you do not agree, do not
        use the service.
      </p>

      <H2>Who can use Benthyo</H2>
      <p>
        You must be at least 13 years old and able to enter into a binding
        agreement. Junior divers use the app with a parent or guardian. You are
        responsible for your account and for keeping your password safe.
      </p>

      <H2>Your content</H2>
      <p>
        You keep ownership of your logs, photos, sightings, posts and messages.
        You give us a worldwide, non-exclusive licence to host, store, display
        and moderate that content so we can run the service. You confirm you
        have the right to share what you upload.
      </p>
      <p>
        Verified sightings you choose to share with citizen-science partners
        are published as biodiversity occurrence records under CC BY 4.0, with
        attribution to your Benthyo username.
      </p>

      <H2>Zero tolerance for abuse</H2>
      <p>
        There is no place on Benthyo for harassment, hate speech, threats,
        nudity or sexual content, spam, scams, impersonation, illegal activity,
        or content that endangers divers or wildlife. This applies to every
        profile, message, feed post, review and photo.
      </p>
      <ul className="list-disc space-y-2 pl-5">
        <li>
          Use <strong>Report</strong> on any post, message or profile. Reports
          are reviewed within 24 hours.
        </li>
        <li>
          Use <strong>Block</strong> to stop messages and hide the person's
          content from your account.
        </li>
        <li>
          We may remove content, suspend or terminate accounts, and report
          serious abuse to the authorities. We keep a record of moderation
          decisions to protect the community.
        </li>
        <li>
          Urgent safety or legal issue: support@benthyo.com.
        </li>
      </ul>

      <H2>Dive safety</H2>
      <p>
        Benthyo is a planning and logging companion, not a dive computer, a
        supervisor or a substitute for training. Depths, currents, visibility,
        weather, marine forecasts and site notes are indicative and can be
        wrong or out of date. Always dive within your certification, use a
        buddy, run your own gas and decompression plan, check local conditions
        and follow your operator's briefing. You dive at your own risk.
      </p>

      <H2>Bookings and payments</H2>
      <p>
        Dive trips, courses, gear rental and other real-world services are
        sold by independent operators, not by Benthyo. The contract is between
        you and the operator; their prices, cancellation rules and safety
        requirements apply. Payments are processed by Stripe. Benthyo does not
        sell digital content or subscriptions inside the mobile app.
      </p>

      <H2>Acceptable use</H2>
      <ul className="list-disc space-y-2 pl-5">
        <li>Do not scrape, overload, reverse-engineer or disrupt the service.</li>
        <li>Do not upload malware or attempt to access another person's data.</li>
        <li>Do not post false sightings that could mislead research or safety.</li>
        <li>Do not use the app to break diving, wildlife or maritime law.</li>
      </ul>

      <H2>Our content</H2>
      <p>
        The Benthyo name, chart design, software and editorial content belong
        to us or our licensors. Map, bathymetry and forecast data belong to
        their providers and are used under their terms. You may not copy or
        resell the service without permission.
      </p>

      <H2>Availability and liability</H2>
      <p>
        We work to keep Benthyo available but the service is provided “as is”.
        To the extent the law allows, we are not liable for indirect loss,
        lost data, missed dives or decisions you make from indicative
        conditions. Nothing in these terms limits liability that cannot be
        limited by law, including your mandatory consumer rights.
      </p>

      <H2>Ending the agreement</H2>
      <p>
        You can delete your account at any time in Settings. We may suspend or
        end access if you break these terms or pose a risk to others. Sections
        that by their nature should survive — content licences, disclaimers
        and liability limits — survive termination.
      </p>

      <H2>Changes and law</H2>
      <p>
        We may update these terms and will announce material changes in the
        app. Continued use after the change means you accept the new terms.
        These terms are governed by the laws applicable to the Benthyo entity
        providing the service, without affecting mandatory consumer
        protections in your country.
      </p>
    </LegalShell>
  );
}
