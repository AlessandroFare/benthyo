// Generate the marketing pages into dist/ at build time.
//
//   node scripts/pages.mjs        (from apps/landing, or via build.mjs)
//
// These pages are static and share one shell: same head, same nav/footer/dock
// partials (build.mjs substitutes the <!--#nav--> placeholders). Keeping them
// in one array means the nav can never drift page to page.
//
// Copy here is Benthyo's own; nothing is lifted from another site.

import fs from 'node:fs';
import path from 'node:path';

const here = path.dirname(new URL(import.meta.url).pathname.replace(/^\/([A-Za-z]:)/, '$1'));
const outDir = path.join(here, '..', 'dist');

const SITE = 'https://benthyo.pages.dev';
const FONTS =
  '<link rel="preconnect" href="https://fonts.googleapis.com" />' +
  '<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin />' +
  '<link href="https://fonts.googleapis.com/css2?family=Barlow+Condensed:wght@500;600;700&family=Barlow:wght@400;500;600&display=swap" rel="stylesheet" />';

// The app download block used on the marketing pages. No QR code: the store
// listings are not live yet, so a code that scans to nothing would be worse
// than none.
const QR = `
  <div class="qr-card">
    <div>
      <b>Get the app</b>
      <span>Open it in your browser now — no store, no install. iPhone in review, Android in closed testing. No ads, no subscription inside the app.</span>
      <p style="margin-top:14px"><a class="btn btn-signal" href="https://benthyo-app.pages.dev">Open the app</a></p>
    </div>
  </div>`;

function head(title, description, canonical) {
  return `    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>${title}</title>
    <meta name="description" content="${description}" />
    <meta name="theme-color" content="#04161c" />
    <link rel="icon" href="/assets/favicon.svg" type="image/svg+xml" />
    <link rel="apple-touch-icon" href="/assets/favicon.svg" />
    <link rel="canonical" href="${SITE}${canonical}" />
    <meta property="og:type" content="website" />
    <meta property="og:title" content="${title}" />
    <meta property="og:description" content="${description}" />
    <meta property="og:image" content="${SITE}/assets/og.jpg" />
    <meta name="twitter:card" content="summary_large_image" />
    ${FONTS}
    <link rel="stylesheet" href="/assets/styles.css" />`;
}

function page({ path: urlPath, title, description, body }) {
  return `<!doctype html>
<html lang="en">
  <head>
${head(title, description, urlPath)}
  </head>
  <body>
    <!--#nav-->
    <main id="top" class="page">
${body}
    </main>
    <!--#footer-->
    <!--#dock-->
    <script src="/assets/site.js" defer></script>
  </body>
</html>
`;
}

const head1 = (eyebrow, h1, lede) => `
      <header class="page-head wrap">
        <p class="eyebrow">${eyebrow}</p>
        <h1>${h1}</h1>
        ${lede ? `<p class="lede">${lede}</p>` : ''}
      </header>`;

// --------------------------------------------------------------------- pages

const FEATURES = [
  ['dive-sites', 'Dive sites', "{{sites}} dive sites and {{wrecks}} wrecks on one chart: depth, level, entry and mooring where a centre has written them down, and the source of every record."],
  ['dive-bookings', 'Dive bookings', "Pick a departure, hold your seat or join the waitlist, and skip the group chat. The centre sees who's coming before the boat leaves."],
  ['dive-trips', 'Dive trips', "Plan the trip, collect the dives on it, and see the whole thing on a map and a day-by-day line."],
  ['dive-buddies', 'Dive buddies', "Dive with your people: their dives and photos, the same site already filled in on your log."],
  ['dive-centers', 'Dive centres', "Find a centre, club or liveaboard near the site you want, follow it, and book its next departure."],
  ['dive-computers', 'Dive computers', "Download the dive from your computer, or bring a whole logbook in from the app your dives are in now."],
];

const features = [];

features.push({
  path: '/features',
  title: 'Features — Benthyo',
  description: 'The dive map, the boat booking and the logbook in one app: find the site, book the seat, log the dive.',
  body:
    head1('Features', 'Everything between the idea and the water.',
      "Find the site, book your seat on the boat, and keep the dive. A chart that works without a signal, a booking that doesn't live in a chat thread, and a logbook that remembers what you saw. Free for divers.") +
    `
      <section class="wrap">
        <h2 class="hub-sub">A closer look</h2>
        <p class="hub-lede">The six parts of Benthyo, each with a page of its own.</p>
        <div class="cards">
          ${FEATURES.map(([slug, name, blurb], i) => `
          <article class="card">
            <p class="num">0${i + 1}</p>
            <h3>${name}</h3>
            <p>${blurb}</p>
            <a class="go" href="/features/${slug}">More about ${name.toLowerCase()} →</a>
          </article>`).join('')}
        </div>
      </section>

      <section class="wrap">
        <div class="split">
          <div class="prose">
            <h2>What Benthyo is not</h2>
            <p>Benthyo is a companion, not a dive computer. It does not plan decompression,
            mix gas or replace your training. It books the boat, reads the water, keeps your
            logbook and remembers what you saw.</p>
            <h2>Where the data comes from</h2>
            <p>Bathymetry, seamarks and currents come from public hydrographic and weather
            services. Dive sites, wrecks and centres are compiled from public datasets,
            directories and maps, and from what divers contribute, and <strong>every record
            keeps the source it came from</strong>. Nothing third-party is presented as ours.</p>
          </div>
          <aside>
            ${QR}
          </aside>
        </div>
      </section>`,
});

