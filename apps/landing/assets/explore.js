/* Explore page runtime.
 *
 * The catalogue is served as build-time snapshots (scripts/explore-data.mjs):
 * PostgREST caps a response at 1000 rows, so the browser cannot page 50k sites
 * on every visit. One JSON load, then everything is local — search, country
 * groups and the clustered map all run client-side.
 *
 * Row shapes (arrays, kept small on purpose):
 *   site     [lat, lng, name, slug, country, region, type, depthMin, depthMax, status, verified, source]
 *   operator [lat, lng, name, slug, country, type, source, unclaimed]
 *   species  [id, scientific, common, commonIt, commonEs, image, conservation, family,
 *             depthMin, depthMax, lengthCm, imageSource, imageAttribution, imageLicense]
 */
(function () {
  'use strict';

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

  var KIND_COLOR = {
    dive_site: '#67e0d2',
    wreck_registry: '#ff9d6e',
    operators: '#8ab4ff',
  };

  var REGION_NAMES = (function () {
    try {
      return new Intl.DisplayNames(['en'], { type: 'region' });
    } catch (e) {
      return null;
    }
  })();

  var state = {
    map: null,
    base: {},
    sites: [],
    operators: [],
    species: [],
    meta: null,
    tab: 'dive_site',
    query: '',
    kinds: {
      dive_site: { rows: [], markers: [], group: null },
      wreck_registry: { rows: [], markers: [], group: null },
      operators: { rows: [], markers: [], group: null },
    },
    perf: 0,
  };

  var el = {
    q: document.getElementById('q'),
    form: document.querySelector('.explore-search'),
    tabs: Array.prototype.slice.call(document.querySelectorAll('.explore-tabs [data-tab]')),
    body: document.getElementById('explore-body'),
    status: document.getElementById('explore-status'),
    detail: document.getElementById('explore-detail'),
    lede: document.getElementById('explore-lede'),
    perf: document.getElementById('explore-perf'),
    baseButtons: Array.prototype.slice.call(document.querySelectorAll('.explore-basemap [data-base]')),
    mapWrap: document.getElementById('map'),
  };

  // ---------------------------------------------------------------- utils

  function esc(value) {
    return String(value == null ? '' : value)
      .replace(/&/g, '&amp;')
      .replace(/</g, '&lt;')
      .replace(/>/g, '&gt;')
      .replace(/"/g, '&quot;')
      .replace(/'/g, '&#39;');
  }

  function countryName(code) {
    if (!code) return 'International waters';
    if (code === 'XX') return 'International waters';
    if (!REGION_NAMES) return code;
    try {
      return REGION_NAMES.of(code) || code;
    } catch (e) {
      return code;
    }
  }

  function num(n) {
    return typeof n === 'number' ? n.toLocaleString('en-US') : '—';
  }

  function depthRange(min, max) {
    if (min == null && max == null) return 'depth not stated';
    var lo = min == null ? 0 : min;
    return lo + '–' + (max == null ? '?' : max) + ' m';
  }

  function raf() {
    return new Promise(function (resolve) {
      requestAnimationFrame(function () { resolve(); });
    });
  }

  function sourceLabel(src) {
    return SOURCE_LABELS[src] || (src ? src.replace(/_/g, ' ') : 'Benthyo');
  }

  // ------------------------------------------------------------------ map

  function initMap() {
    state.map = L.map(el.mapWrap, {
      center: [24, 10],
      zoom: 2,
      worldCopyJump: true,
      minZoom: 2,
      maxZoom: 17,
      zoomControl: true,
      attributionControl: true,
    });

    state.map.createPane('bathy');
    state.map.createPane('labels');
    // Same two basemaps as the catalogue: the ocean chart inverted to a dark
    // seabed, and a dark locator street map, each with labels on top.
    var labels = 'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places/MapServer/tile/{z}/{y}/{x}';
    state.base.ocean = L.layerGroup([
      L.tileLayer(
        'https://server.arcgisonline.com/ArcGIS/rest/services/Ocean/World_Ocean_Base/MapServer/tile/{z}/{y}/{x}',
        { pane: 'bathy', maxNativeZoom: 13, maxZoom: 17, attribution: 'Esri, GEBCO, NOAA, National Geographic' },
      ),
      L.tileLayer(labels, { pane: 'labels', maxNativeZoom: 19, maxZoom: 17 }),
    ]);
    state.base.street = L.layerGroup([
      L.tileLayer(
        'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas/World_Dark_Gray_Base/MapServer/tile/{z}/{y}/{x}',
        { maxNativeZoom: 19, maxZoom: 17, attribution: 'Esri, HERE, Garmin, © OpenStreetMap contributors' },
      ),
      L.tileLayer(labels, { maxNativeZoom: 19, maxZoom: 17 }),
    ]);
    state.base.ocean.addTo(state.map);
  }

  function setBasemap(name) {
    if (!state.base[name]) return;
    Object.keys(state.base).forEach(function (k) {
      if (k === name) state.base[k].addTo(state.map);
      else state.map.removeLayer(state.base[k]);
    });
    el.baseButtons.forEach(function (b) {
      b.setAttribute('aria-pressed', b.dataset.base === name ? 'true' : 'false');
    });
  }

  // ---------------------------------------------------------------- layers

  function popupHtml(row, kind) {
    if (kind === 'operators') {
      var opMeta = [countryName(row[4]), (row[5] || '').replace(/_/g, ' ')].filter(Boolean).join(' · ');
      return (
        '<strong>' + esc(row[2]) + '</strong>' +
        '<span class="pop-meta">' + esc(opMeta) + '</span>' +
        (row[7] ? '<span class="pop-meta">Unclaimed listing</span>' : '') +
        '<span class="pop-src">Source: ' + esc(sourceLabel(row[6])) + '</span>' +
        '<a class="pop-link" href="/#get-the-app">Open in the app</a>'
      );
    }
    var meta = [countryName(row[4]), row[5], (row[6] || '').replace(/_/g, ' '), depthRange(row[7], row[8])]
      .filter(Boolean)
      .join(' · ');
    var badge = row[9] === 'wreck_registry'
      ? 'Wreck registry · not marked as a dive site'
      : row[10]
        ? 'Verified dive site'
        : 'Dive site';
    return (
      '<strong>' + esc(row[2]) + '</strong>' +
      '<span class="pop-meta">' + esc(meta) + '</span>' +
      '<span class="pop-meta">' + esc(badge) + '</span>' +
      '<span class="pop-src">Source: ' + esc(sourceLabel(row[11])) + '</span>' +
      '<a class="pop-link" href="/#get-the-app">Open in the app</a>'
    );
  }

  function makeMarker(row, kind) {
    var marker = L.circleMarker([row[0], row[1]], {
      radius: kind === 'operators' ? 5 : 4.5,
      weight: 1,
      color: '#041820',
      fillColor: KIND_COLOR[kind],
      fillOpacity: 0.82,
    });
    marker._row = row;
    marker._kind = kind;
    return marker;
  }

  async function buildGroup(kind) {
    var bucket = state.kinds[kind];
    var group = L.markerClusterGroup({
      chunkedLoading: true,
      chunkInterval: 120,
      chunkDelay: 30,
      maxClusterRadius: 58,
      disableClusteringAtZoom: 12,
      spiderfyOnMaxZoom: false,
      showCoverageOnHover: false,
      removeOutsideVisibleBounds: true,
      iconCreateFunction: function (cluster) {
        return L.divIcon({
          html: '<span>' + cluster.getChildCount().toLocaleString('en-US') + '</span>',
          className: 'cluster',
          iconSize: null,
        });
      },
    });

    group.on('click', function (e) {
      var layer = e.layer;
      if (!layer || !layer._row) return;
      if (!layer._popupBound) {
        layer.bindPopup(popupHtml(layer._row, layer._kind), { maxWidth: 290 });
        layer._popupBound = true;
      }
      layer.openPopup();
    });

    var rows = bucket.rows;
    var CHUNK = 4000;
    for (var i = 0; i < rows.length; i += CHUNK) {
      var slice = rows.slice(i, i + CHUNK);
      var markers = new Array(slice.length);
      for (var j = 0; j < slice.length; j++) {
        markers[j] = makeMarker(slice[j], kind);
        bucket.markers[i + j] = markers[j];
      }
      group.addLayers(markers);
      el.status.textContent = 'Mapping ' + Math.min(i + CHUNK, rows.length).toLocaleString('en-US') + ' of ' + rows.length.toLocaleString('en-US') + '…';
      await raf();
    }

    bucket.group = group;
    return group;
  }

  async function showKind(kind) {
    el.detail.hidden = true;
    el.detail.innerHTML = '';

    var bucket = state.kinds[kind];
    if (!bucket.group) {
      await buildGroup(kind);
    }

    Object.keys(state.kinds).forEach(function (k) {
      var g = state.kinds[k].group;
      if (!g) return;
      if (k === kind) {
        if (!state.map.hasLayer(g)) state.map.addLayer(g);
      } else if (state.map.hasLayer(g)) {
        state.map.removeLayer(g);
      }
    });

    el.status.textContent =
      bucket.rows.length.toLocaleString('en-US') + ' ' +
      (kind === 'operators' ? 'dive centres' : kind === 'wreck_registry' ? 'registry wrecks' : 'dive sites') +
      ' on the map';
  }

  // --------------------------------------------------------------- search

  function matchesSite(row, q) {
    return (
      row[2].toLowerCase().indexOf(q) >= 0 ||
      (row[5] && row[5].toLowerCase().indexOf(q) >= 0) ||
      (row[4] && row[4].toLowerCase() === q) ||
      (row[4] && countryName(row[4]).toLowerCase().indexOf(q) >= 0)
    );
  }

  function matchesOperator(row, q) {
    return (
      row[2].toLowerCase().indexOf(q) >= 0 ||
      (row[4] && row[4].toLowerCase() === q) ||
      (row[4] && countryName(row[4]).toLowerCase().indexOf(q) >= 0) ||
      (row[5] && row[5].replace(/_/g, ' ').toLowerCase().indexOf(q) >= 0)
    );
  }

  function matchesSpecies(row, q) {
    return (
      row[1].toLowerCase().indexOf(q) >= 0 ||
      (row[2] && row[2].toLowerCase().indexOf(q) >= 0) ||
      (row[3] && row[3].toLowerCase().indexOf(q) >= 0) ||
      (row[4] && row[4].toLowerCase().indexOf(q) >= 0) ||
      (row[7] && row[7].toLowerCase().indexOf(q) >= 0)
    );
  }

  function countryGroups(rows) {
    var by = {};
    for (var i = 0; i < rows.length; i++) {
      var row = rows[i];
      var code = row[4] || 'XX';
      if (!by[code]) by[code] = { code: code, count: 0, minLat: 90, maxLat: -90, minLng: 180, maxLng: -180 };
      var g = by[code];
      g.count++;
      if (row[0] < g.minLat) g.minLat = row[0];
      if (row[0] > g.maxLat) g.maxLat = row[0];
      if (row[1] < g.minLng) g.minLng = row[1];
      if (row[1] > g.maxLng) g.maxLng = row[1];
    }
    return Object.keys(by)
      .map(function (k) { return by[k]; })
      .sort(function (a, b) { return b.count - a.count; });
  }

  function resultRow(kind, index, title, meta) {
    return (
      '<button type="button" class="result" data-kind="' + kind + '" data-index="' + index + '">' +
      '<span class="r-name">' + esc(title) + '</span>' +
      '<span class="r-meta">' + esc(meta) + '</span>' +
      '</button>'
    );
  }

  function renderGroups(kind) {
    var rows = state.kinds[kind].rows;
    var groups = countryGroups(rows);
    var html = groups.slice(0, 40).map(function (g) {
      return (
        '<button type="button" class="explore-group" data-country="' + esc(g.code) + '" data-kind="' + kind + '">' +
        '<span>' + esc(countryName(g.code)) + '</span>' +
        '<small>' + num(g.count) + '</small>' +
        '</button>'
      );
    }).join('');
    el.body.innerHTML = html || '<p class="explore-empty">No records.</p>';
    el.status.textContent = groups.length + ' countries · ' + num(rows.length) + ' records · pick one to zoom';
  }

  function renderSiteResults(kind, q) {
    var rows = state.kinds[kind].rows;
    var matcher = kind === 'operators' ? matchesOperator : matchesSite;
    var hits = [];
    for (var i = 0; i < rows.length && hits.length < 80; i++) {
      if (matcher(rows[i], q)) hits.push(i);
    }
    if (!hits.length) {
      el.body.innerHTML = '<p class="explore-empty">Nothing matches “' + esc(q) + '”. Try a country code (IT, US, AU) or part of the name.</p>';
      el.status.textContent = 'No matches';
      return;
    }
    el.body.innerHTML = hits.map(function (i) {
      var row = rows[i];
      var meta = kind === 'operators'
        ? [countryName(row[4]), (row[5] || '').replace(/_/g, ' ')].filter(Boolean).join(' · ')
        : [countryName(row[4]), row[5], (row[6] || '').replace(/_/g, ' '), depthRange(row[7], row[8])].filter(Boolean).join(' · ');
      return resultRow(kind, i, row[2], meta);
    }).join('');
    el.status.textContent = 'Showing ' + hits.length + (hits.length === 80 ? '+' : '') + ' matches';
  }

  function renderSpecies(q) {
    var rows = state.species;
    var hits = [];
    var i;
    if (!q) {
      for (i = 0; i < rows.length && hits.length < 60; i++) {
        if (rows[i][5]) hits.push(i);
      }
      if (!hits.length) for (i = 0; i < rows.length && hits.length < 60; i++) hits.push(i);
      el.status.textContent = num(rows.length) + ' species in the catalogue · search to filter';
    } else {
      for (i = 0; i < rows.length && hits.length < 80; i++) {
        if (matchesSpecies(rows[i], q)) hits.push(i);
      }
      el.status.textContent = hits.length
        ? 'Showing ' + hits.length + (hits.length === 80 ? '+' : '') + ' species'
        : 'No species match “' + q + '”';
    }
    if (!hits.length) {
      el.body.innerHTML = '<p class="explore-empty">No species match “' + esc(q) + '”.</p>';
      return;
    }
    el.body.innerHTML = hits.map(function (index) {
      var row = rows[index];
      var meta = [row[2], row[7]].filter(Boolean).join(' · ') || row[1];
      return resultRow('species', index, row[1], meta);
    }).join('');
  }

  function renderPanel() {
    el.detail.hidden = true;
    el.detail.innerHTML = '';
    if (state.tab === 'species') {
      renderSpecies(state.query);
      return;
    }
    if (state.query) renderSiteResults(state.tab, state.query);
    else renderGroups(state.tab);
  }

  // --------------------------------------------------------------- detail

  function openSite(kind, index) {
    var bucket = state.kinds[kind];
    var marker = bucket.markers[index];
    if (!marker) return;
    state.map.flyTo(marker.getLatLng(), Math.max(state.map.getZoom(), 10), { duration: 0.6 });
    bucket.group.zoomToShowLayer(marker, function () {
      if (!marker._popupBound) {
        marker.bindPopup(popupHtml(marker._row, kind), { maxWidth: 290 });
        marker._popupBound = true;
      }
      marker.openPopup();
    });
  }

  function showSpecies(index) {
    var row = state.species[index];
    var d = el.detail;
    var depth = row[8] == null && row[9] == null
      ? '—'
      : (row[8] == null ? '0' : row[8]) + '–' + (row[9] == null ? '?' : row[9]) + ' m';
    var names = [row[2], row[3], row[4]].filter(Boolean).join(' · ');
    var credit = [row[11], row[12], row[13]].filter(Boolean).join(' · ');
    d.innerHTML =
      '<div class="species-card">' +
      (row[5]
        ? '<figure><img loading="lazy" src="' + esc(row[5]) + '" alt="' + esc(row[1]) + '"></figure>'
        : '<figure>No photo yet</figure>') +
      '<div class="sc-body">' +
      '<div class="sc-sci">' + esc(row[1]) + '</div>' +
      (names ? '<div class="sc-common">' + esc(names) + '</div>' : '') +
      '<dl>' +
      '<dt>Family</dt><dd>' + esc(row[7] || '—') + '</dd>' +
      '<dt>Depth</dt><dd>' + esc(depth) + '</dd>' +
      '<dt>Size</dt><dd>' + (row[10] == null ? '—' : esc(row[10]) + ' cm') + '</dd>' +
      '<dt>Status</dt><dd>' + esc(row[6] || 'Not assessed') + '</dd>' +
      '</dl>' +
      '<p class="sc-note">' +
      (credit ? 'Photo: ' + esc(credit) + '. ' : '') +
      'Species records are aggregated from open taxonomy sources; Benthyo does not claim them as its own.' +
      '</p>' +
      '</div></div>';
    d.hidden = false;
    el.status.textContent = 'Species record';
  }

  // ----------------------------------------------------------------- load

  async function loadData() {
    var t0 = performance.now();
    var base = 'assets/explore/';
    var responses = await Promise.all([
      fetch(base + 'sites.json'),
      fetch(base + 'operators.json'),
      fetch(base + 'species.json'),
      fetch(base + 'meta.json'),
    ]);
    if (responses.some(function (r) { return !r.ok; })) {
      throw new Error('snapshot fetch failed');
    }
    var parsed = await Promise.all(responses.map(function (r) { return r.json(); }));
    state.sites = parsed[0];
    state.operators = parsed[1];
    state.species = parsed[2];
    state.meta = parsed[3];
    state.perf = performance.now() - t0;

    state.kinds.dive_site.rows = state.sites.filter(function (r) { return r[9] === 'dive_site'; });
    state.kinds.wreck_registry.rows = state.sites.filter(function (r) { return r[9] === 'wreck_registry'; });
    state.kinds.operators.rows = state.operators;

    var countries = {};
    var international = 0;
    for (var i = 0; i < state.sites.length; i++) {
      var code = state.sites[i][4];
      if (!code || code === 'XX') international++;
      else countries[code] = 1;
    }
    var countryCount = Object.keys(countries).length;

    el.lede.textContent =
      num(state.kinds.dive_site.rows.length) + ' dive sites and ' +
      num(state.kinds.wreck_registry.rows.length) + ' registry wrecks in ' + countryCount +
      ' countries' + (international ? ' and international waters' : '') +
      ', plus ' + num(state.operators.length) + ' dive centres and ' +
      num(state.species.length) + ' marine species. Search, then open a record on the map.';

    el.perf.textContent =
      'Loaded ' + num(state.sites.length) + ' sites, ' + num(state.operators.length) +
      ' centres and ' + num(state.species.length) + ' species in ' +
      (state.perf / 1000).toFixed(2) + ' s. Snapshot: ' +
      new Date(state.meta.generated_at).toLocaleDateString('en-GB') + '.';
  }

  // ---------------------------------------------------------------- events

  function wire() {
    el.form.addEventListener('submit', function (e) {
      e.preventDefault();
      state.query = el.q.value.trim().toLowerCase();
      renderPanel();
    });

    var debounce;
    el.q.addEventListener('input', function () {
      clearTimeout(debounce);
      debounce = setTimeout(function () {
        state.query = el.q.value.trim().toLowerCase();
        renderPanel();
      }, 180);
    });

    el.tabs.forEach(function (button) {
      button.addEventListener('click', function () {
        state.tab = button.dataset.tab;
        el.tabs.forEach(function (b) {
          b.setAttribute('aria-pressed', b === button ? 'true' : 'false');
        });
        renderPanel();
        if (state.tab !== 'species') {
          showKind(state.tab);
        }
      });
    });

    el.body.addEventListener('click', function (e) {
      var result = e.target.closest('.result');
      if (result) {
        var index = Number(result.dataset.index);
        if (result.dataset.kind === 'species') showSpecies(index);
        else openSite(result.dataset.kind, index);
        return;
      }
      var group = e.target.closest('.explore-group');
      if (group) {
        var kind = group.dataset.kind;
        var code = group.dataset.country;
        var bounds = L.latLngBounds([]);
        var rows = state.kinds[kind].rows;
        for (var i = 0; i < rows.length; i++) {
          if ((rows[i][4] || 'XX') === code) bounds.extend([rows[i][0], rows[i][1]]);
        }
        if (bounds.isValid()) {
          state.map.fitBounds(bounds, { padding: [30, 30], maxZoom: 9 });
        }
        el.q.value = code === 'XX' ? '' : countryName(code);
      }
    });

    el.baseButtons.forEach(function (b) {
      b.addEventListener('click', function () { setBasemap(b.dataset.base); });
    });

    var resizeTimer;
    window.addEventListener('resize', function () {
      clearTimeout(resizeTimer);
      resizeTimer = setTimeout(function () {
        if (state.map) state.map.invalidateSize();
      }, 150);
    });
  }

  // ----------------------------------------------------------------- boot

  async function boot() {
    initMap();
    wire();
    try {
      await loadData();
    } catch (err) {
      el.lede.textContent = 'The catalogue snapshot could not be loaded.';
      el.status.textContent = 'Failed to load data.';
      return;
    }
    try {
      await showKind('dive_site');
    } catch (err) {
      el.status.textContent = 'Map rendering failed: ' + err.message;
      return;
    }
    renderGroups('dive_site');
    window.__explore = state;
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();