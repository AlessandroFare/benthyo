# Fix: A shared web link shows as a bare URL

> Follow the steps in order. Run every check. If anything in "STOP if"
> happens, stop and report instead of improvising.

- **Link**: https://flutterpro.design/details/md/flutter-web-og-image
- **Needs new dependency**: none

## Why

Someone pastes the app link into WhatsApp, Slack or X and gets a naked URL. A handful of Open Graph and X tags turns it into a card with the name, a sentence and the 1200×630 brand image.

## Where

`web/index.html:17-19` has a title and description but no Open Graph tags:

```html
<!-- web/index.html:17-19 — current -->
  <meta name="description" content="Dive deeper. Track species, explore sites, and log your underwater encounters with Benthyo.">
  <meta name="theme-color" content="#0F2238">
```

The repo already has a 1200×630 brand image at `brand/generated/social/og-image.png` (verified 1200×630). The mobile web folder has no `og-image.png`.

## The fix

1. Copy the brand image into the app's web root:

```powershell
Copy-Item ..\..\brand\generated\social\og-image.png web\og-image.png
```

(From `apps/mobile`; on macOS/Linux `cp ../../brand/generated/social/og-image.png web/og-image.png`.)

2. Add these tags in `web/index.html` immediately after the existing `<meta name="description">`:

```html
  <!-- Open Graph -->
  <meta property="og:site_name" content="Benthyo">
  <meta property="og:title" content="Benthyo — dive deeper">
  <meta property="og:description" content="Track species, explore dive sites, and log your underwater encounters with Benthyo.">
  <meta property="og:image" content="https://benthyo-app.pages.dev/og-image.png">
  <meta property="og:image:width" content="1200">
  <meta property="og:image:height" content="630">
  <meta property="og:url" content="https://benthyo-app.pages.dev/">
  <meta property="og:type" content="website">

  <!-- X / Twitter -->
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="Benthyo — dive deeper">
  <meta name="twitter:description" content="Track species, explore dive sites, and log your underwater encounters with Benthyo.">
  <meta name="twitter:image" content="https://benthyo-app.pages.dev/og-image.png">
```

## Steps

1. Copy `brand/generated/social/og-image.png` to `web/og-image.png`.
2. Insert the block above in `web/index.html` after the `description` meta.
3. Leave the title, manifest, icons and passkeys script alone.

## Check it

- `grep -c "og:image" web/index.html` → 1.
- `grep -c "twitter:card" web/index.html` → 1.
- The image exists: `Get-Item web/og-image.png` (87 KB or 36 KB depending on the source) and its PNG header is 1200×630.
- `grep -c "og-image.png" web/index.html` → 2 (og and twitter share the absolute URL).
- Manual after deploy: paste `https://benthyo-app.pages.dev/` into a chat and check the card shows the image, not a grey box. If the platform cached the old link, append `?v=1` to the URL you paste.

## Don't touch

- `web/manifest.json`, the favicons and the passkeys bundle.
- The Dart app: Open Graph is read by crawlers from the static `index.html` only.
- Do not use a relative `og:image`; crawlers ignore it.

## STOP if

- `brand/generated/social/og-image.png` is not 1200×630 (report the size; do not stretch it by hand).
- The `description` meta is no longer where the quote says.
- A check fails twice.

## When you're done

A shared link shows a preview card with the brand image. Paste the app URL into a chat.
