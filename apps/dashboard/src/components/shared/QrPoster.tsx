import { useEffect, useState } from "react";
import QRCode from "qrcode";
import { Printer } from "lucide-react";
import { Button } from "@/components/ui/button";

/** Where the codes point when the host is not configured yet. It must be the
 * installable app, not the dashboard: `/waiver/:slug` is a Flutter route behind
 * the app's hash routing. Swap it for `https://benthyo.com` when that domain
 * exists. */
const PUBLIC_WEB_URL =
  (import.meta.env.VITE_PUBLIC_WEB_URL as string | undefined) ??
  "https://benthyo-app.pages.dev";

/**
 * The poster a centre prints and leaves on the counter. The code opens the
 * centre's waiver, so a guest can sign on their phone while their kit is being
 * checked. Deliberately self-contained: the printed sheet carries its own
 * colours and does not depend on the dashboard theme.
 */
export function QrPoster({ slug, name }: { slug: string; name: string }) {
  const url = `${PUBLIC_WEB_URL}/#/waiver/${slug}`;
  const [qr, setQr] = useState<string | null>(null);

  useEffect(() => {
    let alive = true;
    QRCode.toDataURL(url, { margin: 1, width: 720, color: { dark: "#00161D", light: "#F1FBFF" } })
      .then((data) => alive && setQr(data))
      .catch(() => alive && setQr(null));
    return () => {
      alive = false;
    };
  }, [url]);

  function print() {
    if (!qr) return;
    const w = window.open("", "_blank", "width=860,height=1140");
    if (!w) return;
    w.document.write(posterHtml(name, url, qr));
    w.document.close();
    w.focus();
    w.print();
  }

  return (
    <div className="space-y-4">
      <div className="mx-auto w-full max-w-sm border border-border bg-[#00161D] p-8 text-center text-[#EAF6F7]">
        <p className="font-display text-xs tracking-[0.3em] text-[#67E0D2]">
          BENTHYO
        </p>
        <h3 className="mt-4 font-display text-3xl leading-none">
          Sign our waiver
        </h3>
        <p className="mt-2 text-sm text-[#A9C7CA]">{name}</p>
        <div className="mx-auto mt-6 w-52 bg-[#F1FBFF] p-3">
          {qr ? (
            <img src={qr} alt={`Waiver QR code: ${url}`} className="w-full" />
          ) : (
            <div className="aspect-square w-full animate-pulse bg-[#E6F8FF]" />
          )}
        </div>
        <p className="mt-6 text-sm leading-snug text-[#A9C7CA]">
          Scan with your camera to sign before you dive.
        </p>
        <p className="mt-2 break-all text-xs text-[#FF7A55]">{url}</p>
      </div>
      <Button variant="outline" onClick={print} disabled={!qr}>
        <Printer className="mr-2 h-4 w-4" />
        Print poster
      </Button>
    </div>
  );
}

function posterHtml(name: string, url: string, qr: string): string {
  return `<!doctype html><html><head><meta charset="utf-8"><title>${escapeHtml(
    name,
  )} - waiver poster</title>
<style>
  @page { size: A4 portrait; margin: 0; }
  * { box-sizing: border-box; }
  body { margin: 0; font-family: "Plus Jakarta Sans", system-ui, sans-serif; background: #00161D; color: #EAF6F7; }
  .sheet { width: 210mm; height: 297mm; padding: 24mm; display: flex; flex-direction: column;
    align-items: center; justify-content: center; text-align: center; }
  .brand { font-family: "Plus Jakarta Sans", system-ui, sans-serif; letter-spacing: 0.35em; font-size: 16px; color: #67E0D2; }
  h1 { font-family: "Plus Jakarta Sans", system-ui, sans-serif; font-weight: 600; font-size: 72px; line-height: 1; margin: 24px 0 8px; text-transform: uppercase; }
  h2 { font-size: 20px; font-weight: 500; color: #A9C7CA; margin: 0 0 40px; }
  .qr { background: #F1FBFF; padding: 16px; width: 120mm; height: 120mm; }
  .qr img { width: 100%; height: 100%; display: block; }
  .hint { font-size: 20px; color: #A9C7CA; margin-top: 32px; }
  .link { font-size: 16px; color: #FF7A55; margin-top: 12px; word-break: break-all; }
</style></head>
<body><div class="sheet">
  <p class="brand">BENTHYO</p>
  <h1>Sign our waiver</h1>
  <h2>${escapeHtml(name)}</h2>
  <div class="qr"><img src="${qr}" alt=""></div>
  <p class="hint">Scan with your camera to sign before you dive.</p>
  <p class="link">${escapeHtml(url)}</p>
</div></body></html>`;
}

function escapeHtml(value: string): string {
  return value.replace(
    /[&<>"']/g,
    (c) =>
      ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]!,
  );
}