const FEATURE_BODIES = {
  'dive-sites': {
    title: '{{sites}} dive sites, on your phone — Benthyo',
    description: 'A chart of {{sites}} dive sites and {{wrecks}} registry wrecks, searchable by country and region, working with no signal.',
    eyebrow: 'Features › Dive sites',
    h1: '{{sites}} dive sites, on your phone.',
    lede: 'Dive sites, wrecks and centres on a chart that keeps working on a boat, on a remote beach or in a hotel with no wifi. Read the seabed, the entry and the sea before you book.',
    show: 'dive-sites',
  },
  'dive-bookings': {
    title: 'Dive bookings — Benthyo',
    description: "Book a seat on the boat from the centre's page. Waitlist, reminders and no group chat.",
    eyebrow: 'Features › Dive bookings',
    h1: 'Book the seat. Skip the group chat.',
    lede: "Pick a departure from the centre's page and hold your place. The centre sees you the moment you book, so nobody finds out at the dock that the list got lost.",
    show: 'dive-bookings',
  },
  'dive-trips': {
    title: 'Dive trips — Benthyo',
    description: 'Plan a dive trip with its sites and buddies, then see the dives, the map and the day-by-day line.',
    eyebrow: 'Features › Dive trips',
    h1: 'Plan your dive trips, and remember them.',
    lede: 'A dive trip is more than a list of dives: it is where you went, the days you spent there, the people you dived with and what you came back with. Benthyo keeps it together.',
    show: 'dive-trips',
  },
  'dive-buddies': {
    title: 'Dive buddies — Benthyo',
    description: 'Your buddies’ dives in your feed, the same site and conditions already filled in on your log.',
    eyebrow: 'Features › Dive buddies',
    h1: 'Dive with your people.',
    lede: "The divers you dive with see your dives, and you see theirs. Log a dive they were on and the site, the boat and the conditions are already in.",
    show: 'dive-buddies',
  },
  'dive-centers': {
    title: 'Dive centres - Benthyo',
    description: 'Find a centre, club, resort or liveaboard near a site, follow it, book its next departure, and claim your own listing.',
    eyebrow: 'Features › Dive centres',
    h1: 'Find the centre. Book the boat.',
    lede: "{{centres}} dive centres, clubs, resorts and liveaboards beside the sites you actually want to dive. Follow the ones you like and book their next departure.",
    show: 'dive-centers',
  },
  'dive-computers': {
    title: 'Dive computers and logbook import — Benthyo',
    description: 'Download the dive from a compatible dive computer, or bring a whole logbook in from another app.',
    eyebrow: 'Features › Dive computers',
    h1: 'Download from your dive computer.',
    lede: 'Read a compatible Bluetooth computer straight into the logbook, profile and all. Or bring the log you already keep somewhere else.',
    show: 'dive-computers',
  },
};

