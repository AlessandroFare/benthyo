# Fix: A blank white page while the web app boots

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/flutter-web-loading-progress
- **Needs new dependency**: none

## Why

On the web build the first paint waits for `main.dart.js` and CanvasKit, so a cold visitor stares at an empty white page for several seconds and cannot tell a slow load from a broken site. A static mark and a real progress bar in `index.html` show before any of that downloads and disappear when Flutter mounts.

## Where

`web/index.html:42-52` — the body holds only the bootstrap script and a comment:

```html
<!-- web/index.html:42-52 — current -->
<body>
  <!--
    You can customize the "flutter_bootstrap.js" script.
    ...
  -->
  <script src="flutter_bootstrap.js" async></script>
</body>
```

`web/style.css` and `web/flutter_bootstrap.js` do not exist yet. The head has no stylesheet link.

## The fix

1. Add a stylesheet link in the head, next to the other `<link>` tags:

```html
<link rel="stylesheet" href="style.css" />
```

2. Replace the body with the splash plus the bootstrap script:

```html
<body>
  <div id="boot-splash" role="status" aria-label="Loading Benthyo">
    <img src="icons/Icon-192.png" width="72" height="72" alt="" />
    <div class="progress-container">
      <div class="progress-bar"></div>
    </div>
  </div>

  <script src="flutter_bootstrap.js" async></script>
</body>
```

3. New file `web/style.css`:

```css
body {
  display: flex;
  justify-content: center;
  align-items: center;
  height: 100vh;
  margin: 0;
  background-color: #041820;
}

#boot-splash {
  display: flex;
  flex-direction: column;
  align-items: center;
  gap: 24px;
}

#boot-splash img {
  border-radius: 16px;
}

.progress-container {
  width: 120px;
  height: 6px;
  background-color: #07242f;
  border-radius: 8px;
  overflow: hidden;
}

.progress-bar {
  height: 100%;
  width: 0;
  background-color: #ff7a55;
  transition: width 0.4s ease;
}
```

4. New file `web/flutter_bootstrap.js`:

```js
{{flutter_js}}
{{flutter_build_config}}

const bar = document.querySelector('.progress-bar');
const setProgress = (pct) => {
  if (bar) bar.style.width = pct + '%';
};

setProgress(20); // bootstrap script running

_flutter.loader.load({
  onEntrypointLoaded: async function (engineInitializer) {
    setProgress(50); // main.dart.js parsed
    const appRunner = await engineInitializer.initializeEngine();
    setProgress(80); // engine ready
    await appRunner.runApp();
    document.getElementById('boot-splash')?.remove();
  },
});
```

## Steps

1. Edit `web/index.html`: add the stylesheet link in the head, replace the body exactly as above.
2. Create `web/style.css` exactly as above.
3. Create `web/flutter_bootstrap.js` exactly as above.
4. Run `flutter build web --release` and open `build/web/index.html` from a local static server.

## Check it

- `flutter build web --release` succeeds.
- `grep -c "boot-splash" web/index.html` → 1.
- `grep -c "progress-bar" web/flutter_bootstrap.js` → 2.
- `grep -c "background-color: #041820" web/style.css` → 1.
- In the built output, `grep -c "onEntrypointLoaded" build/web/flutter_bootstrap.js` → 1 (the placeholders were substituted, not left raw).
- Manual: throttle to Slow 4G, open the page: the dark page with the mark and the bar appears immediately, the bar steps 20 → 50 → 80, then the app replaces it. The splash is gone, not sitting behind the canvas.

## Don't touch

- The `<head>` meta tags, manifest, passkeys bundle and icons.
- `web/icons/*`, `web/favicon.png`: the splash uses the existing 192 px icon.
- No animated background or large image in the splash (the article's warning).
- No new dependency.

## STOP if

- `web/flutter_bootstrap.js` already exists (merge instead of overwriting and report).
- The build leaves `{{flutter_js}}` literal in the output (the Flutter version changed the placeholder; report).
- A check fails twice.

## When you're done

The web page shows the mark and an honest progress bar while Flutter boots. Open the site with a cold cache.
