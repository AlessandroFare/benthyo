/* 3D view: /relief?lat=&lng=&name=&depth=&kind=&z=&mode=
 *
 * Two views of the same place, both tilted and both free (no API key):
 *   real     — Esri World Imagery, the actual satellite coastline, draped on
 *              the terrain. This is "what the place looks like".
 *   seafloor — Esri Ocean Base plus a strong hillshade of the Mapzen
 *              "terrarium" elevation tiles, which carry ocean bathymetry
 *              (ETOPO1). This is "what the bottom does".
 *
 * The bathymetry grid is coarse (~1.8 km), so at site zoom the shelf and the
 * drop-off read while metre-scale reef detail does not; the satellite view
 * carries the detail above the waterline.
 */
(function () {
  'use strict';

  var params = new URLSearchParams(location.search);
  var n = function (key, fallback) {
    var v = parseFloat(params.get(key));
    return isFinite(v) ? v : fallback;
  };
  var lat = n('lat', 38.7);
  var lng = n('lng', 13.19);
  // Two scales, because the data has two scales: the satellite photograph
  // carries the coast at site zoom, the bathymetry grid (~1.8 km) only reads
  // at regional zoom. Switching mode moves the camera accordingly.
  var REAL_ZOOM = 12.8;
  var SEA_ZOOM = 9.8;
  var zoom = Math.min(Math.max(n('z', REAL_ZOOM), 2), 16);
  var name = (params.get('name') || 'Dive site').slice(0, 80);
  var depth = params.get('depth');
  var kind = params.get('kind') || '';
  var mode = params.get('mode') === 'seafloor' ? 'seafloor' : 'real';
  if (mode === 'seafloor') zoom = SEA_ZOOM;

  document.title = name + ' in 3D — Benthyo';
  document.getElementById('relief-name').textContent = name;

  var meta = document.getElementById('relief-meta');
  var eyebrow = document.getElementById('relief-eyebrow');
  var depthBar = document.getElementById('relief-depth');
  var modeButtons = Array.prototype.slice.call(
    document.querySelectorAll('.relief-modes [data-mode]'),
  );

  function setCopy() {
    var bits = [];
    if (kind) bits.push(kind);
    if (depth) bits.push('max depth ' + depth + ' m');
    var suffix = bits.length ? ' · ' + bits.join(' · ') : '';
    if (mode === 'real') {
      eyebrow.textContent = 'The site in 3D';
      meta.textContent = 'Satellite view of the real coastline' + suffix;
    } else {
      eyebrow.textContent = 'Seafloor relief';
      meta.textContent = 'The shelf and the drop-off around the entry' + suffix;
    }
    depthBar.hidden = mode !== 'seafloor';
    modeButtons.forEach(function (b) {
      b.setAttribute('aria-pressed', b.dataset.mode === mode ? 'true' : 'false');
    });
  }
  setCopy();

  var TERRAIN = 'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png';
  var IMAGERY = 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
  var OCEAN = 'https://server.arcgisonline.com/ArcGIS/rest/services/Ocean/World_Ocean_Base/MapServer/tile/{z}/{y}/{x}';
  var LABELS = 'https://server.arcgisonline.com/ArcGIS/rest/services/Reference/World_Boundaries_and_Places_Alternate/MapServer/tile/{z}/{y}/{x}';
  var EXAGGERATION = 2.4;

  function showFail() {
    document.body.insertAdjacentHTML(
      'beforeend',
      '<div class="relief-fail"><b>This browser cannot draw the 3D view.</b>' +
        '<span>Open the site on the 2D chart instead: <a href="/explore">the chart</a>.</span></div>',
    );
  }

  if (!window.maplibregl) {
    showFail();
    return;
  }

  var map;
  try {
    map = new maplibregl.Map({
      container: 'map',
      center: [lng, lat],
      zoom: zoom,
      pitch: 58,
      bearing: -18,
      maxPitch: 85,
      minZoom: 2,
      maxZoom: 16.5,
      antialias: true,
      attributionControl: false,
      style: {
        version: 8,
        sources: {
          terrain: {
            type: 'raster-dem',
            tiles: [TERRAIN],
            encoding: 'terrarium',
            tileSize: 256,
            maxzoom: 15,
          },
          // A second DEM for the hillshade: sharing one source with the
          // terrain makes MapLibre trade quality between the two.
          reliefDem: {
            type: 'raster-dem',
            tiles: [TERRAIN],
            encoding: 'terrarium',
            tileSize: 256,
            maxzoom: 15,
          },
          imagery: {
            type: 'raster',
            tiles: [IMAGERY],
            tileSize: 256,
            maxzoom: 18,
          },
          ocean: {
            type: 'raster',
            tiles: [OCEAN],
            tileSize: 256,
            maxzoom: 9,
          },
          labels: {
            type: 'raster',
            tiles: [LABELS],
            tileSize: 256,
            maxzoom: 13,
          },
        },
        layers: [
          { id: 'ground', type: 'background', paint: { 'background-color': '#04161c' } },
          // Real view: the satellite photograph is the surface.
          { id: 'imagery', type: 'raster', source: 'imagery' },
          // Seafloor view: the Esri ocean chart, which stops at zoom 9 and is
          // stretched from there, under a strong hillshade.
          {
            id: 'ocean',
            type: 'raster',
            source: 'ocean',
            layout: { visibility: 'none' },
            paint: { 'raster-opacity': 0.45 },
          },
          // A deep-water veil between the chart and the hillshade: without it
          // the relief washes out to a pale grey.
          {
            id: 'deep',
            type: 'background',
            paint: {
              'background-color': '#04252f',
              'background-opacity': 0,
            },
          },
          {
            id: 'relief',
            type: 'hillshade',
            source: 'reliefDem',
            paint: {
              'hillshade-exaggeration': 0.22,
              'hillshade-shadow-color': '#0a1a20',
              'hillshade-highlight-color': '#ffffff',
              'hillshade-accent-color': '#1d4a52',
            },
          },
          // Place names, so the tilt still reads as a map and not a photo.
          {
            id: 'labels',
            type: 'raster',
            source: 'labels',
            paint: { 'raster-opacity': 0.72 },
          },
        ],
        sky: {
          'sky-color': '#0b2f3a',
          'horizon-color': '#7fb8c2',
          'fog-color': '#0a2833',
          'sky-horizon-blend': 0.5,
        },
      },
    });
  } catch (e) {
    showFail();
    return;
  }

  map.on('error', function (e) {
    // A missing tile is normal at the edge of the world; only a style failure
    // should reach the diver.
    if (e && e.error && /style/i.test(e.error.message || '')) console.warn(e.error.message);
  });

  var applied = false;

  function applyMode(next) {
    var previous = mode;
    mode = next === 'seafloor' ? 'seafloor' : 'real';
    if (!map.getLayer('imagery')) return;
    map.setLayoutProperty('imagery', 'visibility', mode === 'real' ? 'visible' : 'none');
    map.setLayoutProperty('ocean', 'visibility', mode === 'real' ? 'none' : 'visible');
    map.setPaintProperty('deep', 'background-opacity', mode === 'real' ? 0 : 0.45);
    if (mode === 'real') {
      map.setPaintProperty('relief', 'hillshade-exaggeration', 0.22);
      map.setPaintProperty('relief', 'hillshade-shadow-color', '#0a1a20');
      map.setPaintProperty('relief', 'hillshade-highlight-color', '#ffffff');
      map.setPaintProperty('relief', 'hillshade-accent-color', '#1d4a52');
    } else {
      map.setPaintProperty('relief', 'hillshade-exaggeration', 0.55);
      map.setPaintProperty('relief', 'hillshade-shadow-color', '#01080c');
      map.setPaintProperty('relief', 'hillshade-highlight-color', '#63d8cf');
      map.setPaintProperty('relief', 'hillshade-accent-color', '#082830');
    }
    // The bathymetry grid cannot show a reef; the photograph cannot show the
    // bottom. Each mode opens at the scale its data supports.
    if (applied && previous !== mode) {
      map.easeTo({
        center: [lng, lat],
        zoom: mode === 'real' ? REAL_ZOOM : SEA_ZOOM,
        pitch: mode === 'real' ? 58 : 46,
        duration: 1400,
      });
    }
    applied = true;
    setCopy();
  }

  modeButtons.forEach(function (button) {
    button.addEventListener('click', function () {
      applyMode(button.dataset.mode);
    });
  });

  map.on('load', function () {
    map.setTerrain({ source: 'terrain', exaggeration: EXAGGERATION });
    map.addControl(new maplibregl.NavigationControl({ visualizePitch: true }), 'bottom-right');
    applyMode(mode);

    var marker = new maplibregl.Marker({ color: '#7ad6d0', scale: 1.1 })
      .setLngLat([lng, lat])
      .addTo(map);
    marker.setPopup(
      new maplibregl.Popup({ offset: 22, closeButton: false })
        .setHTML('<b>' + escapeHtml(name) + '</b>' + (depth ? '<br />max depth ' + escapeHtml(depth) + ' m' : '')),
    );

    // A short fly-in tells the eye that this is a surface, not a picture.
    map.flyTo({ center: [lng, lat], zoom: zoom + 0.4, duration: 2000, essential: true });
  });

  document.getElementById('relief-level').addEventListener('click', function () {
    map.easeTo({ pitch: 68, bearing: -24, zoom: map.getZoom(), duration: 900 });
  });
  document.getElementById('relief-top').addEventListener('click', function () {
    map.easeTo({ pitch: 0, bearing: 0, zoom: map.getZoom() + 0.8, duration: 900 });
  });

  function escapeHtml(v) {
    return String(v).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
})();
