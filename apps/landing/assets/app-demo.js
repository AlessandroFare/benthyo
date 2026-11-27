/* ------------------------------------------------------------------------
   The app, in the hero phone.

   This is a working slice of Benthyo, not a picture of it. It renders inside
   the same device frame the page already used: the chart (real map, real
   sites), a site record, the log form, the logbook, sightings, the species
   catalogue and the profile. Dives you log are kept in localStorage, so the
   demo keeps what you do between visits.

   Data is the same snapshot as /explore (Italy slice) plus a small species
   slice, loaded only when a screen needs it. Leaflet and the basemap factory
   are loaded on first use of the chart, so the hero stays light until someone
   actually opens the map.

   Everything here is a demo of the app's behaviour. The seeded logbook is
   sample data and says so on the Profile screen; site facts carry their own
   source. Nothing is presented as Benthyo's own survey.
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
  var LOG_KEY = 'benthyo.demo.logs.v1';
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
    tab: 'record',
    nav: 'explore',
    site: USTICA,
    sites: null,
    species: null,
    logs: loadLogs(),
    sightings: SEED_SIGHTINGS,
    map: null,
    group: null,
    rows: null,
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
    if (!state.rows) return USTICA;
    for (var i = 0; i < state.rows.length; i++) if (state.rows[i][12] === uid) return state.rows[i];
    return USTICA;
  }

  // ------------------------------------------------------------------ storage
  function loadLogs() {
    try {
      var raw = localStorage.getItem(LOG_KEY);
      if (raw) return JSON.parse(raw);
    } catch (e) { /* private mode: fall through to the seed */ }
    return SEED_LOGS.slice();
  }
  function saveLogs() {
    try { localStorage.setItem(LOG_KEY, JSON.stringify(state.logs)); } catch (e) { /* not fatal */ }
  }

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
    if (state.map) { state.map.remove(); state.map = null; state.group = null; }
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
        '<b>Dive Site</b>' +
        '<button class="ib" type="button" data-act="save" aria-label="Save this site" aria-pressed="false">' + ICON.flag + '</button>' +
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
        '<button class="ab ab-primary" type="button" data-act="log">' + ICON.plus + 'Log a dive here</button>' +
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
          '<input id="ex-q" type="search" placeholder="Search sites, places" autocomplete="off" />' +
        '</label>' +
        '<button class="ex-filter" type="button" data-act="filters" aria-label="Filters">' + ICON.filter + '</button>' +
      '</div>' +
      '<div class="ex-chips" id="ex-chips" role="group" aria-label="Site type">' + chips()[0] + '</div>' +
      '<div class="ex-side">' +
        '<button type="button" data-zoom="in" aria-label="Zoom in">+</button>' +
        '<button type="button" data-zoom="out" aria-label="Zoom out">−</button>' +
        '<button type="button" data-act="locate" aria-label="Show my location">' + ICON.locate + '</button>' +
      '</div>' +
      '<div class="ex-hint" id="ex-hint">Loading the chart…</div>' +
      '</div>';
  }

  function chips() {
    var rows = state.rows || [];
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
      css('https://unpkg.com/leaflet.markercluster@1.5.3/dist/MarkerCluster.css');
      css('https://unpkg.com/leaflet.markercluster@1.5.3/dist/MarkerCluster.Default.css');
      js('https://unpkg.com/leaflet@1.9.4/dist/leaflet.js')
        .then(function () { return js('https://unpkg.com/leaflet.markercluster@1.5.3/dist/leaflet.markercluster.js'); })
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
    ensureMapLibs()
      .then(function () { return state.sites || (state.sites = fetchJson('countries/italy.json')); })
      .then(function (rows) {
        if (!node.isConnected || state.tab !== 'explore') return;
        state.rows = rows;
        var map = window.BenthyoMap.makeMap(node, 7, 'ocean');
        state.map = map;
        map.setView([38.6, 13.9], 7);
        if (window.innerWidth > 900) map.scrollWheelZoom.disable();
        var group = L.markerClusterGroup({
          maxClusterRadius: 42, disableClusteringAtZoom: 11, spiderfyOnMaxZoom: true,
          showCoverageOnHover: false,
          iconCreateFunction: function (c) {
            var n = c.getChildCount();
            return L.divIcon({
              html: '<span>' + num(n) + '</span>',
              className: 'cluster' + (n < 10 ? '' : n < 200 ? ' cluster-m' : ' cluster-l'),
              iconSize: null
            });
          }
        });
        map.addLayer(group);
        state.group = group;
        (win.querySelector('#ex-chips')).innerHTML = chips()[0];
        if (hint) hint.remove();
        filterType('all');
        var q = win.querySelector('#ex-q');
        if (q) q.addEventListener('input', function () { search(q.value); });
      })
      .catch(function (e) {
        console.error('app demo map:', e);
        if (hint) hint.textContent = 'The chart could not load. Check the connection and try again.';
      });
  }

  function filterType(type) {
    if (!state.group) return;
    state.filter = type;
    var rows = (state.rows || []).filter(function (r) {
      return (type === 'all' || r[6] === type) && matches(r, state.query);
    });
    state.group.clearLayers();
    state.group.addLayers(rows.map(markerFor));
    var chipsEl = win.querySelector('#ex-chips');
    if (chipsEl) chipsEl.innerHTML = chips()[0];
    if (rows.length && state.map) {
      try { state.map.fitBounds(rows.map(function (r) { return [r[0], r[1]]; }), { padding: [16, 16], maxZoom: 8 }); } catch (e) { /* single point */ }
    }
  }

  function matches(row, q) {
    if (!q || q.length < 2) return true;
    var s = (row[2] + ' ' + row[5] + ' ' + row[6]).toLowerCase();
    return s.indexOf(q.toLowerCase()) > -1;
  }

  function search(q) {
    state.query = q.trim();
    if (!state.group) return;
    filterType(state.filter);
  }

  function markerFor(row) {
    var m = window.BenthyoMap.marker(row, 'dive_site', null, state.map.__renderer);
    m.on('click', function () { openSite(row); });
    return m;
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
      '<b>No dives yet</b><p>Open a site and log your first dive. Everything stays on this device.</p>' +
      '<button class="ab" type="button" style="max-width:180px;margin:0 auto" data-tab="explore">Open the chart</button></div>';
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
      '<p>7,450 in the catalogue · a slice, photo first</p></div>' +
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
      '<p class="prof-note">Sample logbook. This demo keeps its dives on this device only and nothing here is sent to a server.</p>' +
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

  function logSheet() {
    var s = state.site;
    var today = new Date().toISOString().slice(0, 10);
    openSheet(
      '<h2>Log a dive</h2><p class="sub">' + esc(s[2]) + '</p>' +
      '<form data-form="log">' +
        '<div class="af-row">' +
          '<label class="af"><span>Date</span><input type="date" name="date" value="' + today + '" required /></label>' +
          '<label class="af"><span>Max depth (m)</span><input type="number" name="depth" min="0" max="200" step="0.1" value="' + Math.min(s[8] || 30, 30) + '" required /></label>' +
        '</div>' +
        '<div class="af-row">' +
          '<label class="af"><span>Bottom time (min)</span><input type="number" name="time" min="1" max="300" value="45" required /></label>' +
          '<label class="af"><span>Buddy</span><input name="buddy" placeholder="Name" /></label>' +
        '</div>' +
        '<label class="af"><span>Notes</span><textarea name="notes" placeholder="What you saw, current, visibility"></textarea></label>' +
        '<button class="ab ab-primary" type="submit" style="margin-top:12px">Save dive</button>' +
        '<button class="ab" type="button" data-act="close-sheet">Cancel</button>' +
      '</form>'
    );
  }

  function sightingSheet() {
    openSheet(
      '<h2>Report a sighting</h2><p class="sub">' + esc(state.site[2]) + '</p>' +
      '<p class="kicker">Pick a species, add how many you saw, and it joins your life list.</p>' +
      '<div class="af-row"><label class="af"><span>Species</span><input name="species" placeholder="e.g. Dusky grouper" /></label>' +
      '<label class="af"><span>Count</span><input type="number" name="count" min="1" value="1" /></label></div>' +
      '<button class="ab ab-primary" type="button" data-act="save-sighting" style="margin-top:12px">Add sighting</button>' +
      '<button class="ab" type="button" data-act="close-sheet">Cancel</button>' +
      '<p class="credit">Photos and names come from the species catalogue; a sighting is yours.</p>'
    );
  }

  function speciesSheet(id) {
    var s = null, data = state.species || [];
    for (var i = 0; i < data.length; i++) if (data[i].id === id) { s = data[i]; break; }
    if (!s) return;
    var d = s.d && (s.d[0] != null || s.d[1] != null) ? (s.d[0] == null ? '?' : s.d[0]) + '–' + (s.d[1] == null ? '?' : s.d[1]) + ' m' : 'Depth not stated';
    openSheet(
      '<img class="sheet-img" src="' + esc(s.img) + '" alt="' + esc(s.common || s.sci) + '" />' +
      '<h2>' + esc(s.common || s.sci) + '</h2><p class="sub"><em>' + esc(s.sci) + '</em></p>' +
      '<p class="kicker">Family <b>' + esc(s.family || '—') + '</b></p>' +
      '<p class="kicker">Depth <b>' + esc(d) + '</b></p>' +
      (s.len ? '<p class="kicker">Typical length <b>' + esc(s.len) + ' cm</b></p>' : '') +
      '<p class="credit">' + esc(s.attr || 'Catalogue image') + (s.lic ? ' · ' + esc(s.lic.toUpperCase()) : '') + '</p>' +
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

    var act = e.target.closest('[data-act]');
    if (!act) return;
    var a = act.getAttribute('data-act');
    if (a === 'back') { state.tab = state.nav || 'explore'; render(); }
    else if (a === 'log') logSheet();
    else if (a === 'sighting') sightingSheet();
    else if (a === 'review') toast('Reviews open with an account in the app');
    else if (a === 'save') {
      var on = act.getAttribute('aria-pressed') === 'true';
      act.setAttribute('aria-pressed', on ? 'false' : 'true');
      toast(on ? 'Removed from saved' : 'Site saved');
    } else if (a === 'close-sheet') closeSheet();
    else if (a === 'locate') locate();
    else if (a === 'filters') toast('Filters are in the full app');
    else if (a === 'save-sighting') {
      var f = act.closest('.sheet');
      var name = (f.querySelector('[name=species]').value || '').trim();
      var count = parseInt(f.querySelector('[name=count]').value, 10) || 1;
      if (!name) { toast('Name the species first'); return; }
      state.sightings = [{ sci: name, site: state.site[2], date: new Date().toISOString().slice(0, 10), count: count }]
        .concat(state.sightings);
      closeSheet();
      state.tab = 'sightings'; state.nav = 'sightings';
      render();
      toast('Sighting added');
    }
  });

  win.addEventListener('submit', function (e) {
    var form = e.target.closest('[data-form="log"]');
    if (!form) return;
    e.preventDefault();
    var fd = new FormData(form);
    var l = {
      id: 'log-' + Date.now(),
      uid: state.site[12],
      name: state.site[2],
      place: [state.site[5], countryName(state.site[4])].filter(Boolean).join(' · '),
      date: String(fd.get('date') || new Date().toISOString().slice(0, 10)),
      depth: parseFloat(fd.get('depth')) || 0,
      time: parseInt(fd.get('time'), 10) || 0,
      buddy: String(fd.get('buddy') || '').trim(),
      notes: String(fd.get('notes') || '').trim()
    };
    state.logs = [l].concat(state.logs);
    saveLogs();
    closeSheet();
    state.tab = 'dives'; state.nav = 'dives';
    render();
    toast('Dive saved to your logbook');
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

  render();
})();