const FEATURE_SECTIONS = {
  'dive-sites': `
      <h2>A chart that works without a signal</h2>
      <p>Every site is a point on a chart, gathered into clusters as you zoom out. Bathymetric
      contours and two basemaps (a dark sea chart and a street map) sit over the same map, so
      you can read the seabed before you book the boat. The site catalogue and every site you've
      opened stay on your phone, along with the tiles you've already viewed, so the chart keeps
      drawing after the signal goes. Downloading a whole region isn't in the first release.</p>
      <h2>What each record carries</h2>
      <p>Depth range, or a flag that the depth is only estimated: the site type, the region,
      the country, and whether anyone has confirmed the site against a dive log or a second
      source. Verified is earned, never bought: it comes from a dive being logged here or from
      a second independent source, and an account alone never counts.</p>
      <h2>Entry, exit and mooring</h2>
      <p>Where a centre has written the briefing, it's on the site page: how to enter, where to
      come up, where to tie off and what to watch for. Where nobody has written one yet, there's
      no guess in its place.</p>
      <h2>Provenance you can check</h2>
      <p>Sites come from public datasets, directories and divers. Each one shows its source in the
      record, and the ones that came from a wreck registry rather than a diver are marked as
      exactly that: recorded, not confirmed as a dive site. Wrecks stay in the chart but out
      of the default browse view.</p>
      <div class="cards">
        <article class="card"><h3>Browse by country</h3><p>Country, then region, then the record. Every hub page is a real page.</p><a class="go" href="/dive-sites">Browse dive sites →</a></article>
        <article class="card"><h3>Or open the chart</h3><p>Search by name, country or type and jump straight to the point on the map.</p><a class="go" href="/explore">Explore the chart →</a></article>
        <article class="card"><h3>And the wrecks</h3><p>{{wrecks}} registry wrecks, one toggle away, each marked with where it came from.</p><a class="go" href="/explore">See the wrecks →</a></article>
      </div>`,
  'dive-bookings': `
      <h2>From the site to the seat</h2>
      <p>Start from the dive site you want, open a centre near it and choose a departure.
      Before you confirm you see the sea forecast for the day when it's close, and anything the
      centre will ask for, like a nitrox or insurance document. Group seats, dive packages and
      vouchers work the same way.</p>
      <h2>Full boat? Join the line</h2>
      <p>A full departure takes a waitlist. When someone cancels, the first diver in line gets
      the seat, and the centre doesn't have to send a single message.</p>
      <h2>Everything for the day, in one place</h2>
      <p>The meeting point, the time and the checklist are on your booking, and a reminder lands
      before the boat leaves. If the trip changes, you hear about it.</p>
      <h2>Paid the way the centre works</h2>
      <p>Each centre decides: pay at the centre as always, or online when you book. The booking
      screen shows which.</p>
      <h2>Ask without leaving the app</h2>
      <p>The chat with the centre sits next to the booking, so questions and answers stay with
      the trip.</p>
      <div class="cards">
        <article class="card"><h3>Browse centres</h3><p>Find the centre, then the departure that fits your day.</p><a class="go" href="/centres">Browse centres →</a></article>
        <article class="card"><h3>Run a centre?</h3><p>Departures, waitlists and who's ready, on the operator dashboard.</p><a class="go" href="https://benthyo-dashboard.pages.dev">See the operator dashboard →</a></article>
      </div>`,
  'dive-trips': `
      <h2>Plan it in three steps</h2>
      <div class="steps">
        <div class="step"><div><h3>Start the trip</h3><p>A name, dates and a destination, picked from the chart or straight off your bucket list.</p></div></div>
        <div class="step"><div><h3>Line up the sites</h3><p>Each stop gets a day and a note of its own, so the plan survives the first morning of the holiday.</p></div></div>
        <div class="step"><div><h3>Add your buddies</h3><p>Whoever is coming sees the plan, and their dives land on the same trip.</p></div></div>
      </div>
      <h2>While you are there</h2>
      <p>Log a dive and it finds its trip by itself: the date and the site are enough. Photos
      attach to the dive and the dive attaches to the day, so the trip writes itself as you go.</p>
      <h2>The map and the recap</h2>
      <p>When you get back, the trip is a route on a map and a day-by-day line, with the depth
      profiles, the gas, the marine life and the photos already in place.</p>`,
  'dive-buddies': `
      <h2>The dive, already filled in</h2>
      <p>Dive a site a buddy already logged and the site, the boat, the entry and the
      conditions come across. You add your depth profile and your marine life; the parts that
      were the same for everybody are not retyped.</p>
      <h2>A feed that is only divers</h2>
      <p>No ads, no suggested content. Dives and photos from the people you actually dive
      with, newest first, and a tap to see the dive behind a photo.</p>
      <h2>Credit where the sighting came from</h2>
      <p>Marine life is attributed to the diver who logged it. If two of you saw the same
      grouper, the record says so twice rather than merging you into one anonymous count.</p>`,
  'dive-centers': `
      <h2>Find a centre near the site</h2>
      <p>Start from the dive site you want and see the centres, clubs, resorts and liveaboards
      around it, not the other way round. Each listing shows the country, the type and the
      source it was compiled from.</p>
      <h2>Follow it, and hear first</h2>
      <p>Follow a centre and you hear the moment it publishes a new trip, or when one you've
      booked changes.</p>
      <h2>Book the departure</h2>
      <p>Hold a seat, join the waitlist, pay the way the centre works, and keep the dives you
      do together on the same page as the trip.</p>
      <h2>Unclaimed, and said so</h2>
      <p>Many listings were compiled from public maps and directories and nobody has claimed
      them yet. Those records say <em>unclaimed listing</em> plainly rather than pretending to
      be verified. Claim yours and it's yours: you write the briefing, publish departures and
      take bookings.</p>
      <div class="cards">
        <article class="card"><h3>Browse centres</h3><p>{{centres}} centres and clubs, country by country, with the source on every record.</p><a class="go" href="/centres">Browse dive centres →</a></article>
        <article class="card"><h3>Run a centre?</h3><p>Claim your listing and take your first bookings.</p><a class="go" href="/contact">Claim a listing →</a></article>
      </div>`,
  'dive-computers': `
      <h2>Download the dive</h2>
      <p>Read a compatible Bluetooth dive computer straight into the logbook: the profile,
      the temperatures, the gas and the surface intervals. Android joins when the closed
      test opens up.</p>
      <p>Coverage is still being verified, model by model. Check yours before you rely on it.
      We would rather say "not yet" than have you find out on the boat.</p>
      <h2>Bring the logbook you already have</h2>
      <p>Coming from another app or from a paper log? Import your log as a file and keep it:
      the dives, the sites and the numbers come across, and nothing is thrown away. Import the
      same file twice and the dives you already have are skipped, not doubled.</p>
      <div class="cards">
        <article class="card"><h3>Convert a logbook</h3><p>What Benthyo reads, and how to get your dives out of where they are now.</p><a class="go" href="/dive-log-converter">Open the converter →</a></article>
        <article class="card"><h3>Supported computers</h3><p>The list is being filled in as each model is tested.</p><a class="go" href="/support">Ask about your model →</a></article>
      </div>`,
};

for (const [slug, f] of Object.entries(FEATURE_BODIES)) {
  features.push({
    path: `/features/${slug}`,
    title: f.title,
    description: f.description,
    body:
      head1(f.eyebrow, f.h1, f.lede) +
      `
      <section class="wrap">
        <div class="split">
          <div class="prose">${FEATURE_SECTIONS[f.show]}</div>
          <aside>
            ${QR}
            <div class="cards" style="grid-template-columns:1fr;margin-top:20px">
              <article class="card"><h3>More of Benthyo</h3>
                <p>${FEATURES.filter(([s]) => s !== slug).map(([s, n]) => `<a href="/features/${s}">${n}</a>`).join(' · ')}</p>
                <a class="go" href="/features">All features →</a>
              </article>
            </div>
          </aside>
        </div>
      </section>`,
  });
}

// ------------------------------------------------------------------- updates

