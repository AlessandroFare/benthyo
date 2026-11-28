/* 3D seafloor: /relief?lat=&lng=&name=&depth=&z=
 *
 * A tilted MapLibre chart of the terrain around one record. The terrain comes
 * from the free Mapzen "terrarium" elevation tiles on AWS: they carry ocean
 * bathymetry (ETOPO1), not just land, which is what makes a seafloor view
 * possible without a key. Around a single dive site the grid is coarse (~1 km),
 * so the camera sits at regional zoom: the shelf, the wall and the drop-off
 * read, the metre-scale reef does not.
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
  var zoom = n('z', 8.6);
  var name = (params.get('name') || 'Dive site').slice(0, 80);
  var depth = params.get('depth');
  var kind = params.get('kind') || '';

  document.title = name + ' in 3D — Benthyo';
  document.getElementById('relief-name').textContent = name;
  if (depth) {
    document.getElementById('relief-meta').textContent =
      'Seafloor around the entry point · ' + (kind ? kind + ' · ' : '') + 'max depth ' + depth + ' m';
  }

  var TERRAIN = 'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png';
  var OCEAN = 'https://server.arcgisonline.com/ArcGIS/rest/services/Ocean/World_Ocean_Base/MapServer/tile/{z}/{y}/{x}';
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
    pitch: 62,
    bearing: -18,
    maxPitch: 85,
    minZoom: 2,
    maxZoom: 13.5,
    antialias: true,
    attributionControl: false,
    style: {
      version: 8,
      sources: {
        seafloor: {
          type: 'raster-dem',
          tiles: [TERRAIN],
          encoding: 'terrarium',
          tileSize: 256,
          maxzoom: 15,
        },
        ocean: {
          type: 'raster',
          tiles: [OCEAN],
          tileSize: 256,
          maxzoom: 9,
        },
      },
      layers: [
        { id: 'ground', type: 'background', paint: { 'background-color': '#04161c' } },
        // The Esri ocean chart is a flat picture; at low opacity it tints the
        // relief without hiding the hillshade that makes the shape readable.
        { id: 'ocean', type: 'raster', source: 'ocean', paint: { 'raster-opacity': 0.42 } },
        {
          id: 'relief',
          type: 'hillshade',
          source: 'seafloor',
          paint: {
            'hillshade-exaggeration': 0.55,
            'hillshade-shadow-color': '#021016',
            'hillshade-highlight-color': '#8fe3dc',
            'hillshade-accent-color': '#0b3a46',
          },
        },
      ],
      sky: {
        'sky-color': '#062129',
        'horizon-color': '#123f49',
        'fog-color': '#04161c',
        'sky-horizon-blend': 0.6,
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

  map.on('load', function () {
    map.setTerrain({ source: 'seafloor', exaggeration: EXAGGERATION });
    map.addControl(new maplibregl.NavigationControl({ visualizePitch: true }), 'bottom-right');

    var marker = new maplibregl.Marker({ color: '#7ad6d0', scale: 1.1 })
      .setLngLat([lng, lat])
      .addTo(map);
    marker.setPopup(
      new maplibregl.Popup({ offset: 22, closeButton: false })
        .setHTML('<b>' + escapeHtml(name) + '</b>' + (depth ? '<br />max depth ' + escapeHtml(depth) + ' m' : '')),
    );

    // A short fly-in tells the eye that this is a surface, not a picture.
    map.flyTo({ center: [lng, lat], zoom: zoom + 0.7, duration: 2200, essential: true });
  });

  document.getElementById('relief-level').addEventListener('click', function () {
    map.easeTo({ pitch: 68, bearing: -24, zoom: zoom, duration: 900 });
  });
  document.getElementById('relief-top').addEventListener('click', function () {
    map.easeTo({ pitch: 0, bearing: 0, zoom: zoom + 0.8, duration: 900 });
  });

  function escapeHtml(v) {
    return String(v).replace(/[&<>"']/g, function (c) {
      return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c];
    });
  }
})();