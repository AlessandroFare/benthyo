/* Explore page runtime.
 *
 * The catalogue is served as build-time snapshots (scripts/explore-data.mjs):
 * PostgREST caps a response at 1000 rows, so the browser cannot page 50k sites
 * on every visit. One JSON load, then everything is local — search, country
 * groups and the clustered map all run client-side.
 *
 * Row shapes (arrays, kept small on purpose):
 *   site     [lat, lng, name, slug, country, region, type, depthMin, depthMax, status, verified, source]
 *   operator [lat, lng, name, slug, country, type, source, unclaimed, uid,
 *             email, phone, website, address]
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
    dive_site: '#67E0D2',
    wreck_registry: '#FF7A55',
    operators: '#A8E6DD',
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
    depth: 'all',
    near: null,
    limit: 80,
    allGroups: false,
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
    depthBox: document.getElementById('depth-filter'),
    depthButtons: Array.prototype.slice.call(document.querySelectorAll('[data-depth]')),
    nearBtn: document.getElementById('near-me'),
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

  // Filters run on the deepest stated number: a 40 m wall is not a 5 m reef
  // because the flat top is at 5.
  function depthOk(row) {
    if (state.depth === 'all') return true;
    var d = row[8] == null ? row[7] : row[8];
    if (d == null) return false;
    if (state.depth === '0-18') return d <= 18;
    if (state.depth === '18-30') return d > 18 && d <= 30;
    if (state.depth === '30-45') return d > 30 && d <= 45;
    return d > 45;
  }

  function kmBetween(aLat, aLng, bLat, bLng) {
    var rad = Math.PI / 180;
    var dLat = (bLat - aLat) * rad;
    var dLng = (bLng - aLng) * rad;
    var s = Math.sin(dLat / 2) * Math.sin(dLat / 2) +
      Math.cos(aLat * rad) * Math.cos(bLat * rad) * Math.sin(dLng / 2) * Math.sin(dLng / 2);
    return 6371 * 2 * Math.atan2(Math.sqrt(s), Math.sqrt(1 - s));
  }

  function kmLabel(km) {
    return km < 10 ? km.toFixed(1) + ' km' : num(Math.round(km)) + ' km';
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
    // A fixed zoom 2 shows a third of the world across a 390 px phone map,
    // while the desktop column shows nearly all of it. Below one z1 world
    // (512 px) the map opens one step further out; above it, zoom 2 already
    // shows more than half and stays as the desktop sees it.
    var mapW = el.mapWrap.clientWidth || window.innerWidth;
    var narrow = mapW < 512;
    state.map = L.map(el.mapWrap, {
      center: [24, 10],
      zoom: narrow ? 1 : 2,
      worldCopyJump: true,
      minZoom: narrow ? 1 : 2,
      maxZoom: 17,
      zoomControl: true,
      attributionControl: true,
    });

    state.map.createPane('bathy');
    state.map.createPane('imagery');
    state.map.createPane('street');
    state.map.createPane('labels');
    // One canvas for every marker, with a fat hit tolerance: a 14px dot still
    // gets a 24px target, and 44px on touch.
    var coarse = window.matchMedia && window.matchMedia('(pointer: coarse)').matches;
    state.renderer = L.canvas({ padding: 0.4, tolerance: coarse ? 15 : 5 });
    // The ocean chart stops at zoom 9 (past that Esri serves "map data not yet
    // available"); from 10 in, the base becomes real imagery, which is the
    // useful thing on a dive: the reef edge and the entry point.
    var labels = 'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places_Alternate/MapServer/tile/{z}/{y}/{x}';
    state.base.ocean = L.layerGroup([
      L.tileLayer(
        'https://server.arcgisonline.com/ArcGIS/rest/services/Ocean/World_Ocean_Base/MapServer/tile/{z}/{y}/{x}',
        { pane: 'bathy', maxZoom: 9, maxNativeZoom: 9, attribution: 'Esri, GEBCO, NOAA, National Geographic' },
      ),
      L.tileLayer(
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}',
        { pane: 'imagery', minZoom: 10, maxNativeZoom: 18, attribution: 'Esri, Maxar, Earthstar Geographics' },
      ),
      L.tileLayer(labels, { pane: 'labels', maxNativeZoom: 19, maxZoom: 17 }),
    ]);
    state.base.street = L.layerGroup([
      L.tileLayer(
        'https://server.arcgisonline.com/ArcGIS/rest/services/World_Street_Map/MapServer/tile/{z}/{y}/{x}',
        { pane: 'street', maxNativeZoom: 18, attribution: 'Esri, HERE, Garmin, © OpenStreetMap contributors' },
      ),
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
        '<a class="pop-link" href="' + esc('/centres/' + row[8] + '-' + row[3]) + '">Open the record</a>'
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
      '<a class="pop-link" href="' + esc('/dive-sites/' + (row[4] || 'XX').toLowerCase() + '/' + row[12] + '-' + row[3]) + '">Open the record</a>'
    );
  }

  function makeMarker(row, kind) {
    var marker = L.circleMarker([row[0], row[1]], {
      radius: 7,
      weight: 2,
      color: '#EAF6F7',
      fillColor: KIND_COLOR[kind],
      fillOpacity: 1,
      renderer: state.renderer,
    });
    marker._row = row;
    marker._kind = kind;
    // The name rides above every point that is drawn on its own. Markers that
    // are folded into a cluster are removed from the map, so Leaflet closes
    // their permanent tooltip too: the label appears exactly at the zoom where
    // a single dot stops being self-explanatory.
    marker.bindTooltip(row[2], {
      permanent: true,
      direction: 'top',
      offset: [0, -6],
      className: 'pin-label',
      opacity: 0.92,
    });
    marker.on('popupopen', function () { marker.setStyle({ color: '#67E0D2', weight: 3 }); });
    marker.on('popupclose', function () { marker.setStyle({ color: '#EAF6F7', weight: 2 }); });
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
        var n = cluster.getChildCount();
        var tier = n < 10 ? '' : n < 200 ? ' cluster-m' : ' cluster-l';
        return L.divIcon({
          html: '<span>' + n.toLocaleString('en-US') + '</span>',
          className: 'cluster' + tier,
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
      bucket.appliedDepth = 'all';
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

    applyDepthFilter();

    var visible = visibleRows(kind).length;
    el.status.textContent =
      visible.toLocaleString('en-US') + ' ' +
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

  function visibleRows(kind) {
    var rows = state.kinds[kind].rows;
    if (kind === 'operators' || state.depth === 'all') return rows;
    return rows.filter(depthOk);
  }

  // The rows the side panel is actually showing: depth band plus the search
  // term. The map is fitted to these, so a filter moves the chart to the
  // answer instead of leaving the diver to hunt for it.
  function matchedRows(kind, q) {
    var rows = state.kinds[kind].rows;
    var matcher = kind === 'operators' ? matchesOperator : matchesSite;
    var out = [];
    for (var i = 0; i < rows.length; i++) {
      if (!depthOk(rows[i])) continue;
      if (q && !matcher(rows[i], q)) continue;
      out.push(rows[i]);
    }
    return out;
  }

  // Fit the chart to the filtered points. One point opens at street level, a
  // handful at regional level, and a worldwide search zooms out until all of
  // them fit. Nothing filtered (no query, no depth band) leaves the camera
  // where the diver put it.
  function fitToMatches(kind) {
    if (kind === 'species') return;
    if (!state.query && state.depth === 'all') return;
    var rows = matchedRows(kind, state.query);
    if (!rows.length) return;
    var bounds = L.latLngBounds(rows.map(function (r) { return [r[0], r[1]]; }));
    if (!bounds.isValid()) return;
    state.map.fitBounds(bounds, {
      padding: [46, 46],
      maxZoom: rows.length === 1 ? 11 : 9,
      animate: true,
    });
  }

  function renderGroups(kind) {
    var rows = state.kinds[kind].rows;
    var visible = visibleRows(kind);
    var groups = countryGroups(visible);
    var shown = state.allGroups ? groups : groups.slice(0, 40);
    var html = shown.map(function (g) {
      return (
        '<button type="button" class="explore-group" data-country="' + esc(g.code) + '" data-kind="' + kind + '">' +
        '<span>' + esc(countryName(g.code)) + '</span>' +
        '<small>' + num(g.count) + '</small>' +
        '</button>'
      );
    }).join('');
    if (!state.allGroups && groups.length > 40) {
      html += '<button type="button" class="explore-more" data-more-groups>Show all ' + groups.length + ' countries</button>';
    }
    el.body.innerHTML = html || '<p class="explore-empty">Nothing in this depth band. Widen it, or clear it.</p>';
    el.status.textContent = groups.length + ' countries · ' + num(visible.length) +
      (state.depth === 'all' ? ' records' : ' records in this depth band') + ' · pick one to zoom';
  }

  function renderSiteResults(kind, q) {
    var rows = state.kinds[kind].rows;
    var matcher = kind === 'operators' ? matchesOperator : matchesSite;
    var hits = [];
    for (var i = 0; i < rows.length; i++) {
      if (!depthOk(rows[i])) continue;
      if (matcher(rows[i], q)) hits.push(i);
    }
    if (!hits.length) {
      el.body.innerHTML = '<p class="explore-empty">Nothing matches “' + esc(q) + '”. Try a country code (IT, US, AU) or part of the name.</p>';
      el.status.textContent = 'No matches';
      return;
    }
    var shown = hits.slice(0, state.limit);
    el.body.innerHTML = shown.map(function (i) {
      var row = rows[i];
      var meta = kind === 'operators'
        ? [countryName(row[4]), (row[5] || '').replace(/_/g, ' ')].filter(Boolean).join(' · ')
        : [countryName(row[4]), row[5], (row[6] || '').replace(/_/g, ' '), depthRange(row[7], row[8])].filter(Boolean).join(' · ');
      return resultRow(kind, i, row[2], meta);
    }).join('') + (hits.length > shown.length
      ? '<button type="button" class="explore-more" data-more>Show ' + num(Math.min(80, hits.length - shown.length)) + ' more</button>'
      : '');
    el.status.textContent = 'Showing ' + num(shown.length) + ' of ' + num(hits.length) + ' matches';
  }

  function renderSpecies(q) {
    var rows = state.species;
    var hits = [];
    var i;
    if (!q) {
      for (i = 0; i < rows.length; i++) {
        if (rows[i][5]) hits.push(i);
      }
      for (i = 0; i < rows.length; i++) {
        if (!rows[i][5]) hits.push(i);
      }
      el.status.textContent = num(rows.length) + ' species in the catalogue · search to filter';
    } else {
      for (i = 0; i < rows.length; i++) {
        if (matchesSpecies(rows[i], q)) hits.push(i);
      }
      el.status.textContent = hits.length
        ? 'Showing ' + num(Math.min(state.limit, hits.length)) + ' of ' + num(hits.length) + ' species'
        : 'No species match “' + q + '”';
    }
    if (!hits.length) {
      el.body.innerHTML = '<p class="explore-empty">No species match “' + esc(q) + '”.</p>';
      return;
    }
    var shown = hits.slice(0, state.limit);
    el.body.innerHTML = shown.map(function (index) {
      var row = rows[index];
      var primary = row[2] || row[1];
      var meta = [(row[2] ? row[1] : ''), row[7]].filter(Boolean).join(' · ') || 'Species';
      return resultRow('species', index, primary, meta);
    }).join('') + (hits.length > shown.length
      ? '<button type="button" class="explore-more" data-more>Show ' + num(Math.min(80, hits.length - shown.length)) + ' more</button>'
      : '');
  }

  function renderNear() {
    var kind = state.tab;
    var list = state.near || [];
    var rows = state.kinds[kind].rows;
    var shown = list.slice(0, state.limit);
    el.body.innerHTML = shown.map(function (hit) {
      var row = rows[hit.i];
      var meta = [
        kmLabel(hit.km),
        kind === 'operators'
          ? (row[5] || '').replace(/_/g, ' ')
          : depthRange(row[7], row[8]),
      ].filter(Boolean).join(' · ');
      return resultRow(kind, hit.i, row[2], meta);
    }).join('') + (list.length > shown.length
      ? '<button type="button" class="explore-more" data-more>Show ' + num(Math.min(80, list.length - shown.length)) + ' more</button>'
      : '');
    el.status.textContent = list.length
      ? num(list.length) + ' nearest from your location'
      : 'Nothing charted near that location.';
  }

  function applyDepthFilter() {
    var kind = state.tab;
    if (kind === 'operators' || kind === 'species') return;
    var bucket = state.kinds[kind];
    if (!bucket.group) return;
    if ((bucket.appliedDepth || 'all') === state.depth) return;
    bucket.group.clearLayers();
    if (state.depth === 'all') {
      bucket.group.addLayers(bucket.markers);
    } else {
      var keep = [];
      for (var i = 0; i < bucket.rows.length; i++) {
        if (depthOk(bucket.rows[i])) keep.push(bucket.markers[i]);
      }
      bucket.group.addLayers(keep);
    }
    bucket.appliedDepth = state.depth;
  }

  function nearMe() {
    if (state.tab === 'species') return;
    if (!navigator.geolocation) {
      el.status.textContent = 'This browser will not share a location. Search by country instead.';
      return;
    }
    var kind = state.tab;
    el.nearBtn.disabled = true;
    el.status.textContent = 'Finding you…';
    navigator.geolocation.getCurrentPosition(
      function (pos) {
        var lat = pos.coords.latitude;
        var lng = pos.coords.longitude;
        var rows = state.kinds[kind].rows;
        var list = [];
        for (var i = 0; i < rows.length; i++) {
          if (!depthOk(rows[i])) continue;
          list.push({ i: i, km: kmBetween(lat, lng, rows[i][0], rows[i][1]) });
        }
        list.sort(function (a, b) { return a.km - b.km; });
        state.near = list.slice(0, 40);
        state.query = '';
        state.limit = 80;
        el.q.value = '';
        renderPanel();
        var box = L.latLngBounds(state.near.slice(0, 10).map(function (hit) {
          return [rows[hit.i][0], rows[hit.i][1]];
        }));
        if (box.isValid()) state.map.fitBounds(box, { padding: [40, 40], maxZoom: 9 });
        el.nearBtn.disabled = false;
      },
      function () {
        el.status.textContent = 'No location shared. Search by country instead.';
        el.nearBtn.disabled = false;
      },
      { timeout: 9000, maximumAge: 60000 },
    );
  }

  function renderPanel() {
    el.detail.hidden = true;
    el.detail.innerHTML = '';
    if (state.tab === 'species') {
      renderSpecies(state.query);
      return;
    }
    if (state.query) renderSiteResults(state.tab, state.query);
    else if (state.near) renderNear();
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
    var primary = row[2] || row[1];
    var secondary = [
      row[2] ? '<i>' + esc(row[1]) + '</i>' : '',
      esc([row[3], row[4]].filter(Boolean).join(' · ')),
    ].filter(Boolean).join(' · ');
    var credit = [row[11], row[12], row[13]].filter(Boolean).join(' · ');
    d.innerHTML =
      '<div class="species-card">' +
      (row[5]
        ? '<figure><img loading="lazy" src="' + esc(row[5]) + '" alt="' + esc(primary) + '"></figure>'
        : '<figure>No photo yet</figure>') +
      '<div class="sc-body">' +
      '<div class="sc-name">' + esc(primary) + '</div>' +
      (secondary ? '<div class="sc-sci">' + secondary + '</div>' : '') +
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
    // Two rows arrived from an open import with a placeholder instead of a
    // name ("a", "inland"). They are not sites and must not reach the map.
    function usable(row) {
      var n = (row[2] || '').trim();
      return n.length > 1 && n.toLowerCase() !== 'inland';
    }
    state.sites = parsed[0].filter(usable);
    state.operators = parsed[1].filter(usable);
    state.species = parsed[2];
    state.meta = parsed[3];
    state.perf = performance.now() - t0;

    state.kinds.dive_site.rows = state.sites.filter(function (r) { return r[9] === 'dive_site'; });
    state.kinds.wreck_registry.rows = state.sites.filter(function (r) { return r[9] === 'wreck_registry'; });
    state.kinds.operators.rows = state.operators;

    var diveCodes = {};
    var wreckCodes = {};
    var international = 0;
    for (var i = 0; i < state.sites.length; i++) {
      var code = state.sites[i][4];
      if (!code || code === 'XX') international++;
      else if (state.sites[i][9] === 'dive_site') diveCodes[code] = 1;
      else wreckCodes[code] = 1;
    }
    var diveCountryCount = Object.keys(diveCodes).length;
    var wreckOnly = Object.keys(wreckCodes).filter(function (c) { return !diveCodes[c]; }).length;

    // 201 countries is sites plus wrecks; say which is which rather than
    // print two different country counts on one screen.
    el.lede.textContent =
      num(state.kinds.dive_site.rows.length) + ' dive sites in ' + diveCountryCount + ' countries, ' +
      num(state.kinds.wreck_registry.rows.length) + ' registry wrecks' +
      (wreckOnly ? ' (' + wreckOnly + ' more countries hold wrecks but no charted site yet)' : '') +
      ', ' + num(state.operators.length) + ' dive centres and ' + num(state.species.length) +
      ' marine species. ' + num(international) + ' records sit in international waters. ' +
      'Search, then open a record on the map.';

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
      state.near = null;
      state.limit = 80;
      state.allGroups = false;
      renderPanel();
      fitToMatches(state.tab);
    });

    var debounce;
    el.q.addEventListener('input', function () {
      clearTimeout(debounce);
      debounce = setTimeout(function () {
        state.query = el.q.value.trim().toLowerCase();
        state.near = null;
        state.limit = 80;
        state.allGroups = false;
        renderPanel();
        fitToMatches(state.tab);
      }, 180);
    });

    el.depthButtons.forEach(function (button) {
      button.addEventListener('click', function () {
        state.depth = button.dataset.depth;
        state.limit = 80;
        state.allGroups = false;
        el.depthButtons.forEach(function (b) {
          b.setAttribute('aria-pressed', b === button ? 'true' : 'false');
        });
        applyDepthFilter();
        renderPanel();
        fitToMatches(state.tab);
      });
    });

    el.nearBtn.addEventListener('click', nearMe);

    el.tabs.forEach(function (button) {
      button.addEventListener('click', function () {
        state.tab = button.dataset.tab;
        state.limit = 80;
        state.allGroups = false;
        state.near = null;
        el.tabs.forEach(function (b) {
          b.setAttribute('aria-pressed', b === button ? 'true' : 'false');
        });
        var spatial = state.tab === 'dive_site' || state.tab === 'wreck_registry';
        el.depthBox.hidden = !spatial;
        el.nearBtn.hidden = state.tab === 'species';
        renderPanel();
        if (state.tab !== 'species') {
          showKind(state.tab);
        }
      });
    });

    el.body.addEventListener('click', function (e) {
      if (e.target.closest('[data-more]')) {
        state.limit += 80;
        renderPanel();
        return;
      }
      if (e.target.closest('[data-more-groups]')) {
        state.allGroups = true;
        renderPanel();
        return;
      }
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
    // The home hero search pill lands here as /explore?q=... and runs through
    // the same client-side filter as the panel search — no endpoint involved.
    var q0 = new URLSearchParams(location.search).get('q');
    if (q0) {
      el.q.value = q0;
      state.query = q0.trim().toLowerCase();
    }
    try {
      await showKind('dive_site');
    } catch (err) {
      el.status.textContent = 'Map rendering failed: ' + err.message;
      return;
    }
    if (state.query) {
      renderPanel();
      fitToMatches(state.tab);
    } else {
      renderGroups('dive_site');
    }
    window.__explore = state;
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', boot);
  } else {
    boot();
  }
})();