const UPDATES = [
  ['November 2026', '1.0', [
    ['Booking', "Book the seat from the centre's page", 'Pick a departure, hold your seat or join the waitlist. A cancelled seat goes to the first diver in line.'],
    ['Booking', 'Pay the way the centre works', 'Each centre chooses: at the centre, or online when you book.'],
    ['Booking', 'Groups, packages and vouchers', 'Book several seats at once, or buy a pack of dives.'],
    ['Centres', 'Follow a centre', 'Hear the moment it publishes a trip, or when one you\'ve booked changes.'],
    ['Briefing', 'The briefing, in writing', "Centres write how to enter, where to exit and where to moor, and it's on the site page."],
    ['Roster', "Know who's ready", "Centres see each diver's certification against the site's level and their last logged dive."],
    ['Photos', 'An album for every departure', 'Centres share the day\'s photos with a QR code.'],
    ['Offline', 'The site catalogue stays on the phone', "The sites you've opened stay on your phone, so the chart keeps drawing after the signal goes."],
    ['Import', 'No doubled dives', 'Import the same file twice and nothing is duplicated.'],
    ['Chart', 'Bathymetric contours', 'The chart now draws the seabed as contours, over a dark sea chart or a street map.'],
    ['Logbook', 'Quick log: one slider, one tap', 'The common dive is logged with a slider for depth and one tap to save. Everything else is optional and stays optional.'],
    ['Offline', 'A visible outbox', 'Edits and deletes queue on the phone and the queue is a list you can read, not a spinner.'],
    ['Catalogue', 'Provenance on every record', 'Dive sites, wrecks and centres each show the source they were compiled from.'],
    ['Species', 'Marine life with a photo and a depth range', 'Log what you saw and keep the life list, sighting by sighting.'],
  ]],
  ['October 2026', '0.8', [
    ['Trips', 'The trip draws itself', 'A logged dive finds its trip by date and site, so the route and the day-by-day line fill in as you dive.'],
    ['Wrecks', 'Registration wrecks kept apart', 'Wreck-registry records stay in the chart but out of the default view, and say what they are.'],
    ['Species', 'Reconciled against WoRMS', 'Names are checked against the register of marine species, so one fish has one name.'],
  ]],
  ['September 2026', '0.7', [
    ['Chart', 'Browse by country', 'Country, then region, then the record - {{records}} records reachable without the map.'],
    ['Centres', 'Dive centres and clubs listed', 'Clubs, resorts and liveaboards near the sites you want, marked unclaimed until they are.'],
    ['Verification', 'Verified is earned', 'A site counts as verified when a dive is logged there or a second source agrees. An account alone never counts.'],
  ]],
  ['August 2026', '0.6', [
    ['Import', 'Bring your logbook', 'Import the log you already keep, from another app or from a file, and keep the dives.'],
    ['Chart', 'A chart that works without a signal', 'Tiles you have opened stay cached, so the chart keeps drawing offshore.'],
  ]],
];

const updates = {
  path: '/updates',
  title: "What's new — Benthyo",
  description: 'New features and improvements in Benthyo, month by month, newest first.',
  body:
    head1('Updates', "What's new in Benthyo",
      'New features and improvements in the app and on the web, month by month, newest first.') +
    `
      <section class="wrap">
        <div class="tl">
          ${UPDATES.map(([month, ver, items]) => `
          <section class="tl-month" id="${month.toLowerCase().replace(/ /g, '-')}">
            <h2>${month}<span class="tl-ver">· v${ver}</span></h2>
            <ul>
              ${items.map(([kind, title, body]) => `<li><span class="kind">${kind}</span><p><strong>${title}.</strong> ${body}</p></li>`).join('')}
            </ul>
          </section>`).join('')}
        </div>
      </section>`,
};

// ------------------------------------------------------------------- compare

const compare = {
  path: '/compare',
  title: 'Compare dive log apps — Benthyo',
  description: 'How Benthyo compares with a typical dive log app and with paper: the chart, the offline logbook, the marine life and the price.',
  body:
    head1('Compare', 'What you get, and what it costs.',
      'Benthyo is free for divers, with no ads and no subscription inside the app. Here is how it sits against a typical dive log app and against the paper logbook and the group chat it replaces.') +
    `
      <section class="wrap">
        <div class="prose" style="max-width:none">
          <table class="cmp">
            <thead>
              <tr><th>&nbsp;</th><th>Benthyo</th><th>A typical dive log app</th><th>Paper logbook</th></tr>
            </thead>
            <tbody>
              <tr><th>Price</th><td class="yes">Free for divers</td><td>Free, or a subscription</td><td>The cost of the book</td></tr>
              <tr><th>Book a seat on the boat</th><td class="yes">From the centre's page, with a waitlist</td><td>Rarely</td><td>A message, and hope</td></tr>
              <tr><th>The site briefing</th><td class="yes">Written down on the site page</td><td>Usually not</td><td>From memory, at the back of the boat</td></tr>
              <tr><th>Changes and reminders</th><td class="yes">Sent before the boat leaves</td><td>Rarely</td><td>A phone call</td></tr>
              <tr><th>Ads</th><td class="yes">None</td><td>Often</td><td class="yes">None</td></tr>
              <tr><th>A chart of dive sites</th><td class="yes">{{sites}} dive sites, {{wrecks}} wrecks</td><td>Some, or none</td><td class="no">None</td></tr>
              <tr><th>Works with no signal</th><td class="yes">Log, edit and delete offline</td><td>Sometimes read-only</td><td class="yes">Always</td></tr>
              <tr><th>Depth profile</th><td class="yes">From a compatible computer</td><td>Usually</td><td class="no">Drawn by hand</td></tr>
              <tr><th>Marine life</th><td class="yes">{{species}} species, sighting by sighting</td><td>Usually a list</td><td class="no">By hand, if at all</td></tr>
              <tr><th>Provenance on site data</th><td class="yes">Source shown on every record</td><td class="no">Usually not</td><td class="no">—</td></tr>
              <tr><th>Your data out</th><td class="yes">Export, and delete for good</td><td>Varies</td><td class="yes">It is yours</td></tr>
              <tr><th>Plans decompression</th><td class="no">No. It is not a computer</td><td>Some do</td><td class="no">No</td></tr>
            </tbody>
          </table>
        </div>
        <div class="cards">
          <article class="card"><h3>The chart</h3><p>{{sites}} dive sites and {{wrecks}} registry wrecks, each with its source.</p><a class="go" href="/explore">Explore the chart →</a></article>
          <article class="card"><h3>Bring your logbook</h3><p>Import the log you already keep instead of starting again.</p><a class="go" href="/dive-log-converter">Open the converter →</a></article>
          <article class="card"><h3>Get the app</h3><p>iPhone in review; Android in closed testing.</p><a class="go" href="/#get-the-app">Open the app →</a></article>
        </div>
      </section>`,
};

