import QRCode from 'qrcode';

// The counter poster the phone app draws in qr.dart: a dark card with the shop's mark, its name,
// the QR on a white tile, a "Scan to shop" pill and the address in full. Composed here at 4x so a
// seller can print it, not just show a bare code.
const W = 300;      // poster width in CSS px, as the phone app draws it
const SCALE = 4;    // 1200 px wide PNG
const PAD = { top: 28, right: 22, bottom: 24, left: 22 };

export interface PosterInput {
  name: string;
  url: string;
  logoUrl?: string | null;
  color: string; // the shop's brand colour, already a #rrggbb
}

const round = (c: CanvasRenderingContext2D, x: number, y: number, w: number, h: number, r: number) => {
  c.beginPath();
  c.moveTo(x + r, y);
  c.arcTo(x + w, y, x + w, y + h, r);
  c.arcTo(x + w, y + h, x, y + h, r);
  c.arcTo(x, y + h, x, y, r);
  c.arcTo(x, y, x + w, y, r);
  c.closePath();
};

const loadImage = (src: string) => new Promise<HTMLImageElement | null>((resolve) => {
  const img = new Image();
  img.crossOrigin = 'anonymous';
  img.onload = () => resolve(img);
  img.onerror = () => resolve(null);
  img.src = src;
});

// Wraps to at most two lines, then ellipsises, the way the phone app does with maxLines: 2.
function wrap(c: CanvasRenderingContext2D, text: string, max: number, font: string) {
  c.font = font;
  const words = text.split(/\s+/).filter(Boolean);
  const lines: string[] = [];
  let line = '';
  for (const w of words) {
    const next = line ? `${line} ${w}` : w;
    if (c.measureText(next).width <= max) { line = next; continue; }
    if (line) lines.push(line);
    line = w;
  }
  if (line) lines.push(line);
  if (lines.length <= 2) return lines;
  const second = lines[1];
  let cut = second;
  while (cut.length > 1 && c.measureText(`${cut}…`).width > max) cut = cut.slice(0, -1);
  return [lines[0], `${cut}…`];
}

export async function posterDataUrl({ name, url, logoUrl, color }: PosterInput): Promise<string> {
  // the context is already scaled, so sizes stay in CSS px
  const font = (size: number, weight = 600) => `${weight} ${size}px Inter, system-ui, -apple-system, sans-serif`;
  const bare = url.replace(/^https?:\/\//, '');
  const slash = bare.indexOf('/');
  const host = slash < 0 ? bare : bare.slice(0, slash);
  const path = slash < 0 ? '' : bare.slice(slash);

  // Measure first so the card ends where the content ends, like the phone's min-size column.
  const probe = document.createElement('canvas').getContext('2d')!;
  const nameLines = wrap(probe, name || 'Your shop', W - PAD.left - PAD.right, font(20, 700));
  const bodyH = 72 + 12 + nameLines.length * 26 + 20 + (200 + 32) + 20 + 34 + 12 + (path ? 16 + 2 + 14 : 14);
  const H = Math.round(PAD.top + bodyH + PAD.bottom);

  const canvas = document.createElement('canvas');
  canvas.width = W * SCALE;
  canvas.height = H * SCALE;
  const c = canvas.getContext('2d')!;
  c.scale(SCALE, SCALE);

  // card
  c.fillStyle = '#141414';
  round(c, 0, 0, W, H, 22);
  c.fill();

  const cx = W / 2;
  let y = PAD.top;

  // mark: the logo, or the shop's first letter on the brand colour
  const logo = logoUrl ? await loadImage(logoUrl) : null;
  c.save();
  c.beginPath();
  c.arc(cx, y + 36, 36, 0, Math.PI * 2);
  c.clip();
  c.fillStyle = color;
  c.fillRect(cx - 36, y, 72, 72);
  if (logo) {
    c.drawImage(logo, cx - 36, y, 72, 72);
  } else {
    c.fillStyle = '#141414';
    c.font = font(30, 700);
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.fillText((name || 'S').trim().charAt(0).toUpperCase(), cx, y + 37);
  }
  c.restore();
  y += 72 + 12;

  // shop name
  c.fillStyle = '#FFFFFF';
  c.font = font(20, 700);
  c.textAlign = 'center';
  c.textBaseline = 'top';
  for (const line of nameLines) { c.fillText(line, cx, y); y += 26; }
  y += 20 - 6;

  // QR on its white tile
  const qrSide = 200;
  c.fillStyle = '#FFFFFF';
  round(c, cx - qrSide / 2 - 16, y, qrSide + 32, qrSide + 32, 12);
  c.fill();
  const qrUrl = await QRCode.toDataURL(url, { margin: 0, width: qrSide * SCALE, color: { dark: '#141414', light: '#FFFFFF' } });
  const qrImg = await loadImage(qrUrl);
  if (qrImg) c.drawImage(qrImg, cx - qrSide / 2, y + 16, qrSide, qrSide);
  y += qrSide + 32 + 20;

  // "Scan to shop"
  c.font = font(13, 700);
  const label = 'Scan to shop';
  const pillW = c.measureText(label).width + 36;
  c.fillStyle = color;
  round(c, cx - pillW / 2, y, pillW, 34, 12);
  c.fill();
  c.fillStyle = '#FFFFFF';
  c.textBaseline = 'middle';
  c.fillText(label, cx, y + 18);
  y += 34 + 12;

  // the address, whole: host then path
  c.textBaseline = 'top';
  c.font = font(11, 600);
  c.fillStyle = 'rgba(255,255,255,.72)';
  c.fillText(host, cx, y);
  if (path) {
    c.font = font(10, 500);
    c.fillStyle = 'rgba(255,255,255,.56)';
    c.fillText(path, cx, y + 16);
  }

  return canvas.toDataURL('image/png');
}

// A logo from another origin taints the canvas; the poster then falls back to the first letter.
export async function posterWithFallback(input: PosterInput): Promise<string> {
  try {
    return await posterDataUrl(input);
  } catch {
    return posterDataUrl({ ...input, logoUrl: null });
  }
}
