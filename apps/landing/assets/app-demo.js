/* ------------------------------------------------------------------------
   The app, in the hero phone.

   This is a working preview of Benthyo, not a picture of it. It renders inside
   the same device frame the page already used, and opens on the chart: all
   {{records}} catalogue records, clustered, with a list of what is inside a cluster
   and a record screen for every point.

   The preview is read-only on purpose. Logging a dive, reporting a sighting,
   writing a review and saving a site all end on a sheet that says where those
   live: in the app, with a way to get it. The seeded logbook is sample data and
   says so on the Profile screen.

   Data is the same snapshot as /explore (assets/explore/sites.json) plus a
   small species slice. Leaflet and the basemap factory load with the chart,
   since the chart is the opening screen. Site facts carry their own source;
   nothing is presented as Benthyo's own survey.
   ------------------------------------------------------------------------ */
(function () {
  'use strict';

  var win = document.getElementById('app-demo');
  if (!win) return;

  // --------------------------------------------------------------- constants
  var USTICA = [38.71, 13.18, 'Ustica Secca della Colobbara', 'ustica-secca-colobbara',
    'IT', 'Sicily', 'reef', 5, 45, 'dive_site', 1, '', '93f40853c36f'];
  var USTICA_PHOTO = '/assets/site-ustica.jpg';
  var PHOTOS = ['u01.jpg', 'u02.jpg', 'u03.jpg', 'u04.jpg', 'u05.jpg', 'u06.jpg',
    'u07.png', 'u08.png', 'u09.jpg', 'u10.jpg', 'u11.png', 'u12.png'];
  var TYPES = ['reef', 'wall', 'wreck', 'cave'];
  var DATA = '/assets/explore/';

  // Sample dives, so the logbook has a life before the visitor logs one.
  // Real sites from the catalogue, dated and given plausible numbers.
  var SEED_LOGS = [
    { id: 'seed-1', uid: '93f40853c36f', name: 'Ustica Secca della Colobbara', place: 'Sicily · Italy',
      date: '2026-10-27', depth: 38.4, time: 52, buddy: 'Giulia Ferraro', notes: 'Gorgonian wall on the north point. Mild current.' },
    { id: 'seed-2', uid: '00792f440180', name: 'Relitto Rigoletto', place: 'Messina · Italy',
      date: '2026-10-26', depth: 31.2, time: 41, buddy: 'Marco Rinaldi', notes: 'Wreck lying on sand, slight current on the ascent.' },
    { id: 'seed-3', uid: '007a80da39bf', name: 'Grotta Cattedrale', place: 'Trapani · Italy',
      date: '2026-10-25', depth: 24.1, time: 47, buddy: 'Giulia Ferraro', notes: 'Light in the cave mouth early morning.' },
    { id: 'seed-4', uid: '93f40853c36f', name: 'Ustica Secca della Colobbara', place: 'Sicily · Italy',
      date: '2026-10-24', depth: 33.6, time: 55, buddy: 'Marco Rinaldi', notes: 'Second dive on the same wall, shallower.' }
  ];

  var SEED_SIGHTINGS = [
    { sci: 'Epinephelus marginatus', site: 'Ustica Secca della Colobbara', date: '2026-10-27', count: 2 },
    { sci: 'Anthias anthias', site: 'Ustica Secca della Colobbara', date: '2026-10-27', count: 12 },
    { sci: 'Eunicella singularis', site: 'Grotta Cattedrale', date: '2026-10-25', count: 1 }
  ];

  // ------------------------------------------------------------------- state
  var state = {
    tab: 'explore',
    nav: 'explore',
    site: USTICA,
    sites: null,
    sitesPromise: null,
    species: null,
    logs: SEED_LOGS.slice(),
    sightings: SEED_SIGHTINGS,
    map: null,
    layer: null,
    rows: null,
    view: null,
    filter: 'all',
    query: ''
  };

  // ------------------------------------------------------------------ helpers
  function esc(v) {
    return String(v == null ? '' : v)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }
  function hash(s) {
    var h = 2166136261;
    for (var i = 0; i < String(s).length; i++) { h ^= String(s).charCodeAt(i); h = Math.imul(h, 16777619); }
    return h >>> 0;
  }
  function num(n) { return typeof n === 'number' ? n.toLocaleString('en-US') : '—'; }
  function countryName(code) {
    if (!code || code === 'XX') return 'International waters';
    try { return new Intl.DisplayNames(['en'], { type: 'region' }).of(code) || code; }
    catch (e) { return code; }
  }
  function typeLabel(t) {
    if (!t || t === 'other') return 'Dive site';
    return String(t).replace(/_/g, ' ').replace(/^\w/, function (c) { return c.toUpperCase(); });
  }
  function sitePath(row) {
    return '/dive-sites/' + String(row[4] || 'xx').toLowerCase() + '/' + row[12] + '-' + row[3];
  }
  function depthRange(a, b) {
    if (a == null && b == null) return 'Depth not stated';
    return (a == null ? 0 : a) + '–' + (b == null ? '?' : b) + ' m';
  }
  function shortDate(iso) {
    var d = new Date(iso + 'T12:00:00');
    if (isNaN(d)) return iso || '';
    return d.toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' });
  }
  function sitePhoto(row) {
    if (row && row[12] === USTICA[12]) return USTICA_PHOTO;
    return '/assets/demo/' + PHOTOS[hash(row && row[12] || 'x') % PHOTOS.length];
  }
  function photoForLog(l) { return sitePhoto(findRow(l.uid)); }
  function findRow(uid) {
    if (!state.sites) return USTICA;
    for (var i = 0; i < state.sites.length; i++) if (state.sites[i][12] === uid) return state.sites[i];
    return USTICA;
  }
  function kindOf(row) { return row[9] === 'wreck_registry' ? 'wreck_registry' : 'dive_site'; }
  // Two rows arrived from an open import with a placeholder instead of a name.
  function usable(row) {
    var n = (row[2] || '').trim();
    return n.length > 1 && n.toLowerCase() !== 'inland';
  }

  // ------------------------------------------------------------------ storage

  // -------------------------------------------------------------------- icons
  var ICON = {
    back: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M15 18l-6-6 6-6"/></svg>',
    flag: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M6 21V4h6l1 2h5v8h-5l-1-2H6"/></svg>',
    depth: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3v14m0 0l-4-4m4 4l4-4M5 21h14"/></svg>',
    type: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="8"/><path d="M4 12h16M12 4c3 3 3 13 0 16M12 4c-3 3-3 13 0 16"/></svg>',
    source: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7h9l3 3h4v9H4z"/><path d="M4 7V5h6"/></svg>',
    verified: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3l2.4 1.8 3-.2 1 2.8 2.4 1.8-1 2.8 1 2.8-2.4 1.8-1 2.8-3-.2L12 21l-2.4-1.8-3 .2-1-2.8L3.2 14.8l1-2.8-1-2.8 2.4-1.8 1-2.8 3 .2z"/><path d="M9 12l2 2 4-4"/></svg>',
    plus: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M12 5v14M5 12h14"/></svg>',
    eye: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M2 12s3.5-6 10-6 10 6 10 6-3.5 6-10 6S2 12 2 12z"/><circle cx="12" cy="12" r="2.6"/></svg>',
    pen: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 20h4l10-10-4-4L4 16z"/><path d="M13 5l4 4"/></svg>',
    search: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="11" cy="11" r="6.5"/><path d="M16 16l4 4"/></svg>',
    filter: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round"><path d="M4 7h16M7 12h10M10 17h4"/></svg>',
    locate: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.9" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="3.2"/><path d="M12 2v3M12 19v3M2 12h3M19 12h3"/></svg>',
    chart: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="12" r="8.4"/><path d="M15.5 8.5l-2 5-5 2 2-5z"/></svg>',
    book: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M5 4h11a2 2 0 012 2v14H7a2 2 0 01-2-2z"/><path d="M5 18h13M8 4v14"/></svg>',
    camera: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 8h3l1.6-2h6.8L17 8h3v11H4z"/><circle cx="12" cy="13" r="3.2"/></svg>',
    flask: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M9 3h6M10 3v6l-5 9a2 2 0 002 3h10a2 2 0 002-3l-5-9V3"/><path d="M7.5 15h9"/></svg>',
    person: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><circle cx="12" cy="8" r="3.6"/><path d="M5 21c0-4 3.2-6.5 7-6.5S19 17 19 21"/></svg>',
    chev: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M9 6l6 6-6 6"/></svg>',
    shield: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M12 3l7 3v6c0 4.5-3 7.5-7 9-4-1.5-7-4.5-7-9V6z"/></svg>',
    doc: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M6 3h8l4 4v14H6z"/><path d="M14 3v4h4M9 12h6M9 16h6"/></svg>',
    ruler: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M3 15L15 3l6 6L9 21z"/><path d="M8 10l2 2M11 7l2 2M5 13l2 2"/></svg>',
    trash: '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M4 7h16M9 7V4h6v3M6 7l1 14h10l1-14M10 11v6M14 11v6"/></svg>'
  };

  // ------------------------------------------------------------------- shell
  var TABS = [
    ['explore', 'Explore', ICON.chart],
    ['dives', 'My Dives', ICON.book],
    ['sightings', 'Sightings', ICON.camera],
    ['species', 'Species', ICON.flask],
    ['profile', 'Profile', ICON.person]
  ];

  function nav() {
    return '<nav class="app-nav" aria-label="App sections">' + TABS.map(function (t) {
      var on = state.nav === t[0] && state.tab !== 'record';
      return '<button type="button" data-tab="' + t[0] + '"' +
        (on ? ' aria-current="page"' : '') + '>' + t[2] +
        '<span>' + t[1] + '</span></button>';
    }).join('') + '</nav>';
  }

  function render() {
    if (state.map) { state.map.remove(); state.map = null; state.layer = null; }
    var view = '';
    switch (state.tab) {
      case 'explore': view = exploreScreen(); break;
      case 'dives': view = divesScreen(); break;
      case 'sightings': view = sightingsScreen(); break;
      case 'species': view = speciesScreen(); break;
      case 'profile': view = profileScreen(); break;
      default: view = recordScreen(); break;
    }
    win.innerHTML = '<div class="app">' + view + nav() +
      '<div class="scrim" data-act="close-sheet"></div>' +
      '<div class="sheet" id="app-sheet" hidden></div>' +
      '<div class="toast" id="app-toast" role="status" aria-live="polite"></div>' +
      '</div>';
    bindMap();
  }

  // ------------------------------------------------------------------ record
  function recordScreen() {
    var s = state.site;
    var verified = s[10] === 1;
    var src = s[11] ? String(s[11]).replace(/_/g, ' ') : '';
    var place = [s[5], countryName(s[4])].filter(Boolean).join(' · ');
    return '<div class="view">' +
      '<header class="scr-top">' +
        '<button class="ib" type="button" data-act="back" aria-label="Back">' + ICON.back + '</button>' +
        '<b>' + (kindOf(s) === 'wreck_registry' ? 'Registry wreck' : 'Dive Site') + '</b>' +
        '<button class="ib" type="button" data-act="save" aria-label="Save this site">' + ICON.flag + '</button>' +
      '</header>' +
      '<div class="rec-hero">' +
        '<img src="' + sitePhoto(s) + '" alt="Reef at ' + esc(s[2]) + '" />' +
        '<div class="rec-foot">' +
          '<div class="rec-tags">' +
            '<span>' + esc(levelName(s[8])) + '</span>' +
            '<span>' + esc(typeLabel(s[6])) + '</span>' +
            (verified ? '<span class="v">' + ICON.verified + 'Verified</span>' : '') +
          '</div>' +
          '<div class="rec-name"><b class="h">' + esc(s[2]) + '</b><p>' + esc(place) + '</p></div>' +
        '</div>' +
      '</div>' +
      '<div class="rec-body">' +
        '<div class="rec-stat">' + ICON.depth + '<span>' + esc(depthRange(s[7], s[8])) + ' depth</span></div>' +
        '<div class="rec-stat">' + ICON.type + '<span>' + esc(typeLabel(s[6])) + '</span><small>' + esc(countryName(s[4])) + '</small></div>' +
        '<div class="rec-stat">' + ICON.source + '<span>' + (src ? 'Source: ' + esc(src) : 'Curated record') + '</span></div>' +
        '<p class="rec-note">Depth and type come from the source record. Not surveyed by Benthyo. ' +
          '<a href="' + esc(sitePath(s)) + '">Open the full record</a>.</p>' +
        '<p class="rec-note">Read-only preview. Logging, sightings and reviews happen in the app.</p>' +
        '<button class="ab ab-primary" type="button" data-act="log">' + ICON.plus + 'Log a dive</button>' +
        '<button class="ab" type="button" data-act="sighting">' + ICON.eye + 'Report sighting</button>' +
        '<button class="ab" type="button" data-act="review">' + ICON.pen + 'Write a review</button>' +
        '<div class="rec-card">' +
          '<h3>Divers who logged here</h3><p>Opt-in only · sample profiles</p>' +
          '<div class="rec-diver"><span class="mono">G</span><div><b>Giulia Ferraro</b><small>@benthyo_demo · AOW</small></div><span class="when">27 Oct</span></div>' +
          '<div class="rec-diver"><span class="mono">M</span><div><b>Marco Rinaldi</b><small>@marco_r · Rescue</small></div><span class="when">24 Oct</span></div>' +
        '</div>' +
      '</div></div>';
  }
  function levelName(max) {
    if (max == null) return 'Dive site';
    if (max <= 18) return 'Beginner';
    if (max <= 30) return 'Intermediate';
    return 'Advanced';
  }

  // ----------------------------------------------------------------- explore
  function exploreScreen() {
    return '<div class="scr-explore">' +
      '<div class="ex-map" id="ex-map"></div>' +
      '<div class="ex-top">' +
        '<label class="ex-search">' + ICON.search +
          '<input id="ex-q" type="search" placeholder="Search a site or a country" autocomplete="off" />' +
        '</label>' +
        '<button class="ex-filter" type="button" data-act="filters" aria-label="Filters">' + ICON.filter + '</button>' +
      '</div>' +
      '<div class="ex-chips" id="ex-chips" role="group" aria-label="Site type">' + chips()[0] + '</div>' +
      '<div class="ex-results" id="ex-results" hidden></div>' +
      '<div class="ex-side">' +
        '<button type="button" data-zoom="in" aria-label="Zoom in">+</button>' +
        '<button type="button" data-zoom="out" aria-label="Zoom out">−</button>' +
        '<button type="button" data-act="locate" aria-label="Show my location">' + ICON.locate + '</button>' +
      '</div>' +
      '<div class="ex-hint" id="ex-hint">Loading the chart…</div>' +
      '</div>';
  }

  function chips() {
    var rows = state.sites || [];
    var counts = { all: rows.length };
    TYPES.forEach(function (t) { counts[t] = 0; });
    rows.forEach(function (r) { if (counts[r[6]] != null) counts[r[6]]++; });
    var html = [['all', 'All']].concat(TYPES.map(function (t) { return [t, typeLabel(t)]; }))
      .map(function (pair) {
        var n = counts[pair[0]];
        var label = pair[0] === 'all' ? (n ? 'All ' + num(n) : 'All') : pair[1] + (n ? ' ' + num(n) : '');
        return '<button type="button" data-type="' + pair[0] + '"' +
          (state.filter === pair[0] ? ' class="on"' : '') + ' aria-pressed="' + (state.filter === pair[0]) + '">' +
          esc(label) + '</button>';
      }).join('');
    return [html];
  }

  function bindMap() {
    if (state.tab !== 'explore') return;
    var node = win.querySelector('#ex-map');
    if (!node) return;
    initExplore(node);
  }

  var libsLoading = null;
  function ensureMapLibs() {
    if (libsLoading) return libsLoading;
    libsLoading = new Promise(function (res, rej) {
      function css(href) {
        if (document.querySelector('link[data-appdemo="' + href + '"]')) return;
        var l = document.createElement('link');
        l.rel = 'stylesheet'; l.href = href; l.setAttribute('data-appdemo', href);
        document.head.appendChild(l);
      }
      function js(src) {
        if (document.querySelector('script[data-appdemo="' + src + '"]')) return Promise.resolve();
        return new Promise(function (ok, no) {
          var s = document.createElement('script');
          s.src = src; s.setAttribute('data-appdemo', src);
          s.onload = ok; s.onerror = function () { no(new Error(src)); };
          document.head.appendChild(s);
        });
      }
      css('https://unpkg.com/leaflet@1.9.4/dist/leaflet.css');
      js('https://unpkg.com/leaflet@1.9.4/dist/leaflet.js')
        .then(function () { return window.BenthyoMap ? null : js('/assets/catalog.js'); })
        .then(res, function (e) { libsLoading = null; rej(e); });
    });
    return libsLoading;
  }

  function fetchJson(name) {
    return fetch(DATA + name).then(function (r) {
      if (!r.ok) throw new Error(name + ': HTTP ' + r.status);
      return r.json();
    });
  }

  function initExplore(node) {
    var hint = win.querySelector('#ex-hint');
    Promise.all([ensureMapLibs(), loadSites()])
      .then(function (ready) {
        var rows = ready[1];
        if (!node.isConnected || state.tab !== 'explore') return;
        state.rows = rows;
        var map = window.BenthyoMap.makeMap(node, state.view ? state.view.z : 2, 'ocean');
        state.map = map;
        if (state.view) map.setView(state.view.c, state.view.z);
        if (window.innerWidth > 900) map.scrollWheelZoom.disable();
        state.layer = L.layerGroup().addTo(map);
        map.on('moveend', function () {
          state.view = { c: map.getCenter(), z: map.getZoom() };
          draw();
        });
        map.on('click', function () { results(false); });
        (win.querySelector('#ex-chips')).innerHTML = chips()[0];
        if (hint) hint.remove();
        draw();
        var q = win.querySelector('#ex-q');
        if (q) q.addEventListener('input', function () { search(q.value); });
      })
      .catch(function (e) {
        console.error('app demo map:', e);
        if (hint) hint.textContent = 'The chart could not load. Check the connection and try again.';
      });
  }

  // The whole catalogue, once. The chart is the opening screen, so this is the
  // first thing the phone asks for.
  function loadSites() {
    if (state.sites) return Promise.resolve(state.sites);
    if (!state.sitesPromise) {
      state.sitesPromise = fetchJson('sites-demo.json').then(function (rows) {
        state.sites = rows.filter(usable);
        return state.sites;
      });
    }
    return state.sitesPromise;
  }

  function filterType(type) {
    state.filter = type;
    var rows = state.sites || [];
    state.rows = type === 'all' ? rows : rows.filter(function (r) { return r[6] === type; });
    var chipsEl = win.querySelector('#ex-chips');
    if (chipsEl) chipsEl.innerHTML = chips()[0];
    results(false);
    draw();
    // A filter that only changes what is off screen looks like nothing happened.
    if (!state.map || !state.rows.length) return;
    try {
      state.map.fitBounds(state.rows.map(function (r) { return [r[0], r[1]]; }),
        { padding: [18, 18], maxZoom: type === 'all' ? 3 : 6 });
    } catch (e) { /* one point: leave the view alone */ }
  }

  // Buckets in degrees that shrink as the map zooms, so a bubble splits into
  // single sites on the way in. Counts are exact, the bubbles are a few dozen
  // divIcons instead of 50,000 Leaflet layers, and a bubble small enough opens
  // its records as a list rather than making the visitor zoom four more times.
  function draw() {
    var map = state.map, layer = state.layer, rows = state.rows;
    if (!map || !layer || !rows) return;
    var z = map.getZoom();
    var box = map.getBounds().pad(0.2);
    var cell = 61.875 / Math.pow(2, z);
    var out;
    for (var pass = 0; pass < 7; pass++) {
      out = bucketize(rows, box, cell);
      if (out.list.length <= 60) break;
      cell *= 2;
    }
    layer.clearLayers();
    var avoid = chrome(map);
    out.list.forEach(function (c) {
      // The chrome is opaque and the map is clipped by the phone: a bubble under
      // the search field is invisible, and one straddling the edge loses its
      // number. Place bubbles only where they can be read.
      if (offscreen(avoid, map.latLngToContainerPoint([c.lat / c.n, c.lng / c.n]))) return;
      if (c.n === 1) {
        var row = c.rows[0];
        var m = window.BenthyoMap.marker(row, kindOf(row), null, map.__renderer);
        m.setStyle({ radius: 9, weight: 2.6 });
        m.on('click', function () { openSite(row); });
        layer.addLayer(m);
        return;
      }
      var icon = L.divIcon({
        html: '<span>' + num(c.n) + '</span>',
        className: 'cluster' + (c.n < 10 ? '' : c.n < 200 ? ' cluster-m' : ' cluster-l'),
        iconSize: null
      });
      var b = L.marker([c.lat / c.n, c.lng / c.n], { icon: icon, keyboard: false, title: num(c.n) + ' records' });
      b.on('click', function () { openBucket(c, z); });
      layer.addLayer(b);
    });
  }

  // Container points no bubble may occupy: the search row and type chips, a
  // margin at each edge, and the controls that float on top of the chart.
  function chrome(map) {
    var s = map.getSize();
    var box = map.getContainer().getBoundingClientRect();
    var k = box.width / s.x || 1;
    var rects = [
      { l: -1e4, t: -1e4, r: 1e4, b: 106 },
      { l: -1e4, t: -1e4, r: 34, b: 1e4 },
      { l: s.x - 34, t: -1e4, r: 1e4, b: 1e4 },
      { l: -1e4, t: s.y - 30, r: 1e4, b: 1e4 }
    ];
    ['.leaflet-control-attribution', '.ex-side'].forEach(function (sel) {
      var el = win.querySelector(sel);
      if (!el) return;
      var r = el.getBoundingClientRect();
      if (!r.width) return;
      rects.push({
        l: (r.left - box.left) / k - 33, t: (r.top - box.top) / k - 33,
        r: (r.right - box.left) / k + 33, b: (r.bottom - box.top) / k + 33
      });
    });
    return rects;
  }

  function offscreen(rects, p) {
    for (var i = 0; i < rects.length; i++) {
      var r = rects[i];
      if (p.x > r.l && p.x < r.r && p.y > r.t && p.y < r.b) return true;
    }
    return false;
  }

  function bucketize(rows, box, cell) {
    var cells = {}, list = [];
    for (var i = 0; i < rows.length; i++) {
      var r = rows[i], lat = r[0], lng = r[1];
      if (!box.contains([lat, lng])) continue;
      var k = Math.floor((lng + 180) / cell) + ':' + Math.floor((90 - lat) / cell);
      var c = cells[k];
      if (!c) {
        c = cells[k] = { n: 0, lat: 0, lng: 0, rows: [], minLat: lat, maxLat: lat, minLng: lng, maxLng: lng };
        list.push(c);
      }
      c.n++;
      c.lat += lat; c.lng += lng;
      if (lat < c.minLat) c.minLat = lat;
      if (lat > c.maxLat) c.maxLat = lat;
      if (lng < c.minLng) c.minLng = lng;
      if (lng > c.maxLng) c.maxLng = lng;
      if (c.rows.length < 60) c.rows.push(r);
    }
    return { list: list };
  }

  function openBucket(c, z) {
    results(false);
    // Past zoom 13 a bubble that still holds more than 40 is a stack of records
    // on the same coordinates; list them instead of zooming further.
    if (c.n <= 40 || z >= 13) { openList(c.rows, c.n); return; }
    state.map.fitBounds([[c.minLat, c.minLng], [c.maxLat, c.maxLng]],
      { padding: [24, 24], maxZoom: Math.min(17, z + 4) });
  }

  function openList(rows, total) {
    openSheet('<h2>' + (total === 1 ? '1 record here' : num(total) + ' records here') + '</h2>' +
      '<p class="sub">' + (total > rows.length ? 'The nearest ' + rows.length + ' of ' + num(total) : 'Tap one to open it') + '</p>' +
      '<div class="list">' + rows.map(function (r) {
        return '<button class="row-card" type="button" data-site="' + esc(r[12]) + '">' +
          '<span class="mono">' + esc((r[2] || '?').charAt(0)) + '</span>' +
          '<div><b>' + esc(r[2]) + '</b><small>' + esc([countryName(r[4]), typeLabel(r[6])].filter(Boolean).join(' · ')) + '</small></div>' +
          '<div class="tail"><b>' + esc(r[8] == null ? '—' : r[8] + ' m') + '</b><small>' +
            esc(kindOf(r) === 'wreck_registry' ? 'Wreck' : 'Site') + '</small></div>' +
          '</button>';
      }).join('') + '</div>');
  }

  var searchTimer = null;
  function search(q) {
    state.query = q.trim();
    clearTimeout(searchTimer);
    searchTimer = setTimeout(function () { results(true); }, 160);
  }

  // The results list the chart is missing: type a site, a region or a country
  // and the records themselves appear under the search box.
  function results(show) {
    var panel = win.querySelector('#ex-results');
    if (!panel) return;
    var q = state.query.toLowerCase();
    if (!show || q.length < 2 || !state.sites) {
      panel.hidden = true; panel.innerHTML = '';
      return;
    }
    var hits = [], total = 0;
    for (var i = 0; i < state.sites.length; i++) {
      var r = state.sites[i];
      if (state.filter !== 'all' && r[6] !== state.filter) continue;
      if ((r[2] + ' ' + (r[5] || '') + ' ' + countryName(r[4])).toLowerCase().indexOf(q) < 0) continue;
      total++;
      if (hits.length < 30) hits.push(r);
    }
    panel.innerHTML = '<p class="ex-results-meta"><span>' +
        (total ? num(total) + (total === 1 ? ' result' : ' results') : 'Nothing matches') +
        '</span><span>' + (total ? 'Tap to open' : '') + '</span></p>' +
      (total ? hits.map(function (r) {
        return '<button type="button" data-site="' + esc(r[12]) + '">' +
          '<span class="dot ' + kindOf(r) + '"></span>' +
          '<span><b>' + esc(r[2]) + '</b><small>' +
            esc([countryName(r[4]), typeLabel(r[6])].filter(Boolean).join(' · ')) + '</small></span></button>';
      }).join('') : '<p class="ex-results-empty">Try a site name, a region or a country.</p>');
    panel.hidden = false;
  }

  // -------------------------------------------------------------------- dives
  function divesScreen() {
    var logs = state.logs;
    var total = logs.reduce(function (n, l) { return n + (l.time || 0); }, 0);
    var max = logs.reduce(function (n, l) { return Math.max(n, l.depth || 0); }, 0);
    var body = logs.length ? '<div class="list">' + logs.map(function (l) {
      return '<button class="row-card" type="button" data-log="' + esc(l.id) + '">' +
        '<img class="thumb" src="' + photoForLog(l) + '" alt="" loading="lazy" />' +
        '<div><b>' + esc(l.name) + '</b><small>' + esc(shortDate(l.date)) + ' · ' + esc(l.buddy || 'Solo') + '</small></div>' +
        '<div class="tail"><b>' + l.depth + ' m</b><small>' + l.time + ' min</small></div>' +
        '</button>';
    }).join('') + '</div>' : '<div class="a-empty">' + ICON.book +
      '<b>No dives yet</b><p>Your logbook fills up in the app, from the chart or from a dive computer.</p>' +
      '<a class="ab" href="/#get-the-app" style="max-width:180px;margin:0 auto">Get the app</a></div>';
    return '<div class="view"><div class="scr-head"><b class="h">My Dives</b>' +
      '<p>' + logs.length + ' dives · ' + total + ' minutes · deepest ' + (max ? max + ' m' : '—') + '</p></div>' + body + '</div>';
  }

  // ---------------------------------------------------------------- sightings
  function sightingsScreen() {
    var list = state.sightings;
    return '<div class="view"><div class="scr-head"><b class="h">Sightings</b>' +
      '<p>' + list.length + ' logged · marine life you have seen</p></div>' +
      '<div class="list">' + list.map(function (s, i) {
        var sp = speciesByName(s.sci);
        return '<button class="row-card" type="button" data-sighting="' + i + '">' +
          (sp ? '<img class="thumb" src="' + esc(sp.img) + '" alt="" loading="lazy" />' : '<span class="mono">' + esc(s.sci.charAt(0)) + '</span>') +
          '<div><b>' + esc(commonOf(sp, s.sci)) + '</b><small>' + esc(s.site) + '</small></div>' +
          '<div class="tail"><b>×' + s.count + '</b><small>' + esc(shortDate(s.date).replace(/ \d{4}$/, '')) + '</small></div>' +
          '</button>';
      }).join('') + '</div>' +
      '<p class="prof-note" style="margin:4px 14px">Species photos are the catalogue images, credited on each record.</p></div>';
  }
  function speciesByName(sci) {
    if (!state.species) return null;
    for (var i = 0; i < state.species.length; i++) if (state.species[i].sci === sci) return state.species[i];
    return null;
  }
  function commonOf(sp, fallback) { return sp && sp.common ? sp.common : fallback; }

  // ------------------------------------------------------------------ species
  function speciesScreen() {
    return '<div class="view"><div class="scr-head"><b class="h">Species</b>' +
      '<p>{{species}} in the catalogue · a slice, photo first</p></div>' +
      '<div class="sp-search"><input id="sp-q" type="search" placeholder="Search species or common name" autocomplete="off" /></div>' +
      '<div class="a-grid" id="a-grid">' +
        '<p class="prof-note" style="grid-column:1/-1;margin:8px 2px">Loading the catalogue…</p>' +
      '</div></div>';
  }
  function fillSpecies(q) {
    var grid = win.querySelector('#a-grid');
    if (!grid) return;
    var data = state.species || [];
    q = (q || '').trim().toLowerCase();
    var rows = data.filter(function (s) {
      return !q || (s.sci + ' ' + s.common + ' ' + s.family).toLowerCase().indexOf(q) > -1;
    });
    if (!rows.length) { grid.innerHTML = '<p class="prof-note" style="grid-column:1/-1;margin:8px 2px">No species match that.</p>'; return; }
    grid.innerHTML = rows.map(function (s, i) {
      return '<button class="a-card" type="button" data-species="' + esc(s.id) + '">' +
        '<img src="' + esc(s.img) + '" alt="" loading="lazy" />' +
        '<b>' + esc(s.common || s.sci) + '</b></button>';
    }).join('');
  }

  // ------------------------------------------------------------------ profile
  function profileScreen() {
    var logs = state.logs;
    var max = logs.reduce(function (n, l) { return Math.max(n, l.depth || 0); }, 0);
    return '<div class="view">' +
      '<div class="prof-top"><span class="prof-av">D</span>' +
        '<div><b>Demo diver</b><small>Advanced Open Water · Italy</small></div></div>' +
      '<div class="prof-stats">' +
        '<div><b>' + logs.length + '</b><span>Dives</span></div>' +
        '<div><b>' + (max ? max.toFixed(0) : '—') + '</b><span>Max m</span></div>' +
        '<div><b>' + state.sightings.length + '</b><span>Species</span></div>' +
      '</div>' +
      '<div class="prof-list">' +
        '<button type="button" data-tab="dives">' + ICON.book + 'My logbook<span class="chev">' + ICON.chev + '</span></button>' +
        '<a href="/explore" target="_blank" rel="noopener">' + ICON.chart + 'Saved sites<span class="chev">' + ICON.chev + '</span></a>' +
        '<a href="/privacy" target="_blank" rel="noopener">' + ICON.shield + 'Privacy policy<span class="chev">' + ICON.chev + '</span></a>' +
        '<a href="/terms" target="_blank" rel="noopener">' + ICON.doc + 'Terms and community rules<span class="chev">' + ICON.chev + '</span></a>' +
        '<a href="/account-deletion" target="_blank" rel="noopener">' + ICON.trash + 'Delete my account<span class="chev">' + ICON.chev + '</span></a>' +
      '</div>' +
      '<p class="prof-note">Sample logbook, read-only in this preview. Logging, sightings and saved sites live in the app.</p>' +
      '</div>';
  }

  // ------------------------------------------------------------------- sheets
  function openSheet(html) {
    var app = win.querySelector('.app');
    var sheet = win.querySelector('#app-sheet');
    if (!app || !sheet) return;
    sheet.innerHTML = '<div class="sheet-grip"></div>' + html;
    sheet.hidden = false;
    requestAnimationFrame(function () { app.classList.add('sheet-open'); });
  }
  function closeSheet() {
    var app = win.querySelector('.app');
    var sheet = win.querySelector('#app-sheet');
    if (!app || !sheet) return;
    app.classList.remove('sheet-open');
    setTimeout(function () { if (sheet) { sheet.hidden = true; sheet.innerHTML = ''; } }, 260);
  }

  // Everything that writes data lives in the app, not on this page. Rather than
// fake a save, say where the feature is and leave a way to get there.
  var APP_ONLY = {
    log: ['Log this dive in the app',
      'Depth, bottom time, buddy, notes, photos and dive-computer downloads all live in the phone app.'],
    sighting: ['Report a sighting in the app',
      'A sighting joins your life list, credits you as the observer and shows other divers what is around.'],
    review: ['Write a review in the app',
      'Reviews need an account, so they stay attached to the site and to the diver who wrote them.'],
    save: ['Save sites in the app',
      'Saved sites stay on your profile, so you can plan a trip from a shortlist on the boat.']
  };
  function appOnlySheet(kind) {
    var pair = APP_ONLY[kind] || APP_ONLY.log;
    openSheet(
      '<h2>' + esc(pair[0]) + '</h2>' +
      '<p class="sub">' + esc(state.site[2]) + '</p>' +
      '<p class="kicker">' + esc(pair[1]) + '</p>' +
      '<p class="credit">Free, no ads. iPhone in review, Android in closed testing.</p>' +
      '<a class="ab ab-primary" href="/#get-the-app" style="margin-top:12px">Get the app</a>' +
      '<button class="ab" type="button" data-act="close-sheet">Keep browsing</button>'
    );
  }

  function speciesSheet(id) {
    var s = null, data = state.species || [];
    for (var i = 0; i < data.length; i++) if (data[i].id === id) { s = data[i]; break; }
    if (!s) return;
    var d = s.d && (s.d[0] != null || s.d[1] != null) ? (s.d[0] == null ? '?' : s.d[0]) + '–' + (s.d[1] == null ? '?' : s.d[1]) + ' m' : 'Not stated';
    openSheet(
      '<img class="sheet-img" src="' + esc(s.img) + '" alt="' + esc(s.common || s.sci) + '" />' +
      '<h2>' + esc(s.common || s.sci) + '</h2><p class="sub"><em>' + esc(s.sci) + '</em></p>' +
      '<p class="kicker">Family <b>' + esc(s.family || '—') + '</b></p>' +
      '<p class="kicker">Depth <b>' + esc(d) + '</b></p>' +
      (s.len ? '<p class="kicker">Typical length <b>' + esc(s.len) + ' cm</b></p>' : '') +
      '<p class="credit">' + esc(s.attr || (s.lic ? 'Catalogue image · ' + s.lic.toUpperCase() : 'Catalogue image')) + '</p>' +
      '<button class="ab" type="button" data-act="close-sheet" style="margin-top:12px">Close</button>'
    );
  }

  function diveSheet(id) {
    var l = null;
    state.logs.forEach(function (x) { if (x.id === id) l = x; });
    if (!l) return;
    openSheet(
      '<img class="sheet-img" src="' + photoForLog(l) + '" alt="" />' +
      '<h2>' + esc(l.name) + '</h2><p class="sub">' + esc(shortDate(l.date)) + ' · ' + esc(l.place || '') + '</p>' +
      '<p class="kicker">Max depth <b>' + l.depth + ' m</b> · Bottom time <b>' + l.time + ' min</b></p>' +
      '<p class="kicker">Buddy <b>' + esc(l.buddy || 'Solo') + '</b></p>' +
      (l.notes ? '<p class="kicker">' + esc(l.notes) + '</p>' : '') +
      '<button class="ab" type="button" data-act="close-sheet" style="margin-top:12px">Close</button>'
    );
  }

  // -------------------------------------------------------------------- toast
  var toastTimer = null;
  function toast(msg) {
    var el = win.querySelector('#app-toast');
    if (!el) return;
    el.textContent = msg;
    el.classList.add('on');
    clearTimeout(toastTimer);
    toastTimer = setTimeout(function () { el.classList.remove('on'); }, 2400);
  }

  // ------------------------------------------------------------------- events
  function openSite(row) {
    state.site = row;
    state.tab = 'record';
    render();
  }

  win.addEventListener('click', function (e) {
    var tab = e.target.closest('[data-tab]');
    if (tab) {
      var t = tab.getAttribute('data-tab');
      state.tab = t; state.nav = t;
      render();
      if (t === 'species' && !state.species) {
        fetchJson('species-demo.json').then(function (d) {
          state.species = d;
          fillSpecies('');
        }).catch(function (err) {
          console.error('app demo species:', err);
          var grid = win.querySelector('#a-grid');
          if (grid) grid.innerHTML = '<p class="prof-note" style="grid-column:1/-1;margin:8px 2px">The catalogue could not load.</p>';
        });
      } else if (t === 'species') {
        fillSpecies('');
      }
      return;
    }

    var chip = e.target.closest('[data-type]');
    if (chip) { filterType(chip.getAttribute('data-type')); return; }

    var zoom = e.target.closest('[data-zoom]');
    if (zoom && state.map) {
      if (zoom.getAttribute('data-zoom') === 'in') state.map.zoomIn(); else state.map.zoomOut();
      return;
    }

    var sp = e.target.closest('[data-species]');
    if (sp) {
      if (!state.species) {
        fetchJson('species-demo.json').then(function (d) { state.species = d; speciesSheet(sp.getAttribute('data-species')); });
      } else speciesSheet(sp.getAttribute('data-species'));
      return;
    }

    var sight = e.target.closest('[data-sighting]');
    if (sight) {
      var s0 = state.sightings[+sight.getAttribute('data-sighting')];
      if (!state.species) {
        fetchJson('species-demo.json').then(function (d) {
          state.species = d;
          var found = speciesByName(s0.sci);
          if (found) speciesSheet(found.id); else toast('No catalogue photo for this one');
        });
      } else {
        var found2 = speciesByName(s0.sci);
        if (found2) speciesSheet(found2.id); else toast('No catalogue photo for this one');
      }
      return;
    }

    var dl = e.target.closest('[data-log]');
    if (dl) { diveSheet(dl.getAttribute('data-log')); return; }

    var rowBtn = e.target.closest('[data-site]');
    if (rowBtn) { openSite(findRow(rowBtn.getAttribute('data-site'))); return; }

    var act = e.target.closest('[data-act]');
    if (!act) return;
    var a = act.getAttribute('data-act');
    if (a === 'back') { state.tab = state.nav || 'explore'; render(); }
    else if (a === 'log' || a === 'sighting' || a === 'review' || a === 'save') appOnlySheet(a);
    else if (a === 'close-sheet') closeSheet();
    else if (a === 'locate') locate();
    else if (a === 'filters') toast('Filters are in the full app');
  });

  win.addEventListener('input', function (e) {
    if (e.target.id === 'sp-q') fillSpecies(e.target.value);
  });

  win.addEventListener('keydown', function (e) {
    if (e.key === 'Escape') closeSheet();
  });

  function locate() {
    if (!navigator.geolocation || !state.map) { toast('Location is not available here'); return; }
    toast('Finding you…');
    navigator.geolocation.getCurrentPosition(function (pos) {
      if (!state.map) return;
      state.map.setView([pos.coords.latitude, pos.coords.longitude], 10);
      L.circleMarker([pos.coords.latitude, pos.coords.longitude], {
        radius: 7, weight: 3, color: '#ff7a55', fillColor: '#ff7a55', fillOpacity: 0.9
      }).addTo(state.map);
      toast('Centred on your position');
    }, function () { toast('No location shared'); }, { timeout: 8000 });
  }

  // The chart is a 6 MB catalogue. It is worth it once the phone is in view,
  // not while it sits a screen below the fold on a phone: start on sight.
  var started = false;
  function start() {
    if (started) return;
    started = true;
    render();
  }

  if ('IntersectionObserver' in window) {
    var boot = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (!entry.isIntersecting) return;
        boot.disconnect();
        start();
      });
    }, { rootMargin: '200px' });
    boot.observe(win);
    win.addEventListener('pointerdown', start, { once: true });
  } else {
    start();
  }
})();