// ---------------------------------------------------------------- converter

const converter = {
  path: '/dive-log-converter',
  title: 'Dive log converter — Benthyo',
  description: 'Move a dive log into Benthyo: what it reads, what it keeps, and how to export from where your dives are now.',
  body:
    head1('Dive log converter', 'Bring your logbook with you.',
      'You have years of dives somewhere already. Benthyo reads a log file and keeps all of it: the dives, the sites, the numbers. Rather than asking you to start again.') +
    `
      <section class="wrap">
        <div class="split">
          <div class="prose">
            <h2>What it reads</h2>
            <ul>
              <li><strong>CSV</strong> with a date column and, where you have them, depth, duration, site and gas.</li>
              <li><strong>The export from common logbook apps</strong>, mapped to Benthyo's fields during import.</li>
              <li><strong>UDDF</strong>, the interchange format dive computers and desktop software write.</li>
            </ul>
            <h2>What it keeps</h2>
            <p>Every dive, in order, with its site matched to the chart where a site matches and
            left as free text where it does not. Nothing is silently dropped: the import report
            says what was matched, what was guessed and what needs your eye.</p>
            <h2>What it will not do</h2>
            <p>It will not invent a depth profile where the file has none, and it will not
            overwrite a dive you already logged here. Import runs into an empty logbook, or
            into one that only receives the dives it does not already have.</p>
            <h2>How the import runs</h2>
            <div class="steps">
              <div class="step"><div><h3>Export from where your dives are</h3><p>Every app has an export; it is usually in Settings.</p></div></div>
              <div class="step"><div><h3>Import into Benthyo</h3><p>Pick the file. You get a report before anything is saved.</p></div></div>
              <div class="step"><div><h3>Check the report</h3><p>Fix the handful of sites it could not match, and you are done.</p></div></div>
            </div>
            <h2>Paper logbooks</h2>
            <p>Photograph a page and type the dives in, or use the numbering and the counters
            Benthyo keeps so your paper book and your phone agree on which dive is which.</p>
          </div>
          <aside>
            ${QR}
            <p class="prov" style="margin-top:18px">Import runs on the phone, in the app. There is no upload
            page to leave your log on, and it is free, like the rest of it.</p>
          </aside>
        </div>
      </section>`,
};

// ---------------------------------------------------------------------- blog

const POSTS = [
  {
    slug: 'how-to-read-a-seabed',
    kind: 'Chart',
    date: '2026-11-18',
    title: 'How to read a seabed before you book the boat',
    lede: 'Contours, marks and the difference between a 12 m reef and a 40 m wall: what the chart is actually telling you.',
    body: `
      <p>A dive site is a shape. The chart's job is to show you that shape before you are on
      the boat with your kit on.</p>
      <h2>Contours are the whole story</h2>
      <p>Bathymetric contours join points of equal depth. Where they crowd together, the
      bottom is steep: a wall, a drop-off, a pinnacle. Where they spread out, the bottom is
      flat and the dive is a swim rather than a descent. The single most useful thing on a
      dive site record is not the maximum depth: it is whether 30 m is a wall you drift along
      or a muddy plain you cross.</p>
      <h2>Depth range, honestly labelled</h2>
      <p>Benthyo shows a depth range and, where the numbers were inferred rather than
      measured, marks the depth as estimated. A site with an estimated 40 m is not the same
      claim as a site someone dropped a line on, and the record says which one you are
      looking at.</p>
      <h2>Marks and currents</h2>
      <p>Seamarks tell you where the channel and the moorings are. Surface currents tell you
      whether the drift is going to take you past the reef or away from the boat. Neither one
      replaces a briefing from the skipper, but both make the briefing make sense.</p>
      <h2>The record is not the briefing</h2>
      <p>A chart record is compiled from open sources and from what divers logged. It is a
      companion to the site briefing, not a substitute for it. If a record is wrong, the
      source is shown on the record and you can tell us, and that is how it gets better.</p>`,
  },
  {
    slug: 'where-the-sites-come-from',
    kind: 'Catalogue',
    date: '2026-11-05',
    title: 'Where the {{records}} catalogue records actually come from',
    lede: 'A dozen public sources, one wreck registry and a pile of diver contributions, and why every record shows its source.',
    body: `
      <p>Nobody dives every record in a catalogue. So the catalogue is a compilation, and a
      compilation is only as honest as its provenance.</p>
      <h2>Public datasets and directories</h2>
      <p>The bulk comes from public datasets and directories: Wikidata, OpenStreetMap and
      its dive-site subsets, Wikivoyage, OpenDiveMap, OpenDiving Commons, the EMODnet
      shipwreck registry and community and business directories. Each has its own licence
      and its own idea of what a dive site is.</p>
      <h2>Registry wrecks are not dive sites</h2>
      <p>The shipwreck registry is a record of where a wreck is, not a statement that it is
      divable or reachable. Those records stay in the chart but out of the default browse
      view, and each one says plainly that it is a registry entry.</p>
      <h2>Businesses are not dive sites</h2>
      <p>A dive centre is a business with an address. It belongs in the centres list, not in
      the sites list, and it is kept there.</p>
      <h2>Why the source is on the record</h2>
      <p>Because the alternative is pretending we surveyed the seabed, and we did not. When a
      record has a country field of <em>XX</em>, that is not a bug. It means the point sits in
      no country's waters, or in an area the source did not place.</p>`,
  },
];

