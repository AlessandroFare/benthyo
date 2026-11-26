/* Sample community layer for the catalogue pages.
 *
 * Benthyo has no public users yet, so the reviews, replies, ratings and media
 * here are invented to show what a populated record looks like. They are
 * generated, never scraped: profiles are monogram avatars (no real faces, no
 * real people's photos), text comes from templates below, and the media is a
 * set of public-domain stills plus one CC BY clip, credited under each gallery.
 *
 * Everything is seeded from the record's uid, so a site always shows the same
 * reviewers and the same photos on every page load and in every place it
 * appears. Window.__demo = false switches the whole layer off.
 *
 * The invention is declared on the page it appears on (Demo.notice) — these are
 * not real divers' words, and nothing here should be shown as if they were.
 */
(function () {
  'use strict';

  var OFF = window.__demo === false;
  var MEDIA = '/assets/demo/';
  var PHOTOS = ['u01.jpg', 'u02.jpg', 'u03.jpg', 'u04.jpg', 'u05.jpg', 'u06.jpg',
    'u07.png', 'u08.png', 'u09.jpg', 'u10.jpg', 'u11.png', 'u12.png'];
  var CLIP = 'clip.webm';

  // ---------------------------------------------------------------- random

  // FNV-1a: a uid gives a stable seed, so the same record always reads the same.
  function hash(s) {
    var h = 2166136261;
    for (var i = 0; i < String(s).length; i++) {
      h ^= String(s).charCodeAt(i);
      h = Math.imul(h, 16777619);
    }
    return h >>> 0;
  }
  function rng(seed) {
    var a = seed >>> 0;
    return function () {
      a = (a + 0x6D2B79F5) >>> 0;
      var t = Math.imul(a ^ (a >>> 15), 1 | a);
      t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
      return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
    };
  }
  function pick(r, arr) { return arr[Math.floor(r() * arr.length) % arr.length]; }
  function shuffled(r, arr) {
    var a = arr.slice();
    for (var i = a.length - 1; i > 0; i--) {
      var j = Math.floor(r() * (i + 1));
      var t = a[i]; a[i] = a[j]; a[j] = t;
    }
    return a;
  }
  function int(r, lo, hi) { return lo + Math.floor(r() * (hi - lo + 1)); }

  function esc(v) {
    return String(v == null ? '' : v)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }

  // --------------------------------------------------------------- profiles

  var FIRST = ['Marta', 'Deniz', 'Bram', 'Sinead', 'Tomas', 'Aiko', 'Lars', 'Priya', 'Nuno', 'Elif',
    'Kasia', 'Rafael', 'Ingrid', 'Yusuf', 'Chloe', 'Mateo', 'Freya', 'Hugo', 'Amara', 'Jonas',
    'Nele', 'Diego', 'Róisín', 'Kenji', 'Sanne', 'Andrei', 'Maya', 'Fintan', 'Luiza', 'Oskari',
    'Bethan', 'Cem', 'Greta', 'Rowan', 'Iris', 'Pedro', 'Anouk', 'Serkan', 'Maeve', 'Sofia'];
  var LAST = ['Kowalczyk', 'Aydın', 'de Vries', 'Ó Braonáin', 'Novák', 'Tanaka', 'Lindqvist', 'Nair',
    'Ferreira', 'Demir', 'Zielińska', 'Almeida', 'Halvorsen', 'Kaya', 'Beaumont', 'Reyes',
    'Sandvik', 'Marchand', 'Okafor', 'Berg', 'Vermeulen', 'Salazar', 'Mac Aodha', 'Ito',
    'Bakker', 'Popescu', 'Sharma', 'Gallagher', 'Costa', 'Virtanen', 'Pritchard', 'Yılmaz',
    'Møller', 'Doyle', 'Jansen', 'Moreau', 'Nyberg', 'Rossi', 'Lynch', 'Petrova'];
  var HOME = ['Italy', 'Spain', 'Caçador', 'Portugal', 'Greece', 'Croatia', 'Malta', 'Egypt', 'Mexico',
    'Thailand', 'Indonesia', 'Philippines', 'Australia', 'South Africa', 'Norway', 'Sweden',
    'Netherlands', 'Germany', 'Poland', 'Türkiye', 'Ireland', 'United Kingdom', 'United States',
    'Canada', 'Brazil', 'New Zealand', 'Japan', 'Israel', 'Oman', 'Maldives'];
  var CERTS = ['Open Water', 'Advanced Open Water', 'Rescue Diver', 'Divemaster', 'Instructor',
    'Advanced Open Water', 'Rescue Diver', 'Advanced Open Water', 'Master Diver', 'Divemaster'];

  function profiles(r, n) {
    var firsts = shuffled(r, FIRST), lasts = shuffled(r, LAST), homes = shuffled(r, HOME), certs = shuffled(r, CERTS);
    var out = [];
    for (var i = 0; i < n; i++) {
      var first = firsts[i % firsts.length], last = lasts[(i * 3 + 1) % lasts.length];
      out.push({
        name: first + ' ' + last,
        initials: (first[0] + last[0]).toUpperCase(),
        home: homes[(i * 5 + 2) % homes.length],
        cert: certs[i % certs.length],
        dives: int(r, 60, 1400),
        hue: int(r, 0, 359),
      });
    }
    return out;
  }

  // ------------------------------------------------------------------ text

  var BODIES = [
    function (c) { return 'Dropped in on the north side and drifted the whole wall. Viz was around 20 m, water at 19 °C in a 5 mm. ' + c.life + ' is thick on the rock about halfway along — worth stopping for instead of chasing the end of the wall.'; },
    function (c) { return 'Better than the guidebooks say. We had the place to ourselves, entry off the boat, no current worth mentioning. ' + c.depth + ' is plenty for an air dive if you keep it shallow on the way back.'; },
    function (c) { return 'Current picked up on the second half and we ended up doing a proper drift. Not a site for a new diver on a spring tide, but a lovely ride otherwise.'; },
    function (c) { return 'Third time here. Best light is the morning, before the boat traffic stirs the sand up. ' + c.life + ' everywhere on the top of the reef.'; },
    function (c) { return 'Went in expecting a lot and it was fine rather than amazing. Visibility was down to about 8 m the day we were there, which I suspect is not typical.'; },
    function (c) { return 'Great for a check-out dive after a break. Shallow, easy to navigate, plenty to look at without going deep. ' + c.life + ' right under the boat.'; },
    function (c) { return 'The structure is more interesting than the fish. Swim through it slowly and look in the gaps — that is where everything is hiding.'; },
    function (c) { return 'Boat ride is about 25 minutes from the harbour. Bring a hood; the thermocline at around 18 m is a shock after the surface.'; },
    function (c) { return 'Logged two dives here back to back and they read completely differently. Afternoon had the better light, morning had the better visibility.'; },
    function (c) { return 'Rocky entry, so booties and a bit of care. Once you are in it opens out into sand with patches of reef and the odd ' + c.life + ' if you look.'; },
    function (c) { return 'Good site, badly described online. It is not the drop-off people keep talking about — it is a slope, and a nice one. ' + c.depth + ' if you follow it down.'; },
    function (c) { return 'We had 26 °C and no current at all, which made it a very relaxed dive. Saw ' + c.life + ' and a lot of small stuff on the way up.'; },
    function (c) { return 'Worth the trip for the topography alone. Take a torch for the overhangs, there is colour in there the ambient light does not reach.'; },
    function (c) { return 'Busy with dive boats mid-morning, so go early or go late. Nothing wrong with the site itself, just a lot of fins in the water.'; },
    function (c) { return 'Perfect second dive. Flat, sheltered, shallow enough to make a tank last. ' + c.life + ' on the way back to the pick-up.'; },
    function (c) { return 'I had read that it is only worth it in good conditions and that held up: on a calm day it is superb, and I would not bother in a swell.'; },
    function (c) { return 'Depth is overstated in most write-ups. You can see most of it inside 20 m and the best of it is shallower still.'; },
    function (c) { return 'Nice drift with a gentle current and a lot of life along the edge. The safety stop over the sand is pleasant rather than dull.'; },
    function (c) { return 'First time diving here and it did not disappoint. Brought my buddy who had not dived in three years and she was fine with it.'; },
    function (c) { return 'Parking and kit-up is a bit of a faff, then it is all water and reef and worth it. Take the notes below on the entry seriously.'; },
  ];

  var REPLIES = [
    function (c) { return 'Glad you got good conditions — it fishes very differently when the swell is up.'; },
    function () { return 'Thanks for the note on the current, adding that to my plan for next month.'; },
    function () { return 'We were there the week before and had half that visibility. Bad luck on the day.'; },
    function () { return 'Which side did you drop in on? The north entry is the one I keep being told to use.'; },
    function () { return 'Good shout on the torch. It is a completely different dive with one.'; },
    function () { return 'Logging this one for the season, thank you.'; },
  ];

  var NOTES = ['Two more dives here and this is a favourite.', 'Better in the shoulder season.',
    'Worth it as a second dive.', 'Bring a torch.', 'Not one for a rough day.',
    'Take the guide, the site reads much better with one.'];

  // ----------------------------------------------------------------- model

  var media = null;
  var mediaReady = null;
  function ready() {
    if (mediaReady) return mediaReady;
    mediaReady = fetch(MEDIA + 'credits.json')
      .then(function (r) { return r.ok ? r.json() : []; })
      .then(function (j) { media = j; return j; })
      .catch(function () { media = []; return []; });
    return mediaReady;
  }
  function credits() { return media || []; }
  function creditLine(files) {
    var list = credits(), by = {}, order = [];
    files.forEach(function (f) {
      var c = list.filter(function (x) { return x.file === f; })[0];
      if (!c) return;
      var who = shortAuthor(c.author || 'Wikimedia Commons');
      if (!by[c.licence]) { by[c.licence] = []; order.push(c.licence); }
      if (by[c.licence].indexOf(who) < 0) by[c.licence].push(who);
    });
    if (!order.length) return '';
    return 'Media: ' + order.map(function (lic) {
      var who = by[lic];
      return who.slice(0, 3).join(', ') + (who.length > 3 ? ' and others' : '') + ' (' + lic + ')';
    }).join(' · ');
  }
  function shortAuthor(a) {
    var s = String(a).replace(/\s+/g, ' ').replace(/\.$/, '').trim();
    s = s.replace(/,\s*(U\.S\.\s*)?(Fish and Wildlife Service|National Oceanic and Atmospheric Administration|USGS[^,]*)$/i, '');
    return s.length > 34 ? s.slice(0, 32) + '…' : s;
  }
  function initialsOf(name) {
    var p = String(name).split(/[\s.]+/).filter(Boolean);
    return (((p[0] || ' ')[0] || ' ') + ((p[1] || ' ')[0] || ' ')).toUpperCase().trim() || 'D';
  }
  function hueOf(name) { return hash(name) % 360; }

  function reviewSet(uid, ctx) {
    var r = rng(hash('reviews:' + uid));
    var people = profiles(r, 7);
    var n = int(r, 3, 5);
    // One lifetime average drives both the headline and the shape of the
    // breakdown, so the bars and the score can never contradict each other.
    var avg = Math.round((3.8 + r() * 1.0) * 10) / 10;
    var dist = ratingDist(avg);
    var list = [];
    for (var i = 0; i < n; i++) {
      var stars = drawRating(r, dist);
      var days = int(r, 3, 420);
      var when = new Date(Date.now() - days * 86400000);
      var body = pick(r, BODIES)({
        life: pick(r, ['Fish life', 'Soft coral', 'The reef', 'Anemones and the small stuff', 'Baitfish', 'Gorgonians']),
        depth: (ctx.maxDepth ? ctx.maxDepth + ' m' : 'the bottom'),
      });
      list.push({
        p: people[i], stars: stars, when: when, days: days, body: body,
        dived: int(r, 1, 6), helpful: int(r, 0, 34),
        reply: r() > 0.55 ? { who: r() > 0.5 ? 'Benthyo' : pick(r, people.filter(function (q, j) { return j !== i; })).name, body: pick(r, REPLIES)({}) } : null,
        photo: r() > 0.68 ? PHOTOS[Math.floor(r() * PHOTOS.length)] : null,
        note: r() > 0.82 ? pick(r, NOTES) : '',
      });
    }
    list.sort(function (a, b) { return a.days - b.days; });
    var total = int(r, 9, 480);
    var breakdown = countsFor(dist, total);
    // Show the mean the bars actually describe, so the score cannot contradict them.
    var mean = breakdown.reduce(function (s, c) { return s + c.stars * c.n; }, 0) / total;
    return { list: list, average: Math.round(mean * 10) / 10, total: total, breakdown: breakdown };
  }

  // Weight 5..1 stars by distance from the average, plus a flat floor so no
  // bucket ever renders as an exact zero. Returns normalised weights.
  function ratingDist(avg) {
    var w = [5, 4, 3, 2, 1].map(function (s) {
      return 0.96 * Math.exp(-1.15 * (s - avg) * (s - avg)) + 0.04 / 5;
    });
    var sum = w.reduce(function (a, b) { return a + b; }, 0);
    return w.map(function (x) { return x / sum; });
  }
  function drawRating(r, dist) {
    var x = r(), c = 0;
    for (var i = 0; i < dist.length; i++) { c += dist[i]; if (x <= c) return 5 - i; }
    return 1;
  }
  function countsFor(dist, total) {
    var counts = dist.map(function (p) { return Math.round(total * p); });
    var drift = total - counts.reduce(function (a, b) { return a + b; }, 0);
    if (drift) {
      var big = counts.indexOf(Math.max.apply(null, counts));
      counts[big] = Math.max(0, counts[big] + drift);
    }
    return counts.map(function (n, i) { return { stars: 5 - i, n: n }; });
  }

  function stars(n, cls) {
    var out = '';
    for (var i = 1; i <= 5; i++) out += '<span' + (i <= n ? ' class="on"' : '') + '>★</span>';
    return '<span class="stars ' + (cls || '') + '" role="img" aria-label="' + n + ' out of 5">' + out + '</span>';
  }
  function ago(d) {
    var day = 86400000, diff = Date.now() - d.getTime();
    if (diff < 2 * day) return 'yesterday';
    if (diff < 30 * day) return Math.round(diff / day) + ' days ago';
    if (diff < 60 * day) return 'last month';
    if (diff < 365 * day) return Math.round(diff / (30 * day)) + ' months ago';
    return 'over a year ago';
  }

  function avatar(p) {
    return '<span class="avatar" aria-hidden="true" style="--h:' + p.hue + '">' + esc(p.initials) + '</span>';
  }

  function reviewHTML(uid, ctx) {
    var set = reviewSet(uid, ctx);
    var head =
      '<div class="rev-sum">' +
      '<div class="rev-score"><b>' + set.average.toFixed(1) + '</b>' + stars(Math.round(set.average)) +
      '<span class="rev-count">' + set.total + ' reviews</span></div>' +
      '<ul class="rev-bars">' + set.breakdown.map(function (b) {
        return '<li>' + b.stars + '<i><b style="width:' +
          (set.total ? Math.min(100, b.n / set.total * 100) : 0) + '%"></b></i><span>' + b.n + '</span></li>';
      }).join('') + '</ul>' +
      '<p class="rev-cta"><button type="button" class="btn btn-signal" data-review-add>Log a dive here</button></p>' +
      '</div>';

    var list = '<ul class="rev-list">' + set.list.map(function (v) {
      return '<li class="rev">' + avatar(v.p) +
        '<div class="rev-body"><header><b>' + esc(v.p.name) + '</b>' +
        '<span class="rev-meta">' + esc(v.p.cert) + ' · ' + v.p.dives.toLocaleString('en-US') + ' dives · ' + esc(v.p.home) + '</span></header>' +
        '<div class="rev-line">' + stars(v.stars) + '<time datetime="' + v.when.toISOString().slice(0, 10) + '">' + ago(v.when) + '</time>' +
        (v.dived > 1 ? '<span class="rev-dived">dived here ' + v.dived + '×</span>' : '') + '</div>' +
        (v.note ? '<p class="rev-note">' + esc(v.note) + '</p>' : '') +
        '<p>' + esc(v.body) + '</p>' +
        (v.photo ? '<img class="rev-photo" loading="lazy" width="1200" height="800" src="' + MEDIA + esc(v.photo) + '" alt="">' : '') +
        (v.reply ? '<div class="rev-reply">' + avatar({ initials: initialsOf(v.reply.who), hue: hueOf(v.reply.who) }) +
          '<p><b>' + esc(v.reply.who) + '</b> ' + esc(v.reply.body) + '</p></div>' : '') +
        '<footer><button type="button" class="link-btn" data-helpful>Helpful' + (v.helpful ? ' · ' + v.helpful : '') + '</button>' +
        '<button type="button" class="link-btn" data-review-reply>Reply</button></footer></div></li>';
    }).join('') + '</ul>';

    return '<section class="demo" data-demo="reviews">' +
      '<div class="demo-bar"><h2 class="hub-sub">Diver reviews</h2><span class="demo-tag">Sample</span></div>' +
      notice() + head + list +
      '<p class="xlink"><button type="button" class="link-btn" data-review-more>Read all ' + set.total + ' reviews →</button></p>' +
      '</section>';
  }

  function mediaHTML(uid) {
    var r = rng(hash('media:' + uid));
    var files = shuffled(r, PHOTOS).slice(0, int(r, 3, 5));
    var withClip = r() > 0.55;
    var credit = creditLine(files.concat(withClip ? [CLIP] : []));
    return '<section class="demo" data-demo="media">' +
      '<div class="demo-bar"><h2 class="hub-sub">Photos and video</h2><span class="demo-tag">Sample</span></div>' +
      (withClip
        ? '<figure class="clip"><video controls preload="metadata" playsinline src="' + MEDIA + CLIP + '"></video>' +
          '<figcaption>' + esc(clipCredit()) + '</figcaption></figure>'
        : '') +
      '<ul class="gal">' + files.map(function (f, i) {
        return '<li class="gal-item">' +
          '<img loading="lazy" width="1200" height="1200" src="' + MEDIA + esc(f) + '" alt="Reef and marine life">' +
          '<button type="button" class="gal-open" data-gal="' + esc(f) + '" aria-label="Open photo ' + (i + 1) + '"></button></li>';
      }).join('') + '</ul>' +
      '<p class="credits">' + esc(credit) + '</p>' +
      '<p class="prov">Photographs and video come from public-domain and openly licensed sources and are\n' +
      'credited here; they are library imagery, not photographs of this site.</p>' +
      '</section>';
  }

  function clipCredit() {
    var c = credits().filter(function (x) { return x.file === CLIP; })[0];
    if (!c) return 'Openly licensed clip';
    return c.author + ' — ' + c.licence;
  }

  function notice() {
    return '<p class="demo-note">Sample content: Benthyo is in closed testing. These divers, reviews, ' +
      'ratings and media are illustrative and are not real user content.</p>';
  }

  // ------------------------------------------------------- centre reviews
  // A centre is rated on the centre — kit, briefing, boat, staff — not on the
  // seabed, so it gets its own bank of text.
  var CENTRE_BODIES = [
    function (c) { return 'Booked a two-tank morning online and everything ran to time. Kit was in good order, the briefing covered the site properly and the DM kept an eye on the two newer divers without holding the rest of us back.'; },
    function (c) { return 'Friendly, unhurried, and they actually asked what we wanted to dive instead of putting everyone on the same reef. Fills were quick and the boat had water and shade.'; },
    function (c) { return 'Rented a full set for the week and it came up well. Regs breathed fine, wetsuit was the size they said, no deposit games.'; },
    function (c) { return 'Went in for a servicing quote and ended up booking a course. Fair price, clear about what was included and what was not.'; },
    function (c) { return 'Good operation, but the afternoon boat was crowded and kit-up felt rushed. Morning trips are the better call.'; },
    function (c) { return 'Did my Advanced here over a long weekend. Patient instruction on the navigation dive and honest feedback on the deep one.'; },
    function (c) { return c.name + ' got my kit back to me faster than I expected and charged exactly what they quoted. Rare enough to be worth saying.'; },
    function (c) { return 'The guides know the local sites properly — we got two dives in weather where another shop would have cancelled.'; },
    function (c) { return 'Small shop, big on detail: they checked my logbook, matched me with buddies at my level and did not upsell anything.'; },
    function (c) { return 'Nitrox fills were available and tested in front of me, which I appreciated.'; },
    function (c) { return 'Nice people, decent kit, but the shop is a bit out of the way if you are staying in the centre of town.'; },
    function (c) { return 'Used them for a refresher after four years out of the water. No judgement, just a solid afternoon getting the rust off.'; },
  ];
  var CENTRE_REPLIES = [
    function () { return 'Thanks for diving with us — see you next season.'; },
    function (c) { return 'Noted on the afternoon boat; we are adding a second one this summer.'; },
    function () { return 'Appreciate the note about the kit, that one has been in for service since.'; },
    function () { return 'Glad the refresher worked out. Come back for the deep one.'; },
  ];

  function centreReviews(uid, ctx) {
    var r = rng(hash('centre-reviews:' + uid));
    var people = profiles(r, 6);
    var n = int(r, 3, 5);
    var list = [];
    for (var i = 0; i < n; i++) {
      var roll = r();
      var stars = roll > 0.7 ? 5 : roll > 0.3 ? 4 : roll > 0.1 ? 3 : 2;
      var days = int(r, 5, 400);
      list.push({
        p: people[i], stars: stars, when: new Date(Date.now() - days * 86400000), days: days,
        body: pick(r, CENTRE_BODIES)({ name: ctx.name || 'the shop' }),
        helpful: int(r, 0, 21),
        reply: r() > 0.5 ? { who: ctx.name || 'The centre', body: pick(r, CENTRE_REPLIES)({ name: ctx.name }) } : null,
      });
    }
    list.sort(function (a, b) { return a.days - b.days; });
    var avg = list.reduce(function (s, x) { return s + x.stars; }, 0) / list.length;
    return '<section class="demo" data-demo="reviews">' +
      '<div class="demo-bar"><h2 class="hub-sub">Diver reviews</h2><span class="demo-tag">Sample</span></div>' +
      notice() +
      '<div class="rev-sum"><div class="rev-score"><b>' + avg.toFixed(1) + '</b>' + stars(Math.round(avg)) +
      '<span>' + list.length + ' reviews shown</span></div></div>' +
      '<ul class="rev-list">' + list.map(function (v) {
        return '<li class="rev">' + avatar(v.p) + '<div class="rev-body"><header><b>' + esc(v.p.name) + '</b>' +
          '<span class="rev-meta">' + esc(v.p.cert) + ' · ' + v.p.dives.toLocaleString('en-US') + ' dives · ' + esc(v.p.home) + '</span></header>' +
          '<div class="rev-line">' + stars(v.stars) + '<time datetime="' + v.when.toISOString().slice(0, 10) + '">' + ago(v.when) + '</time></div>' +
          '<p>' + esc(v.body) + '</p>' +
          (v.reply ? '<div class="rev-reply">' + avatar({ initials: initialsOf(v.reply.who), hue: hueOf(v.reply.who) }) +
            '<p><b>' + esc(v.reply.who) + '</b> ' + esc(v.reply.body) + '</p></div>' : '') +
          '<footer><button type="button" class="link-btn" data-helpful>Helpful' + (v.helpful ? ' · ' + v.helpful : '') + '</button></footer>' +
          '</div></li>';
      }).join('') + '</ul>' +
      '<p class="xlink"><button type="button" class="link-btn" data-review-more>Read all reviews →</button></p>' +
      '</section>';
  }

  // Centre extras — hours and what the shop actually sells. Same sample basis.
  var SERVICES = ['Try dives', 'PADI courses', 'SSI courses', 'Equipment servicing', 'Air fills',
    'Nitrox', 'Guided dives', 'Rental kit', 'Boat charters', 'Liveaboard trips', 'Shop'];
  var HOURS = [
    ['Mon–Fri', '09:00 – 18:00'], ['Sat', '08:00 – 17:00'], ['Sun', '08:00 – 13:00'],
    ['Summer', '07:30 – 19:00'],
  ];
  function centreExtras(uid) {
    var r = rng(hash('centre:' + uid));
    var open = int(r, 1996, 2023);
    var svc = shuffled(r, SERVICES).slice(0, int(r, 3, 6));
    return '<section class="demo" data-demo="centre">' +
      '<div class="demo-bar"><h2 class="hub-sub">Opening hours and services</h2><span class="demo-tag">Sample</span></div>' +
      notice() +
      '<div class="two-col"><section><dl class="facts">' +
      HOURS.map(function (h) { return '<dt>' + h[0] + '</dt><dd>' + h[1] + '</dd>'; }).join('') +
      '<dt>Opened</dt><dd>' + open + '</dd>' +
      '<dt>Languages</dt><dd>' + esc(['English', 'German', 'Italian', 'French', 'Spanish'].slice(0, int(r, 1, 3)).join(', ')) + '</dd>' +
      '</dl><p class="prov">Opening hours are sample data. A centre can claim its own listing and correct them.</p>' +
      '</section><aside><h3 class="hub-sub">What they run</h3><div class="chips">' +
      svc.map(function (s) { return '<span class="chip static">' + esc(s) + '</span>'; }).join('') +
      '</div></aside></div></section>';
  }

  // Country hub: the row of well-reviewed sites, the way a catalogue fronts a
  // country.
  function favouritesHTML(countrySlug, rows) {
    var r = rng(hash('fav:' + countrySlug));
    var withMeta = shuffled(r, rows).slice(0, 8).map(function (row) {
      var rr = rng(hash(row[12] || row[3]));
      return { row: row, avg: Math.round((3.8 + rr() * 1.1) * 10) / 10, n: int(rr, 11, 320) };
    }).sort(function (a, b) { return b.avg - a.avg || b.n - a.n; }).slice(0, 6);
    if (!withMeta.length) return '';
    return '<section class="demo fav" data-demo="favourites">' +
      '<div class="demo-bar"><h2 class="hub-sub">Divers&#39; favourites this month</h2><span class="demo-tag">Sample</span></div>' +
      notice() +
      '<ul class="fav-list">' + withMeta.map(function (f) {
        return '<li><a href="' + esc(sitePathFor(f.row)) + '"><span class="fav-body"><b>' + esc(f.row[2]) + '</b>' +
          '<em>' + esc([f.row[5], typeLabel(f.row[6])].filter(Boolean).join(' · ')) + '</em></span>' +
          '<span class="fav-score"><b>' + f.avg.toFixed(1) + '</b>' + stars(Math.round(f.avg)) +
          '<i>' + f.n + ' reviews</i></span></a></li>';
      }).join('') + '</ul></section>';
  }

  // ------------------------------------------------------- species sightings
  // Divers' own words about seeing the species. No site is named: the snapshot
  // has no per-species sightings to draw on, and inventing a location would be
  // a claim about a real place.
  var LIFE_QUOTES = [
    'Sat off the reef edge and let me get close for a good minute. Best find of the trip.',
    'Common enough if you look in the right place — under the ledges and in the shade.',
    'Three on one dive. The guide said that is unusual for the time of year.',
    'Small, fast, and gone before I got the camera up. Next time.',
    'Lovely in the torch light. Easy to miss against the rock until it moves.',
    'Not the rarest thing on the reef, but always a good one to find.',
    'Second one this week, both on the same wall, both at about 20 m.',
    'Spent half the dive looking for it and it was under the boat the whole time.',
  ];
  function lifeList(uid, scientific) {
    var r = rng(hash('life:' + uid));
    var n = int(r, 12, 420);
    var people = profiles(r, 5);
    var quotes = shuffled(r, LIFE_QUOTES).slice(0, 2);
    return '<section class="demo" data-demo="sightings">' +
      '<div class="demo-bar"><h2 class="hub-sub">On divers&#39; life lists</h2><span class="demo-tag">Sample</span></div>' +
      notice() +
      '<div class="life-top">' +
      '<ul class="avatar-stack">' + people.map(function (p) {
        return '<li>' + avatar(p) + '</li>';
      }).join('') + '</ul>' +
      '<p><b>' + n.toLocaleString('en-US') + ' divers</b> have ' + esc(scientific) +
      ' on their life list. <button type="button" class="link-btn" data-review-add>Add it to mine</button></p>' +
      '</div>' +
      '<ul class="life-quotes">' + quotes.map(function (q, i) {
        var p = people[i];
        return '<li><p>' + esc(q) + '</p><span>' + esc(p.name) + ' · ' + esc(p.cert) + ' · ' + esc(p.home) + '</span></li>';
      }).join('') + '</ul></section>';
  }

  // ------------------------------------------------------------------ lightbox

  function lightbox() {
    var box = document.createElement('div');
    box.className = 'gal-box';
    box.hidden = true;
    box.innerHTML = '<button type="button" class="gal-x" aria-label="Close">×</button>' +
      '<figure><img alt=""><figcaption></figcaption></figure>';
    document.body.appendChild(box);
    box.addEventListener('click', function (e) {
      if (e.target === box || e.target.closest('.gal-x')) { box.hidden = true; }
    });
    document.addEventListener('keydown', function (e) { if (e.key === 'Escape') box.hidden = true; });
    return box;
  }

  function wire() {
    var box = null;
    document.addEventListener('click', function (e) {
      var open = e.target.closest('[data-gal]');
      if (open) {
        if (!box) box = lightbox();
        var img = box.querySelector('img');
        img.src = MEDIA + open.dataset.gal;
        var c = credits().filter(function (x) { return x.file === open.dataset.gal; })[0];
        box.querySelector('figcaption').textContent = c ? c.author + ' — ' + c.licence : '';
        box.hidden = false;
        return;
      }
      // The interactions the real app would own; here they say so and stop.
      var b = e.target.closest('[data-review-add],[data-helpful],[data-review-reply],[data-review-more]');
      if (b) {
        b.disabled = true;
        b.setAttribute('aria-disabled', 'true');
        var was = b.textContent;
        b.textContent = 'Sample — logging opens with the app';
        setTimeout(function () { b.textContent = was; b.disabled = false; b.removeAttribute('aria-disabled'); }, 2200);
      }
    });
  }

  // The catalogue pages build links for rows; keep the shapes in one place.
  function sitePathFor(row) { return '/dive-sites/' + String(row[4] || 'XX').toLowerCase() + '/' + row[12] + '-' + row[3]; }
  function typeLabel(t) { return t ? String(t).replace(/_/g, ' ') : 'dive site'; }

  window.BenthyoDemo = {
    off: OFF,
    notice: notice,
    reviews: reviewHTML,
    centreReviews: centreReviews,
    lifeList: lifeList,
    ready: ready,
    media: mediaHTML,
    centre: centreExtras,
    favourites: favouritesHTML,
    credits: credits,
  };
  if (!OFF) {
    if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', wire);
    else wire();
  }
})();
