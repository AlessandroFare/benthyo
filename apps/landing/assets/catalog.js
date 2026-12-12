/* Catalogue pages — the browse-by-country view of the same snapshot the
 * explore map uses (scripts/explore-data.mjs).
 *
 * One file serves three families. The shell sets window.__catalog to say which
 * family it is; this script reads location.pathname and renders the index, a
 * country, or a record. Each route loads only the JSON it needs: the country
 * index (15 KB) for a list, one country slice (40 KB–400 KB) for a detail —
 * never all 6 MB.
 *
 * Row shapes are the same arrays the explore page uses:
 *   site     [lat, lng, name, slug, country, region, type, depthMin, depthMax, status, verified, source, uid]
 *   operator [lat, lng, name, slug, country, type, source, unclaimed, uid]
 *   species  [id, scientific, common, commonIt, commonEs, image, conservation, family,
 *             depthMin, depthMax, lengthCm, imageSource, imageAttribution, imageLicense]
 *
 * Content from the snapshot is third-party or contributed: every record shows
 * its source and none of it is presented as Benthyo's own.
 */
(function () {
  'use strict';

  var DATA = '/assets/explore/';
  var FAMILY = window.__catalog || '';
  var OCEAN = 'https://server.arcgisonline.com/ArcGIS/rest/services/Ocean/World_Ocean_Base/MapServer/tile/{z}/{y}/{x}';
  var STREET = 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}';
  // White place labels with a dark halo: they sit on the shaded ocean chart
  // instead of disappearing under the clusters.
  var LABELS = 'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places_Alternate/MapServer/tile/{z}/{y}/{x}';

  var SOURCE_LABELS = {
    wikidata: 'Wikidata (CC0)',
    scubaspot: 'ScubaSpot',
    scubaboard: 'ScubaBoard (CC BY-SA 2.0)',
    opendivemap: 'OpenDiveMap',
    overpass: 'OpenStreetMap (ODbL)',
    openstreetmap: 'OpenStreetMap (ODbL)',
    wikivoyage: 'Wikivoyage (CC BY-SA)',
    emodnet_wrecks: 'EMODnet shipwrecks (CC BY 4.0)',
    opendiving: 'OpenDiving Commons (ODbL)',
    scuba_guide: 'scuba.guide',
    divemap: 'DiveMap',
    dive_site: 'Curated by Benthyo',
    dive_map_vision: 'Dive-map scan',
    apify_google_maps: 'Google Maps',
  };

  var REGION_NAMES = (function () {
    try { return new Intl.DisplayNames(['en'], { type: 'region' }); } catch (e) { return null; }
  })();

  var app = document.getElementById('app');
  var cache = {};

  // -------------------------------------------------------------------- utils

  function load(name) {
    if (!cache[name]) {
      cache[name] = fetch(DATA + name)
        .then(function (r) {
          if (!r.ok) throw new Error(name + ': HTTP ' + r.status);
          return r.json();
        })
        .then(function (data) {
          // Rows of records carry lat/lng first; a name at [2] that is a bare
          // placeholder ("a", "inland") came from an open import and is not a
          // place. Country and species indexes fail the lat/lng test and pass
          // through untouched.
          if (!Array.isArray(data) || !Array.isArray(data[0])) return data;
          if (typeof data[0][0] !== 'number' || typeof data[0][1] !== 'number') return data;
          return data.filter(function (row) {
            var n = String(row[2] == null ? '' : row[2]).trim();
            return n.length > 1 && n.toLowerCase() !== 'inland';
          });
        });
    }
    return cache[name];
  }

  function esc(v) {
    return String(v == null ? '' : v)
      .replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;').replace(/'/g, '&#39;');
  }
  function num(n) { return typeof n === 'number' ? n.toLocaleString('en-US') : '—'; }
  function countryName(code) {
    if (!code || code === 'XX') return 'International waters';
    if (!REGION_NAMES) return code;
    try { return REGION_NAMES.of(code) || code; } catch (e) { return code; }
  }
  function sourceLabel(src) {
    return SOURCE_LABELS[src] || (src ? String(src).replace(/_/g, ' ') : 'Benthyo');
  }
  function typeLabel(t) {
    if (!t || t === 'other') return 'dive site';
    return String(t).replace(/_/g, ' ');
  }
  function depthRange(min, max) {
    if (min == null && max == null) return 'depth not stated';
    var lo = min == null ? 0 : min;
    return lo + '–' + (max == null ? '?' : max) + ' m';
  }
  function maxDepth(row) { return row[8] != null ? row[8] : row[7]; }
  function title(t) { document.title = t ? t + ' · Benthyo' : 'Benthyo'; }
  function slugify(s) {
    return String(s).toLowerCase().normalize('NFKD').replace(/[\u0300-\u036f]/g, '')
      .replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '');
  }
  function setMeta(desc) {
    var m = document.querySelector('meta[name="description"]');
    if (m) m.setAttribute('content', desc);
  }
  // The sample community layer (assets/demo.js). Absent or switched off in
  // production, so every call site stays a no-op rather than a crash.
  function demo(fn) {
    try {
      var D = window.BenthyoDemo;
      return D && !D.off ? fn(D) : '';
    } catch (e) { console.warn('demo layer:', e); return ''; }
  }
  // Document-relative link back to a site/centre record.
  function sitePath(cc, row) { return '/dive-sites/' + cc.toLowerCase() + '/' + row[12] + '-' + row[3]; }
  // The 3D relief page reads the record straight off the query string, so the
  // link works as a bookmark and as a share target.
  function reliefUrl(row, name) {
    return '/relief?lat=' + row[0] + '&lng=' + row[1] +
      '&name=' + encodeURIComponent(name) +
      '&kind=' + encodeURIComponent(typeLabel(row[6])) +
      (maxDepth(row) != null ? '&depth=' + maxDepth(row) : '');
  }
  function centrePath(row) { return '/centres/' + row[8] + '-' + row[3]; }
  // Satellite miniature for a site with no real photo (03 §4 fallback chain):
  // the same Esri World Imagery tiles the maps use, addressed by slippy-tile
  // maths from the record's own coordinates. Credit rides under each photo.
  function satelliteUrl(row) {
    var z = 12, n = Math.pow(2, z);
    var lat = Math.max(-85, Math.min(85, row[0])) * Math.PI / 180;
    var x = Math.floor((row[1] + 180) / 360 * n);
    var y = Math.floor((1 - Math.log(Math.tan(lat) + 1 / Math.cos(lat)) / Math.PI) / 2 * n);
    x = Math.max(0, Math.min(n - 1, x));
    y = Math.max(0, Math.min(n - 1, y));
    return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/' + z + '/' + y + '/' + x;
  }
  function countryPath(kind, slug) { return (kind === 'centres' ? '/centres/country/' : '/dive-sites/country/') + slug; }

  function crumb(parts) {
    return '<nav class="crumbs" aria-label="Breadcrumb">' + parts.map(function (p, i) {
      var last = i === parts.length - 1;
      var label = '<span aria-current="' + (last ? 'page' : 'false') + '">' + esc(p[0]) + '</span>';
      return (p[1] && !last ? '<a href="' + esc(p[1]) + '">' + esc(p[0]) + '</a>' : label) +
        (last ? '' : '<i aria-hidden="true">›</i>');
    }).join('') + '</nav>';
  }

  // ------------------------------------------------------------- pagination
  // The catalogue is 50k records. A page is 50 rows, with Prev/Next and a
  // page count, so every record is reachable instead of only the first slice.
  var PAGE_SIZE = 50;

  function pagerHtml(page, pages) {
    if (pages < 2) return '';
    return '<nav class="pager" aria-label="Pages">' +
      '<button type="button" class="pager-btn" data-page="prev"' + (page === 0 ? ' disabled' : '') + '>← Previous</button>' +
      '<span class="pager-count">Page ' + (page + 1) + ' of ' + pages + '</span>' +
      '<button type="button" class="pager-btn" data-page="next"' + (page >= pages - 1 ? ' disabled' : '') + '>Next →</button>' +
      '</nav>';
  }

  function mountPaged(id, rows, listFn) {
    var box = document.getElementById(id);
    if (!box) return null;
    var page = 0;
    var current = rows;
    var emptyMsg = 'Nothing here yet.';
    function paint() {
      var pages = Math.max(1, Math.ceil(current.length / PAGE_SIZE));
      if (page >= pages) page = pages - 1;
      box.innerHTML = current.length
        ? listFn(current.slice(page * PAGE_SIZE, (page + 1) * PAGE_SIZE)) + pagerHtml(page, pages)
        : '<p class="empty">' + esc(emptyMsg) + '</p>';
      var count = box.querySelector('.pager-count');
      if (count) count.setAttribute('aria-live', 'polite');
    }
    box.addEventListener('click', function (e) {
      var b = e.target.closest('[data-page]');
      if (!b || b.disabled) return;
      page += b.getAttribute('data-page') === 'next' ? 1 : -1;
      paint();
      box.scrollIntoView({ block: 'start', behavior: window.matchMedia('(prefers-reduced-motion: reduce)').matches ? 'auto' : 'smooth' });
    });
    paint();
    return {
      setRows: function (next, empty) {
        current = next;
        emptyMsg = empty || 'Nothing here yet.';
        page = 0;
        paint();
      }
    };
  }

  // Sites keep `source` at [11], operators at [6].
  function siteSource(row) { return sourceLabel(row[11]); }
  function opSource(row) { return sourceLabel(row[6]); }

  /// A claimed centre can publish a way to reach it. Each one becomes a real
  /// link: mail, dial, the site, and a map search for the address. The landing
  /// snapshot appends these at [9..12] so every existing row index holds.
  function centreContact(row) {
    var items = [];
    if (row[9]) {
      items.push('<dt>Email</dt><dd><a href="mailto:' + esc(row[9]) + '">' + esc(row[9]) + '</a></dd>');
    }
    if (row[10]) {
      var tel = String(row[10]).replace(/[^+0-9]/g, '');
      items.push('<dt>Phone</dt><dd><a href="tel:' + esc(tel) + '">' + esc(row[10]) + '</a></dd>');
    }
    if (row[11]) {
      var site = String(row[11]);
      var href = /^https?:\/\//i.test(site) ? site : 'https://' + site;
      items.push('<dt>Website</dt><dd><a href="' + esc(href) + '" target="_blank" rel="noopener">' + esc(site) + '</a></dd>');
    }
    if (row[12]) {
      var maps = 'https://www.google.com/maps/search/?api=1&query=' + encodeURIComponent(row[12]);
      items.push('<dt>Address</dt><dd><a href="' + esc(maps) + '" target="_blank" rel="noopener">' + esc(row[12]) + '</a></dd>');
    }
    return items.length
      ? '<h2 class="hub-sub">Contact</h2><dl class="facts">' + items.join('') + '</dl>'
      : '';
  }

  // --------------------------------------------------------------------- map

  function tile(map, kind) {
    if (kind === 'street') {
      // Carto's free basemaps now answer "API KEY REQUIRED", so the locator
      // view is Esri's street map, which keeps roads, parking and harbour
      // detail. It is a light map; the street pane inverts it back to the
      // page's dark ground.
      return L.tileLayer(STREET, {
        pane: 'street', maxNativeZoom: 18, maxZoom: 17,
        attribution: 'Esri, HERE, Garmin, © OpenStreetMap contributors',
      });
    }
    // The ocean chart is shaded rather than inverted: its pale land stays
    // lighter than the water, so coastlines read, and the bathy pane shifts the
    // blue toward the chart's turquoise without turning land into a hole.
    // Past zoom 9 the chart returns "map data not available", so the base
    // switches to real imagery, which is what an entry point needs anyway.
    return L.layerGroup([
      L.tileLayer(OCEAN, { pane: 'bathy', maxZoom: 9, maxNativeZoom: 9, attribution: 'Esri, GEBCO, NOAA, National Geographic' }),
      L.tileLayer('https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}', { pane: 'imagery', minZoom: 10, maxNativeZoom: 18, attribution: 'Esri, Maxar, Earthstar Geographics' }),
      L.tileLayer(LABELS, { pane: 'labels', maxNativeZoom: 19, maxZoom: 17 }),
    ]);
  }

  var KIND_COLOR = { dive_site: '#67E0D2', wreck_registry: '#FF7A55', operators: '#A8E6DD' };

  // The ocean basemap has no tiles past zoom ~12, so anything closer than a
  // country view opens on the street map instead of a blue void.
  function makeMap(node, zoom, base) {
    var z = zoom || 2;
    var start = base || (z >= 9 ? 'street' : 'ocean');
    var map = L.map(node, {
      center: [20, 10], zoom: z, worldCopyJump: true,
      minZoom: 2, maxZoom: 17, scrollWheelZoom: true,
    });
    map.attributionControl.setPrefix(false);
    map.createPane('bathy');
    map.createPane('imagery');
    map.createPane('street');
    map.createPane('labels');
    // Fat hit tolerance: a 14px dot still gets a 24px target, 44px on touch.
    var coarse = window.matchMedia && window.matchMedia('(pointer: coarse)').matches;
    map.__renderer = L.canvas({ padding: 0.4, tolerance: coarse ? 15 : 5 });
    var ocean = tile(map, 'ocean');
    var street = tile(map, 'street');
    map.__base = { ocean: ocean, street: street, current: start };
    map.__base[start].addTo(map);
    return map;
  }

  function addBaseToggle(container, map) {
    var cur = map.__base.current;
    var group = document.createElement('div');
    group.className = 'base-toggle';
    group.setAttribute('role', 'group');
    group.setAttribute('aria-label', 'Basemap');
    group.innerHTML =
      '<button type="button" data-base="ocean" aria-pressed="' + (cur === 'ocean') + '">Ocean</button>' +
      '<button type="button" data-base="street" aria-pressed="' + (cur === 'street') + '">Street</button>';
    container.appendChild(group);
    group.addEventListener('click', function (e) {
      var b = e.target.closest('button[data-base]');
      if (!b) return;
      var want = b.dataset.base;
      if (want === map.__base.current) return;
      map.removeLayer(map.__base[map.__base.current]);
      map.__base[want].addTo(map);
      map.__base.current = want;
      Array.prototype.forEach.call(group.children, function (c) {
        c.setAttribute('aria-pressed', c === b ? 'true' : 'false');
      });
    });
  }

  function marker(row, kind, popup, renderer) {
    var m = L.circleMarker([row[0], row[1]], {
      radius: 7,
      weight: 2,
      color: '#EAF6F7',
      fillColor: KIND_COLOR[kind],
      fillOpacity: 1,
      renderer: renderer,
    });
    m.bindTooltip(row[2], {
      permanent: true,
      direction: 'top',
      offset: [0, -6],
      className: 'pin-label',
      opacity: 0.92,
    });
    m.on('popupopen', function () { m.setStyle({ color: '#67E0D2', weight: 3 }); });
    m.on('popupclose', function () { m.setStyle({ color: '#EAF6F7', weight: 2 }); });
    if (popup) m.bindPopup(popup, { maxWidth: 280 });
    return m;
  }

  function cluster(rows, kind, popupFor, renderer) {
    var group = L.markerClusterGroup({
      chunkedLoading: true, chunkInterval: 120, chunkDelay: 25,
      maxClusterRadius: 54, disableClusteringAtZoom: 12,
      spiderfyOnMaxZoom: true, showCoverageOnHover: false,
      iconCreateFunction: function (c) {
        var n = c.getChildCount();
        return L.divIcon({
          html: '<span>' + num(n) + '</span>',
          className: 'cluster' + (n < 10 ? '' : n < 200 ? ' cluster-m' : ' cluster-l'),
          iconSize: null,
        });
      },
    });
    group.on('click', function (e) {
      var l = e.layer;
      if (l && l.getPopup && !l._bound) { l.bindPopup(popupFor(l._row), { maxWidth: 280 }); l._bound = true; }
      if (l && l.openPopup) l.openPopup();
    });
    var CHUNK = 3000;
    for (var i = 0; i < rows.length; i += CHUNK) {
      var slice = rows.slice(i, i + CHUNK);
      var markers = slice.map(function (r) {
        var m = marker(r, kind, null, renderer);
        m._row = r;
        return m;
      });
      group.addLayers(markers);
    }
    return group;
  }

  // ------------------------------------------------------------------ popups

  function sitePopup(row) {
    return '<div class="pop"><strong>' + esc(row[2]) + '</strong>' +
      '<span>' + esc([countryName(row[4]), row[5], typeLabel(row[6]), depthRange(row[7], row[8])].filter(Boolean).join(' · ')) + '</span>' +
      '<a href="' + esc(sitePath(row[4] || 'XX', row)) + '">Open the record</a></div>';
  }
  function opPopup(row) {
    return '<div class="pop"><strong>' + esc(row[2]) + '</strong>' +
      '<span>' + esc([countryName(row[4]), typeLabel(row[5])].filter(Boolean).join(' · ')) + '</span>' +
      (row[7] ? '<span>Unclaimed listing</span>' : '') +
      '<a href="' + esc(centrePath(row)) + '">Open the record</a></div>';
  }

  // ------------------------------------------------------------------- index

  function hubHead(eyebrow, h1, lede) {
    return '<header class="hub-head"><p class="eyebrow">' + esc(eyebrow) + '</p>' +
      '<h1>' + esc(h1) + '</h1><p class="hub-lede">' + lede + '</p></header>';
  }

  function countryCards(list, kind) {
    return '<div class="cc-grid">' + list.map(function (c) {
      var count = kind === 'centres' ? c[6] : c[5];
      if (!count) return '';
      var sub = kind === 'centres'
        ? num(count) + (count === 1 ? ' centre or club' : ' centres and clubs')
        : num(c[3]) + ' dive sites' + (c[4] ? ' · ' + num(c[4]) + ' registry wrecks' : '');
      return '<a class="cc-card" href="' + esc(countryPath(kind, c[1])) + '" data-name="' + esc(c[2].toLowerCase()) + '">' +
        '<span><b>' + esc(c[2]) + '</b><em>' + sub + '</em></span>' +
        '<i aria-hidden="true">›</i></a>';
    }).join('') + '</div>';
  }

  function letters(list, kind) {
    var by = {};
    list.forEach(function (c) {
      var L1 = c[2][0].toUpperCase();
      (by[L1] = by[L1] || []).push(c);
    });
    return Object.keys(by).sort().map(function (L1) {
      return '<section class="letter" id="l-' + L1 + '"><h2>' + L1 + '</h2>' +
        '<ul>' + by[L1].map(function (c) {
          var count = kind === 'centres' ? c[6] : c[5];
          return '<li><a href="' + esc(countryPath(kind, c[1])) + '">' + esc(c[2]) +
            ' <span>' + num(count) + '</span></a></li>';
        }).join('') + '</ul></section>';
    }).join('');
  }

  function filterHub(list) {
    var input = document.getElementById('hub-q');
    if (!input) return;
    input.addEventListener('input', function () {
      var q = input.value.trim().toLowerCase();
      Array.prototype.forEach.call(document.querySelectorAll('.cc-card'), function (card) {
        card.hidden = q && card.dataset.name.indexOf(q) < 0;
      });
      Array.prototype.forEach.call(document.querySelectorAll('.letter li'), function (li) {
        li.hidden = q && li.textContent.toLowerCase().indexOf(q) < 0;
      });
    });
  }

  // ---------------------------------------------------------------- sites hub

  async function sitesIndex() {
    var countries = await load('countries.json');
    var sites = countries.reduce(function (n, c) { return n + c[3]; }, 0);
    var wrecks = countries.reduce(function (n, c) { return n + c[4]; }, 0);
    var ops = countries.reduce(function (n, c) { return n + c[6]; }, 0);
    title('Dive sites'); setMeta('Browse ' + sites.toLocaleString('en-US') + ' dive sites and ' + wrecks.toLocaleString('en-US') + ' registry wrecks by country.');
    app.innerHTML =
      hubHead('The catalogue', 'Dive sites, by country',
        num(sites) + ' dive sites and ' + num(wrecks) + ' registry wrecks in ' +
        num(countries.filter(function (c) { return c[0] !== 'XX'; }).length) +
        ' countries, plus ' + num(ops) + ' dive centres and clubs. Every record keeps the source it came from.') +
      '<div class="hub-tools"><label class="hub-search"><span class="sr-only">Find a country</span>' +
      '<input id="hub-q" type="search" placeholder="Find a country" autocomplete="off"><\/label>' +
      '<a class="btn btn-quiet" href="/explore">Open the chart</a></div>' +
      '<h2 class="hub-sub">Most dive sites</h2>' +
      countryCards(countries.slice(0, 24), 'sites') +
      '<h2 class="hub-sub" id="all">All countries</h2>' +
      '<div class="letters">' + letters(countries.filter(function (c) { return c[0] !== 'XX'; }), 'sites') + '</div>';
    filterHub();
  }

  // ------------------------------------------------------------ country page

  function regionChips(rows) {
    var by = {};
    rows.forEach(function (r) {
      var reg = r[5] || 'Elsewhere';
      by[reg] = (by[reg] || 0) + 1;
    });
    var keys = Object.keys(by).sort(function (a, b) { return by[b] - by[a]; });
    if (keys.length < 2) return '';
    // A country can hold 67 regions: show the busiest dozen and let the rest
    // arrive on request instead of painting a wall of pills.
    var CAP = 12, extra = keys.slice(CAP);
    return '<div class="chips" role="group" aria-label="Filter by region">' +
      '<button type="button" class="chip" data-region="" aria-pressed="true">All ' + num(rows.length) + '</button>' +
      keys.slice(0, CAP).map(function (k) {
        return '<button type="button" class="chip" data-region="' + esc(k) + '" aria-pressed="false">' +
          esc(k) + ' <span>' + num(by[k]) + '</span></button>';
      }).join('') +
      extra.map(function (k) {
        return '<button type="button" class="chip" data-region="' + esc(k) + '" data-extra aria-pressed="false" hidden>' +
          esc(k) + ' <span>' + num(by[k]) + '</span></button>';
      }).join('') +
      (extra.length ? '<button type="button" class="chip" data-regions-more>+' + extra.length + ' regions</button>' : '') +
      '</div>';
  }

  function siteList(rows) {
    return '<div class="entity-grid">' + rows.map(function (r) {
      var meta = [r[5], typeLabel(r[6]), depthRange(r[7], r[8])].filter(Boolean).join(' · ');
      var tag = r[9] === 'wreck_registry' ? ' · Registry wreck' : '';
      return '<a class="entity-card" href="' + esc(sitePath(r[4] || 'XX', r)) + '" data-region="' + esc(r[5] || 'Elsewhere') + '">' +
        '<span class="entity-photo"><img loading="lazy" width="600" height="450" ' +
        'alt="Satellite imagery of ' + esc(r[2]) + ', ' + esc(r[5] || countryName(r[4])) + '" src="' + esc(satelliteUrl(r)) + '"></span>' +
        '<span class="entity-credit">Imagery: Esri, Maxar, Earthstar Geographics</span>' +
        '<span class="entity-meta"><b>' + esc(r[2]) + '</b><em>' + esc(meta + tag) + '</em></span></a>';
    }).join('') + '</div>';
  }

  async function sitesCountry(slug) {
    var countries = await load('countries.json');
    var c = countries.filter(function (x) { return x[1] === slug; })[0];
    if (!c) return notFound('That country is not in the catalogue.');
    var rows = await load('countries/' + slug + '.json');
    var sites = rows.filter(function (r) { return r[9] === 'dive_site'; });
    var wrecks = rows.filter(function (r) { return r[9] === 'wreck_registry'; });
    var regions = {};
    sites.forEach(function (r) { regions[r[5] || 'Elsewhere'] = 1; });
    var sorted = sites.slice().sort(function (a, b) { return a[2].localeCompare(b[2]); });

    title('Dive sites in ' + c[2]);
    setMeta(num(sites.length) + ' dive sites in ' + c[2] + ', from public and contributed sources.');

    app.innerHTML =
      crumb([['Dive sites', '/dive-sites'], [c[2], '']]) +
      '<header class="rec-head"><h1>Dive sites in ' + esc(c[2]) + '</h1>' +
      '<p class="rec-sub">' + num(sites.length) + ' dive sites in ' + num(Object.keys(regions).length) +
      ' regions' + (wrecks.length ? ', plus ' + num(wrecks.length) + ' registry wrecks' : '') + '.</p>' +
      '<div class="rec-actions"><a class="btn btn-signal" href="/#get-the-app">Log a dive here</a>' +
      '<button type="button" class="btn btn-quiet" data-share>Share</button></div></header>' +
      '<figure class="map-wrap"><div class="map" id="map"></div><div class="map-bar" id="map-bar"></div>' +
      '<figcaption class="map-note">' + num(sites.length) + ' dive sites' +
      (wrecks.length ? ' · <button type="button" class="link-btn" id="toggle-wrecks">show ' + num(wrecks.length) + ' registry wrecks</button>' : '') +
      '</figcaption></figure>' +
      demo(function (D) { return D.favourites(slug, sites); }) +
      regionChips(sites) +
      '<h2 class="hub-sub">Dive sites</h2>' +
      '<div id="site-results"></div>' +
      '<p class="xlink"><a href="' + esc(countryPath('centres', slug)) + '">Dive centres and clubs in ' + esc(c[2]) + ' →</a></p>';

    var map = makeMap(document.getElementById('map'), 3);
    addBaseToggle(document.getElementById('map-bar'), map);
    var group = cluster(sites, 'dive_site', sitePopup, map.__renderer).addTo(map);
    var wgroup = null;
    if (sites.length) {
      var b = L.latLngBounds(sites.map(function (r) { return [r[0], r[1]]; }));
      if (b.isValid()) map.fitBounds(b, { padding: [26, 26], maxZoom: 8 });
    }
    var tw = document.getElementById('toggle-wrecks');
    if (tw) {
      tw.addEventListener('click', function () {
        if (!wgroup) wgroup = cluster(wrecks, 'wreck_registry', sitePopup, map.__renderer);
        var on = tw.getAttribute('data-on') === '1';
        if (on) { map.removeLayer(wgroup); tw.textContent = 'show ' + num(wrecks.length) + ' registry wrecks'; }
        else { wgroup.addTo(map); tw.textContent = 'hide registry wrecks'; }
        tw.setAttribute('data-on', on ? '0' : '1');
      });
    }
    var page = mountPaged('site-results', sorted, siteList);
    wireRegionFilter(sorted, function (next) { page.setRows(next); });
  }

  function wireRegionFilter(allRows, onChange) {
    var chips = document.querySelector('.chips');
    if (!chips) return;
    chips.addEventListener('click', function (e) {
      var more = e.target.closest('[data-regions-more]');
      if (more) {
        Array.prototype.forEach.call(chips.querySelectorAll('[data-extra]'), function (c) { c.hidden = false; });
        more.hidden = true;
        return;
      }
      var b = e.target.closest('.chip');
      if (!b) return;
      Array.prototype.forEach.call(chips.querySelectorAll('.chip[data-region]'), function (c) {
        c.setAttribute('aria-pressed', c === b ? 'true' : 'false');
      });
      var want = b.dataset.region;
      onChange(want ? allRows.filter(function (r) { return (r[5] || 'Elsewhere') === want; }) : allRows);
    });
  }

  // ------------------------------------------------------------- site detail

  async function sitesDetail(cc, uid) {
    var countries = await load('countries.json');
    var c = countries.filter(function (x) { return x[0].toLowerCase() === cc.toLowerCase(); })[0];
    if (!c) return notFound('That site is not in the catalogue any more.');
    var rows = await load('countries/' + c[1] + '.json');
    var row = rows.filter(function (r) { return r[12] === uid; })[0];
    if (!row) return notFound('That site is not in the catalogue any more.');

    var name = row[2];
    var isWreck = row[9] === 'wreck_registry';
    title(name);
    setMeta(name + ' — ' + [typeLabel(row[6]), countryName(row[4]), depthRange(row[7], row[8])].filter(Boolean).join(', ') + '.');

    // Nearby: same country, within 60 km.
    var nearby = [];
    for (var i = 0; i < rows.length && nearby.length < 6; i++) {
      var r = rows[i];
      if (r === row) continue;
      var d = haversine(row[0], row[1], r[0], r[1]);
      if (d < 60) nearby.push([d, r]);
    }
    nearby.sort(function (a, b) { return a[0] - b[0]; });

    app.innerHTML =
      crumb([['Dive sites', '/dive-sites'], [countryName(row[4]), countryPath('sites', c[1])], [row[5] || 'Sites', ''], [name, '']]) +
      '<header class="rec-head"><div class="rec-title">' +
      '<h1>' + esc(name) + '</h1>' +
      '<div class="rec-actions"><a class="btn btn-signal" href="/#get-the-app">Log a dive here</a>' +
      '<button type="button" class="btn btn-quiet" data-share>Share</button></div></div>' +
      '<p class="rec-sub">' + esc([row[5], countryName(row[4]), typeLabel(row[6])].filter(Boolean).join(' · ')) +
      (row[10] ? ' · <span class="tag ok">Verified</span>' : '') +
      (isWreck ? ' · <span class="tag wreck">Registry wreck — recorded, not confirmed as a dive site</span>' : '') + '</p></header>' +

      '<div class="stat-row">' +
      '<div class="stat"><span class="stat-k">Max depth</span><span class="stat-v">' + (maxDepth(row) != null ? maxDepth(row) + ' m' : '—') + '</span></div>' +
      '<div class="stat"><span class="stat-k">Depth range</span><span class="stat-v">' + esc(depthRange(row[7], row[8])) + '</span></div>' +
      '<div class="stat"><span class="stat-k">Coordinates</span><span class="stat-v">' + row[0].toFixed(3) + ', ' + row[1].toFixed(3) + '</span></div>' +
      '</div>' +

      '<figure class="map-wrap"><div class="map map-tall" id="map"></div><div class="map-bar" id="map-bar"></div></figure>' +
      '<p class="map-note"><a href="' + esc(reliefUrl(row, name)) + '">See the site in 3D →</a> — the real coastline, the shelf and where you enter the water.</p>' +

      '<div class="two-col">' +
      '<section><h2 class="hub-sub">The record</h2><dl class="facts">' +
      '<dt>Type</dt><dd>' + esc(typeLabel(row[6])) + '</dd>' +
      '<dt>Region</dt><dd>' + esc(row[5] || '—') + '</dd>' +
      '<dt>Country</dt><dd>' + esc(countryName(row[4])) + '</dd>' +
      '<dt>Status</dt><dd>' + (isWreck ? 'In the wreck registry only' : 'Dive site') + '</dd>' +
      '<dt>Verification</dt><dd>' + (row[10] ? 'Confirmed by a dive log or a second source' : 'Not yet independently confirmed') + '</dd>' +
      '<dt>Source</dt><dd>' + esc(siteSource(row)) + '</dd>' +
      '</dl><p class="prov">This record comes from ' + esc(siteSource(row)) +
      ' and is shown with its source. Benthyo does not claim it as its own. Spotted something wrong? ' +
      '<a href="/support">Tell us</a>.</p></section>' +

      '<aside><h2 class="hub-sub">Nearby in ' + esc(countryName(row[4])) + '</h2>' +
      (nearby.length
        ? '<ul class="near-list">' + nearby.map(function (n) {
            return '<li><a href="' + esc(sitePath(n[1][4] || 'XX', n[1])) + '"><b>' + esc(n[1][2]) + '</b>' +
              '<em>' + kmLabel(n[0]) + ' · ' + esc(depthRange(n[1][7], n[1][8])) + '</em></a></li>';
          }).join('') + '</ul>'
        : '<p class="prov">No other site within 60 km in the catalogue.</p>') +
      '</aside></div>' +

      demo(function (D) { return D.reviews(row[12], { maxDepth: maxDepth(row), name: name }); }) +
      demo(function (D) { return D.media(row[12]); }) +

      '<p class="xlink"><a href="/explore">See it on the chart →</a></p>';

    var map = makeMap(document.getElementById('map'), 12);
    map.setView([row[0], row[1]], 12);
    addBaseToggle(document.getElementById('map-bar'), map);
    var m = marker(row, isWreck ? 'wreck_registry' : 'dive_site', sitePopup(row)).addTo(map);
    m.openPopup();
    L.circle([row[0], row[1]], { radius: 1500, color: '#67E0D2', weight: 1, opacity: 0.5, fill: false }).addTo(map);
  }

  function haversine(a1, o1, a2, o2) {
    var R = 6371, dA = (a2 - a1) * Math.PI / 180, dO = (o2 - o1) * Math.PI / 180;
    var s = Math.sin(dA / 2) * Math.sin(dA / 2) +
      Math.cos(a1 * Math.PI / 180) * Math.cos(a2 * Math.PI / 180) * Math.sin(dO / 2) * Math.sin(dO / 2);
    return R * 2 * Math.atan2(Math.sqrt(s), Math.sqrt(1 - s));
  }

  // Open data often stacks several centres on one point, so "0 km" would be a
  // lie about the distance rather than a rounding of it.
  function kmLabel(d) { return d < 1 ? 'Under 1 km' : Math.round(d) + ' km'; }

  // -------------------------------------------------------------- centres hub

  async function centresIndex() {
    var operators = await load('operators.json');
    var countries = await load('countries.json').catch(function () { return []; });
    title('Dive centres and clubs');
    setMeta(num(operators.length) + ' dive centres, clubs, resorts and liveaboards, by country.');
    var withOps = countries.filter(function (c) { return c[6] > 0; });
    app.innerHTML =
      hubHead('In the water', 'Dive centres and clubs',
        num(operators.length) + ' dive centres, clubs, resorts and liveaboards in ' +
        num(withOps.length) + ' countries. Listings come from open maps and directories, and each one keeps its source.') +
      '<div class="hub-tools"><label class="hub-search"><span class="sr-only">Find a centre</span>' +
      '<input id="hub-q" type="search" placeholder="Find a dive centre, resort or liveaboard" autocomplete="off"><\/label>' +
      '<a class="btn btn-quiet" href="/explore">Open the chart</a></div>' +
      '<h2 class="hub-sub">Most centres and clubs</h2>' +
      countryCards(withOps.slice(0, 24), 'centres') +
      '<h2 class="hub-sub">All countries</h2>' +
      '<div class="letters">' + letters(withOps, 'centres') + '</div>' +
      '<p class="xlink"><a href="/dive-sites">Browse dive sites instead →</a></p>';
    filterHub();
  }

  async function centresCountry(slug) {
    var operators = await load('operators.json');
    var countries = await load('countries.json');
    var c = countries.filter(function (x) { return x[1] === slug; })[0];
    if (!c) return notFound('That country is not in the catalogue.');
    var rows = operators.filter(function (r) { return (r[4] || 'XX') === c[0]; });
    title('Dive centres in ' + c[2]);
    setMeta(num(rows.length) + ' dive centres and clubs in ' + c[2] + '.');
    app.innerHTML =
      crumb([['Dive centres', '/centres'], [c[2], '']]) +
      '<header class="rec-head"><h1>Dive centres in ' + esc(c[2]) + '</h1>' +
      '<p class="rec-sub">' + num(rows.length) + ' centres and clubs.</p></header>' +
      '<figure class="map-wrap"><div class="map" id="map"></div><div class="map-bar" id="map-bar"></div></figure>' +
      '<div id="centre-results"></div>' +
      '<p class="xlink"><a href="' + esc(countryPath('sites', slug)) + '">Dive sites in ' + esc(c[2]) + ' →</a></p>';

    mountPaged('centre-results', rows.slice().sort(function (a, b) { return a[2].localeCompare(b[2]); }), function (slice) {
      // Centres carry no photo field: typographic cards (03 §4) — name, type
      // and the listing's real coordinates, no stock and no placeholder image.
      return '<div class="entity-grid">' + slice.map(function (r) {
        var meta = [typeLabel(r[5]), r[7] ? 'unclaimed listing' : ''].filter(Boolean).join(' · ');
        return '<a class="entity-card entity-type" href="' + esc(centrePath(r)) + '">' +
          '<span class="entity-meta"><b>' + esc(r[2]) + '</b><em>' + esc(meta) + '</em>' +
          '<em>' + r[0].toFixed(3) + ', ' + r[1].toFixed(3) + '</em></span></a>';
      }).join('') + '</div>';
    });

    var map = makeMap(document.getElementById('map'), 3);
    addBaseToggle(document.getElementById('map-bar'), map);
    if (rows.length) cluster(rows, 'operators', opPopup, map.__renderer).addTo(map);
    var b = L.latLngBounds(rows.map(function (r) { return [r[0], r[1]]; }));
    if (b.isValid()) map.fitBounds(b, { padding: [26, 26], maxZoom: 8 });
  }

  async function centresDetail(uid) {
    var operators = await load('operators.json');
    var row = operators.filter(function (r) { return r[8] === uid; })[0];
    if (!row) return notFound('That listing is not in the catalogue any more.');
    var countries = await load('countries.json');
    var c = countries.filter(function (x) { return x[0] === (row[4] || 'XX'); })[0];
    title(row[2]);
    setMeta(row[2] + ' — ' + [typeLabel(row[5]), countryName(row[4])].filter(Boolean).join(', ') + '.');
    app.innerHTML =
      crumb([['Dive centres', '/centres'], [countryName(row[4]), c ? countryPath('centres', c[1]) : '/centres'], [row[2], '']]) +
      '<header class="rec-head"><div class="rec-title"><h1>' + esc(row[2]) + '</h1>' +
      '<div class="rec-actions"><button type="button" class="btn btn-quiet" data-share>Share</button></div></div>' +
      '<p class="rec-sub">' + esc([typeLabel(row[5]), countryName(row[4])].filter(Boolean).join(' · ')) +
      (row[7] ? ' · <span class="tag">Unclaimed listing</span>' : '') + '</p></header>' +
      '<figure class="map-wrap"><div class="map map-tall" id="map"></div><div class="map-bar" id="map-bar"></div></figure>' +
      '<div class="two-col"><section><h2 class="hub-sub">The listing</h2><dl class="facts">' +
      '<dt>Type</dt><dd>' + esc(typeLabel(row[5])) + '</dd>' +
      '<dt>Country</dt><dd>' + esc(countryName(row[4])) + '</dd>' +
      '<dt>Coordinates</dt><dd>' + row[0].toFixed(3) + ', ' + row[1].toFixed(3) + '</dd>' +
      '<dt>Source</dt><dd>' + esc(opSource(row)) + '</dd></dl>' +
      centreContact(row) +
      '<p class="prov">This listing comes from ' + esc(opSource(row)) + ' and is shown with its source. ' +
      'Benthyo does not claim it as its own' + (row[7] ? '. It has not been claimed by the business yet' : '') + '. ' +
      'Run this centre? <a href="/support">Tell us</a>.</p></section>' +
      '<aside><h2 class="hub-sub">Nearby</h2>' +
      nearbyCentres(operators, row) + '</aside></div>' +
      demo(function (D) { return D.centre(row[8]); }) +
      demo(function (D) { return D.centreReviews(row[8], { name: row[2] }); }) +
      demo(function (D) { return D.media(row[8]); });

    var map = makeMap(document.getElementById('map'), 12);
    map.setView([row[0], row[1]], 12);
    addBaseToggle(document.getElementById('map-bar'), map);
    marker(row, 'operators', opPopup(row), map.__renderer).addTo(map).openPopup();
  }

  function nearbyCentres(operators, row) {
    var near = [];
    for (var i = 0; i < operators.length && near.length < 6; i++) {
      var r = operators[i];
      if (r === row || r[4] !== row[4]) continue;
      var d = haversine(row[0], row[1], r[0], r[1]);
      if (d < 60) near.push([d, r]);
    }
    if (!near.length) return '<p class="prov">No other centre within 60 km in the catalogue.</p>';
    near.sort(function (a, b) { return a[0] - b[0]; });
    return '<ul class="near-list">' + near.map(function (n) {
      return '<li><a href="' + esc(centrePath(n[1])) + '"><b>' + esc(n[1][2]) + '</b>' +
        '<em>' + kmLabel(n[0]) + ' · ' + esc(typeLabel(n[1][5])) + '</em></a></li>';
    }).join('') + '</ul>';
  }

  // -------------------------------------------------------------- species hub

  function speciesCard(row, href) {
    var primary = row[2] || row[1];
    var secondary = [
      row[2] ? '<i>' + esc(row[1]) + '</i>' : '',
      esc([row[3], row[4]].filter(Boolean).join(' · ')),
    ].filter(Boolean).join(' · ');
    return '<a class="sp-card" href="' + esc(href) + '" data-name="' + esc((row[1] + ' ' + row[2]).toLowerCase()) + '">' +
      (row[5] ? '<img loading="lazy" width="600" height="450" src="' + esc(row[5]) + '" alt="Photo of ' + esc(primary) + '">' : '<span class="sp-blank" aria-hidden="true"></span>') +
      '<span class="sp-body"><b>' + esc(primary) + '</b>' +
      (secondary ? '<em>' + secondary + '</em>' : '') +
      '<span class="sp-meta">' + esc([row[7], row[6]].filter(Boolean).join(' · ') || 'Not assessed') + '</span></span></a>';
  }

  async function speciesIndex() {
    var rows = await load('species.json');
    title('Marine life');
    setMeta('Look up ' + num(rows.length) + ' marine species: family, depth range, size and conservation status.');
    // Photographed species first, then the rest: every one of them is reachable
    // through the pager, not just the first screen.
    var withPhoto = rows.filter(function (r) { return r[5]; });
    var without = rows.filter(function (r) { return !r[5]; });
    app.innerHTML =
      hubHead('Life list', 'Marine life',
        num(rows.length) + ' species to look up before a dive, with family, depth range, size and conservation status. ' +
        'Species records are drawn from open taxonomy sources.') +
      '<div class="hub-tools"><label class="hub-search"><span class="sr-only">Find a species</span>' +
      '<input id="sp-q" type="search" placeholder="Find a species by name or family" autocomplete="off"><\/label>' +
      '<span class="hub-count" id="sp-count">' + num(rows.length) + ' species</span></div>' +
      '<div id="sp-results"></div>';
    wireSpeciesSearch(rows, mountPaged('sp-results', withPhoto.concat(without), speciesGrid));
  }

  function speciesGrid(slice) {
    return '<div class="sp-grid">' + slice.map(function (r) {
      return speciesCard(r, '/species/' + r[0]);
    }).join('') + '</div>';
  }

  function wireSpeciesSearch(rows, pager) {
    var input = document.getElementById('sp-q');
    var count = document.getElementById('sp-count');
    var timer;
    input.addEventListener('input', function () {
      clearTimeout(timer);
      timer = setTimeout(function () {
        var q = input.value.trim().toLowerCase();
        var hits = q ? rows.filter(function (r) {
          return (r[1] + ' ' + r[2] + ' ' + r[3] + ' ' + r[4] + ' ' + r[7]).toLowerCase().indexOf(q) >= 0;
        }) : rows;
        count.textContent = q ? num(hits.length) + (hits.length === 1 ? ' match' : ' matches') : num(rows.length) + ' species';
        pager.setRows(hits.length ? hits : [], hits.length ? '' : 'Nothing matches “' + q + '”.');
      }, 160);
    });
  }

  async function speciesDetail(id) {
    var rows = await load('species.json');
    var row = rows.filter(function (r) { return String(r[0]) === String(id); })[0];
    if (!row) return notFound('That species is not in the catalogue.');
    var primary = row[2] || row[1];
    var secondary = [
      row[2] ? '<i>' + esc(row[1]) + '</i>' : '',
      esc([row[3], row[4]].filter(Boolean).join(' · ')),
    ].filter(Boolean).join(' · ');
    title(primary);
    setMeta(primary + (row[2] ? ' (' + row[1] + ')' : '') + ' — family, depth range, size and conservation status.');
    var depth = row[8] == null && row[9] == null ? 'Not recorded'
      : (row[8] == null ? '0' : row[8]) + '–' + (row[9] == null ? '?' : row[9]) + ' m';
    var credit = [row[11], row[12], row[13]].filter(Boolean).join(' · ');
    app.innerHTML =
      crumb([['Marine life', '/species'], [primary, '']]) +
      '<div class="sp-detail">' +
      (row[5] ? '<figure><img src="' + esc(row[5]) + '" alt="' + esc(primary) + '"></figure>' : '<figure class="sp-blank">No photo yet</figure>') +
      '<div><h1>' + esc(primary) + '</h1>' +
      (secondary ? '<p class="rec-sub">' + secondary + '</p>' : '') +
      '<dl class="facts"><dt>Family</dt><dd>' + esc(row[7] || '—') + '</dd>' +
      '<dt>Depth</dt><dd>' + esc(depth) + '</dd>' +
      '<dt>Typical size</dt><dd>' + (row[10] == null ? 'Not recorded' : esc(row[10]) + ' cm') + '</dd>' +
      '<dt>Conservation</dt><dd>' + esc(row[6] || 'Not assessed') + '</dd></dl>' +
      '<p class="prov">' + (credit ? 'Photo: ' + esc(credit) + '. ' : '') +
      'Species records are aggregated from open taxonomy sources; Benthyo does not claim them as its own.</p>' +
      '<p class="xlink"><a href="/species">Back to marine life →</a></p></div></div>' +
      demo(function (D) { return D.lifeList(row[0], primary); });
  }

  // ------------------------------------------------------------------ errors

  function notFound(msg) {
    title('Not found');
    app.innerHTML = '<div class="empty-page"><p class="eyebrow">Not found</p><h1>' + esc(msg) + '</h1>' +
      '<p><a class="btn btn-signal" href="/dive-sites">Browse the catalogue</a> ' +
      '<a class="btn btn-quiet" href="/explore">Open the chart</a></p></div>';
  }

  // ------------------------------------------------------------------ router

  function share() {
    var url = location.href;
    if (navigator.share) { navigator.share({ url: url }).catch(function () {}); return; }
    if (navigator.clipboard) { navigator.clipboard.writeText(url); }
  }
  document.addEventListener('click', function (e) {
    if (e.target.closest('[data-share]')) share();
  });

  async function route() {
    var seg = location.pathname.replace(/\/+$/, '').split('/').filter(Boolean);
    if (seg[0] && seg[0].indexOf('.html') > 0) seg = seg.slice(1); // /dive-sites.html during preview
    var D = window.BenthyoDemo;
    if (D && !D.off && D.ready) await D.ready(); // credits before the first render
    try {
      if (FAMILY === 'sites') {
        if (seg.length <= 1) return await sitesIndex();
        if (seg[1] === 'country' && seg[2]) return await sitesCountry(seg[2]);
        var parts = (seg[2] || '').split('-');
        return await sitesDetail(seg[1], parts.shift());
      }
      if (FAMILY === 'centres') {
        if (seg.length <= 1) return await centresIndex();
        if (seg[1] === 'country' && seg[2]) return await centresCountry(seg[2]);
        return await centresDetail((seg[1] || '').split('-')[0]);
      }
      if (FAMILY === 'species') {
        if (seg.length <= 1) return await speciesIndex();
        return await speciesDetail(seg[1]);
      }
    } catch (err) {
      console.error(err);
      notFound('Something went wrong loading this page: ' + err.message);
    }
  }

  // The home-page app demo builds the same chart inside the phone frame, so the
  // basemap (panes, the ocean/imagery zoom swap) and the pin style live here
  // once instead of being copied into a second file.
  window.BenthyoMap = { makeMap: makeMap, marker: marker, kindColor: KIND_COLOR };

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', route);
  else route();
})();