const blog = {
  path: '/blog',
  title: 'Blog — Benthyo',
  description: 'Notes on the chart, the logbook, marine life and the data behind them.',
  body:
    head1('Blog', 'Notes from the chart.',
      'Longer pieces on the data, the seabed and the logbook. Written by us, not generated in bulk.') +
    `
      <section class="wrap">
        <div class="posts">
          ${POSTS.map((p) => `
          <a class="post" href="/blog/${p.slug}">
            <span class="kind">${p.kind}</span>
            <h3>${p.title}</h3>
            <p>${p.lede}</p>
            <time datetime="${p.date}">${new Date(p.date).toLocaleDateString('en-GB', { day: 'numeric', month: 'long', year: 'numeric' })}</time>
          </a>`).join('')}
        </div>
      </section>`,
};

const posts = POSTS.map((p) => ({
  path: `/blog/${p.slug}`,
  title: `${p.title} — Benthyo`,
  description: p.lede,
  body:
    head1(p.kind + ' · ' + new Date(p.date).toLocaleDateString('en-GB', { day: 'numeric', month: 'long', year: 'numeric' }), p.title, p.lede) +
    `
      <section class="wrap">
        <div class="prose">${p.body}
          <p style="margin-top:40px"><a href="/blog">← All posts</a></p>
        </div>
      </section>`,
}));

// ------------------------------------------------------------------ write/contact

const writeWithUs = {
  path: '/write-with-us',
  title: 'Write with us — Benthyo',
  description: 'Contribute a site, a sighting or a correction to the Benthyo chart and get the credit.',
  body:
    head1('Write with us', 'Help build the chart.',
      'The catalogue is only as good as the people who dive it. There are three ways to add to it, and all three come with credit.') +
    `
      <section class="wrap">
        <div class="cards">
          <article class="card"><p class="num">01</p><h3>Log the dive</h3><p>Every dive adds to what is known about a site: how deep it really is, what the entry was like, what the conditions were that day.</p><a class="go" href="/#get-the-app">Open the app →</a></article>
          <article class="card"><p class="num">02</p><h3>Correct a record</h3><p>Wrong name, wrong country, a depth that cannot be right — tell us and we will check it against the source that supplied it.</p><a class="go" href="/support">Send a correction →</a></article>
          <article class="card"><p class="num">03</p><h3>Write a piece</h3><p>A dive site worth explaining, a seabed worth reading, a species people get wrong. Pitches by email, and you keep the byline.</p><a class="go" href="mailto:hello@benthyo.com?subject=Pitch">Pitch a piece →</a></article>
        </div>
        <div class="prose" style="margin-top:44px">
          <h2>What we pay</h2>
          <p>Nothing yet — Benthyo is free and has no ads, so there is no budget to pay from. What
          you get instead is the byline, the credit on the sighting, and the record going in the
          chart credited to you. If that changes, this page changes first.</p>
          <h2>What we do not publish</h2>
          <p>Anything copied from somewhere else without the right to publish it. Charts and
          guides are licensed; we ask before we use them.</p>
        </div>
      </section>`,
};

const contact = {
  path: '/contact',
  title: 'Contact — Benthyo',
  description: 'One address for support, corrections, listing claims and pitches: hello@benthyo.com.',
  body:
    head1('Contact', 'One address.',
      'Support, corrections, claims and pitches all go to the same place, and one person reads it. The more of the detail you include, the fewer round trips it takes.') +
    `
      <section class="wrap">
        <div class="split">
          <div>
            <form class="form" action="mailto:hello@benthyo.com" method="post" enctype="text/plain">
              <div class="row">
                <label>Full name<input name="name" autocomplete="name" required /></label>
                <label>Your email<input type="email" name="email" autocomplete="email" required /></label>
              </div>
              <label>What is it about
                <select name="topic">
                  <option>A correction to a dive site</option>
                  <option>A correction to a dive centre listing</option>
                  <option>Claim my dive centre listing</option>
                  <option>A question about my data or my account</option>
                  <option>A bug in the app</option>
                  <option>A pitch for the blog</option>
                  <option>Something else</option>
                </select>
              </label>
              <label>Details<textarea name="details" required placeholder="The site or listing name, the country, and what is wrong or what you need."></textarea></label>
              <button class="btn btn-signal" type="submit">Send the message</button>
              <p class="prov">This opens your mail app so the message comes from your own
              address — nothing is sent from this page, and nothing is stored on it.</p>
            </form>
          </div>
          <aside>
            <div class="cards" style="grid-template-columns:1fr;margin-top:0">
              <article class="card"><h3>hello@benthyo.com</h3>
                <p>Support and corrections, within two working days. Data and deletion requests are answered within 30 days, usually much sooner.</p>
                <a class="go" href="mailto:hello@benthyo.com">Email us →</a></article>
              <article class="card"><h3>Delete your account</h3>
                <p>In the app under Settings, or on the web.</p>
                <a class="go" href="/account-deletion">Account deletion →</a></article>
              <article class="card"><h3>Report a problem</h3>
                <p>What to include so it gets fixed in one pass.</p>
                <a class="go" href="/support">Support →</a></article>
            </div>
          </aside>
        </div>
      </section>`,
};

// ---------------------------------------------------------------------- legal
//
// These three live on the brand host, not on the operator dashboard: a store
// reviewer or an unhappy user must reach them without a redirect to another
// domain and without JavaScript. The text matches the dashboard's copy.

const LEGAL_EFFECTIVE = '16 November 2026';

const legalFoot = `
          <p style="margin-top:40px">
            <a href="/privacy">Privacy</a> · <a href="/terms">Terms</a> ·
            <a href="/account-deletion">Delete your account</a> ·
            <a href="/support">Support</a>
          </p>`;

const privacy = {
  path: '/privacy',
  flat: true,
  title: 'Privacy policy — Benthyo',
  description: 'What Benthyo collects, why, who processes it, how long it is kept and how to get a copy or delete it.',
  body:
    head1('Legal · effective ' + LEGAL_EFFECTIVE, 'Privacy policy',
      'Benthyo is a dive logbook, dive-site chart and marine-life app. This policy explains what we collect, why, who processes it and how you control it.') +
    `
      <section class="wrap">
        <div class="prose">
          <h2>What we collect</h2>
          <ul>
            <li><strong>Account:</strong> email address, username, full name, avatar, bio, certification
            level and agency. Passwords are handled by our authentication provider and are never visible
            to us.</li>
            <li><strong>Dive logs:</strong> dates and times, depths, temperatures, tank pressures and sizes,
            gas mix, buddy name, notes, ratings, the site, and dive-computer profile samples you import.</li>
            <li><strong>Sightings and photos:</strong> species, count, depth, confidence, notes, site,
            timestamp, and the photos you attach.</li>
            <li><strong>Community content:</strong> messages, feed posts, reviews, and the report or block
            actions you take.</li>
            <li><strong>Location:</strong> with your permission, your device location centres the chart and
            shows distance to sites. Coordinates are stored only when you attach them to a log, a sighting
            or a review.</li>
            <li><strong>Device and diagnostics:</strong> app version, device model, operating system and
            crash reports, used to keep the app working.</li>
          </ul>

          <h2>Why we use it</h2>
          <ul>
            <li>To run your account and sync your logbook offline and across devices.</li>
            <li>To show dive sites, sea conditions and safety prep for the dives you plan.</li>
            <li>To identify species from photos you choose to submit. The app asks for your permission
            before the first photo leaves the device.</li>
            <li>To publish the feed, messages and reviews you create.</li>
            <li>To moderate abuse, investigate reports and keep divers safe.</li>
            <li>To build public biodiversity records when you opt in to citizen-science sharing.</li>
            <li>To fix crashes and improve the app.</li>
          </ul>

          <h2>Who receives it</h2>
          <p>We use service providers that process data on our instructions:</p>
          <ul>
            <li><strong>Supabase</strong> — authentication, database and file metadata hosting.</li>
            <li><strong>Cloudflare R2</strong> — storage and delivery of the photos you upload.</li>
            <li><strong>Sentry</strong> — crash and error diagnostics, where it is enabled in the build.</li>
            <li><strong>Groq</strong> — receives the photo you submit for AI-assisted species
            identification and returns a candidate species.</li>
            <li><strong>iNaturalist</strong> — receives the photo you submit for species identification.</li>
            <li><strong>Esri, EMODnet, OpenSeaMap and Open-Meteo</strong> — receive map tile or coordinate
            requests so the chart and the marine forecast can load.</li>
            <li><strong>Stripe</strong> — processes payments for real-world services sold by dive operators
            through the operator dashboard, not inside the Benthyo app.</li>
            <li><strong>GBIF</strong> — receives verified occurrence records when you opt in to public
            biodiversity sharing.</li>
          </ul>
          <p>We do not sell personal data and the app carries no advertising or tracking SDKs. We disclose
          data only when the law requires it, or when it is necessary to protect someone's safety.</p>

          <h2>What is public</h2>
          <p>Your profile and logbook are private by default. If you enable a public logbook, other people
          can see your username, avatar, certification level, dive summaries and life list — never your
          email, notes or exact location unless you add them yourself. Verified sightings shared with GBIF
          are published as occurrence records under CC BY 4.0, with your Benthyo username as the
          contributor.</p>

          <h2>How long we keep it</h2>
          <p>Account data and logs are kept while your account exists. Reports and moderation records are
          kept as long as needed to investigate and prevent repeat abuse. Backups rotate on a rolling
          schedule. When you delete your account we remove your profile, logs, sightings, photos, messages
          and feed posts, except records we must keep for legal or security reasons.</p>

          <h2>Your choices and rights</h2>
          <ul>
            <li><strong>Access and export:</strong> Settings → Download my data gives you a JSON copy of
            what we store.</li>
            <li><strong>Delete:</strong> Settings → Delete my account erases your account and its content.
            There is <a href="/account-deletion">a page for it</a>, and you can email us.</li>
            <li><strong>Correct:</strong> edit your profile, logs and sightings in the app.</li>
            <li><strong>Object or restrict:</strong> email
            <a href="mailto:hello@benthyo.com">hello@benthyo.com</a>. If you are in the EEA or the UK you
            may also complain to your data-protection authority.</li>
          </ul>

          <h2>Children</h2>
          <p>Benthyo is not directed to children under 13. Junior divers use the app with a parent or
          guardian. If you believe a child under 13 has created an account, contact us and we will remove
          it.</p>

          <h2>Security and changes</h2>
          <p>Data is encrypted in transit with TLS and access is restricted with row-level security. No
          system is perfect: report a concern to <a href="mailto:hello@benthyo.com">hello@benthyo.com</a>.
          If we make a material change to this policy we announce it in the app before it takes effect.</p>
          ${legalFoot}
        </div>
      </section>`,
};

const terms = {
  path: '/terms',
  flat: true,
  title: 'Terms and community rules — Benthyo',
  description: 'The agreement between you and Benthyo: your content, community rules, dive safety, bookings and limits of liability.',
  body:
    head1('Legal · effective ' + LEGAL_EFFECTIVE, 'Terms and community rules',
      'These terms are an agreement between you and Benthyo. By creating an account or using the app you accept them. If you do not agree, do not use the service.') +
    `
      <section class="wrap">
        <div class="prose">
          <h2>Who can use Benthyo</h2>
          <p>You must be at least 13 years old and able to enter into a binding agreement. Junior divers
          use the app with a parent or guardian. You are responsible for your account and for keeping your
          password safe.</p>

          <h2>Your content</h2>
          <p>You keep ownership of your logs, photos, sightings, posts and messages. You give us a
          worldwide, non-exclusive licence to host, store, display and moderate that content so we can run
          the service. You confirm you have the right to share what you upload.</p>
          <p>Verified sightings you choose to share with citizen-science partners are published as
          biodiversity occurrence records under CC BY 4.0, with attribution to your Benthyo username.</p>

          <h2>Zero tolerance for abuse</h2>
          <p>There is no place on Benthyo for harassment, hate speech, threats, nudity or sexual content,
          spam, scams, impersonation, illegal activity, or content that endangers divers or wildlife. That
          applies to every profile, message, feed post, review and photo.</p>
          <ul>
            <li>Use <strong>Report</strong> on any post, message or profile. Reports are reviewed within
            24 hours.</li>
            <li>Use <strong>Block</strong> to stop messages and hide that person's content from your
            account.</li>
            <li>We may remove content, suspend or terminate accounts, and report serious abuse to the
            authorities. We keep a record of moderation decisions to protect the community.</li>
            <li>Urgent safety or legal issue: <a href="mailto:hello@benthyo.com">hello@benthyo.com</a>.</li>
          </ul>

          <h2>Dive safety</h2>
          <p>Benthyo is a planning and logging companion, not a dive computer, a supervisor or a substitute
          for training. Depths, currents, visibility, weather, marine forecasts and site notes are
          indicative and can be wrong or out of date. Always dive within your certification, use a buddy,
          run your own gas and decompression plan, check local conditions and follow your operator's
          briefing. You dive at your own risk.</p>

          <h2>Bookings and payments</h2>
          <p>Dive trips, courses, gear rental and other real-world services are sold by independent
          operators, not by Benthyo. The contract is between you and the operator, and their prices,
          cancellation rules and safety requirements apply. Payments are processed by Stripe. Benthyo does
          not sell digital content or subscriptions inside the mobile app.</p>

          <h2>Acceptable use</h2>
          <ul>
            <li>Do not scrape, overload, reverse-engineer or disrupt the service.</li>
            <li>Do not upload malware or attempt to reach another person's data.</li>
            <li>Do not post false sightings that could mislead research or safety.</li>
            <li>Do not use the app to break diving, wildlife or maritime law.</li>
          </ul>

          <h2>Our content</h2>
          <p>The Benthyo name, the chart design, the software and the editorial content belong to us or our
          licensors. Map, bathymetry and forecast data belong to their providers and are used under their
          terms. You may not copy or resell the service without permission.</p>

          <h2>Availability and liability</h2>
          <p>We work to keep Benthyo available, but the service is provided “as is”. To the extent the law
          allows, we are not liable for indirect loss, lost data, missed dives, or decisions you make from
          indicative conditions. Nothing here limits liability that cannot be limited by law, including
          your mandatory consumer rights.</p>

          <h2>Ending the agreement</h2>
          <p>You can delete your account at any time in Settings. We may suspend or end access if you break
          these terms or pose a risk to others. Sections that by their nature should survive — content
          licences, disclaimers and liability limits — survive termination.</p>

          <h2>Changes and law</h2>
          <p>We may update these terms and will announce material changes in the app. Continued use after
          the change means you accept the new terms. These terms are governed by the laws applicable to the
          Benthyo entity providing the service, without affecting mandatory consumer protections in your
          country.</p>
          ${legalFoot}
        </div>
      </section>`,
};

const accountDeletion = {
  path: '/account-deletion',
  flat: true,
  title: 'Delete your account — Benthyo',
  description: 'How to delete your Benthyo account and everything attached to it, in the app or by email.',
  body:
    head1('Account · effective ' + LEGAL_EFFECTIVE, 'Delete your account',
      'You can delete your Benthyo account and its data at any time. There is no charge and no reason needed.') +
    `
      <section class="wrap">
        <div class="prose">
          <h2>In the app (fastest)</h2>
          <ol>
            <li>Open Benthyo and sign in.</li>
            <li>Go to Profile → Settings → Delete my account.</li>
            <li>Type DELETE to confirm.</li>
          </ol>
          <p>The account and its content are erased immediately. Sign in with Apple tokens are revoked as
          part of the same step.</p>

          <h2>By email</h2>
          <p>If you cannot sign in, email
          <a href="mailto:hello@benthyo.com?subject=Delete%20my%20account">hello@benthyo.com</a> from the
          address on the account with the subject “Delete my account”. We verify the request and complete
          it within 30 days.</p>

          <h2>What is deleted</h2>
          <ul>
            <li>Your profile, email, username, avatar and bio.</li>
            <li>Dive logs, sightings, photos, life list and certifications.</li>
            <li>Feed posts, messages, reviews and reports you created.</li>
            <li>Saved sites, and the device-local logbook data on your next sign-in.</li>
          </ul>
          <p>We may keep a limited record of moderation reports and security events where the law requires
          it. Backups rotate on a rolling schedule. Nothing in this process cancels a trip, a course or a
          rental you booked with an independent dive operator: contact that operator directly.</p>
          ${legalFoot}
        </div>
      </section>`,
};

// ---------------------------------------------------------------------- write

const pages = [ ...features, updates, compare, converter, blog, ...posts, writeWithUs, contact, privacy, terms, accountDeletion ];

export function buildPages() {
  fs.mkdirSync(outDir, { recursive: true });
  let n = 0;
  for (const p of pages) {
    const rel = p.path === '/' ? 'index.html'
      : p.flat ? `${p.path.replace(/^\//, '')}.html`
      : `${p.path.replace(/^\//, '')}/index.html`;
    const file = path.join(outDir, rel);
    fs.mkdirSync(path.dirname(file), { recursive: true });
    fs.writeFileSync(file, page(p));
    n++;
  }
  return n;
}

if (import.meta.url === `file:///${process.argv[1].replace(/\\/g, '/')}`) {
  console.log(`pages: ${buildPages()} written to dist/`);
}
