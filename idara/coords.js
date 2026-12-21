// Coordinates from a Google Maps link or pasted text. Only what the link itself
// says is trusted: Google's page falls back to a generic city centre.
const ok = (a, b) => { a = +a; b = +b; return Math.abs(a) <= 85 && Math.abs(b) <= 180 && (a || b) ? { lat: a, lng: b } : null; };
const NUM = '(-?\\d{1,3}\\.\\d+)';
export function parseCoords(input) {
  let s = String(input || '').replace(/[٠-٩]/g, d => '٠١٢٣٤٥٦٧٨٩'.indexOf(d)).replace(/٫/g, '.').replace(/،/g, ',');
  try { s = decodeURIComponent(s.replace(/\+/g, ' ')); } catch { /* keep as is */ }
  const pins = [...s.matchAll(new RegExp('!3d' + NUM + '!4d' + NUM, 'g'))];
  if (pins.length) return ok(pins.at(-1)[1], pins.at(-1)[2]);
  let m = s.match(new RegExp('[?&](?:q|query|ll|destination|daddr|center|sll)=(?:loc:)?\\s*' + NUM + '\\s*,\\s*' + NUM))
    || s.match(new RegExp('/(?:search|place|dir)/[^@]*?' + NUM + '\\s*,\\s*' + NUM))
    || s.match(new RegExp('^\\s*\\(?' + NUM + '\\s*,\\s*' + NUM + '\\)?\\s*$'));
  if (m) return ok(m[1], m[2]);
  m = s.match(/(?:ftid=|!1s)(0x[0-9a-f]{12,16}):0x[0-9a-f]+/i);
  if (m) { const c = fromCell(BigInt(m[1])); return c && { ...c, approx: true }; } // the id can sit off the pin
  m = s.match(new RegExp('@' + NUM + ',' + NUM)); // map view, not the pin: last resort
  return m ? { ...ok(m[1], m[2]), approx: true } : null;
}
// The first half of a Google place id is an S2 cell id: decode its centre.
export function fromCell(id) {
  const IJ = [[0, 1, 3, 2], [0, 2, 3, 1], [3, 2, 0, 1], [3, 1, 0, 2]], TURN = [1, 0, 0, 3];
  const face = Number(id >> 61n);
  if (face > 5) return null;
  let o = face & 1, i = 0, j = 0;
  for (let k = 59n; k >= 1n; k -= 2n) {
    const p = Number((id >> k) & 3n), ij = IJ[o][p];
    i = i * 2 + (ij >> 1); j = j * 2 + (ij & 1); o ^= TURN[p];
  }
  const uv = x => { const s = (x + 0.5) / 2 ** 30; return s >= 0.5 ? (4 * s * s - 1) / 3 : (1 - 4 * (1 - s) ** 2) / 3; };
  const u = uv(i), v = uv(j);
  const [x, y, z] = [[1, u, v], [-u, 1, v], [-u, -v, 1], [-1, -v, -u], [v, -1, -u], [v, u, -1]][face];
  const deg = 180 / Math.PI;
  return ok((Math.atan2(z, Math.hypot(x, y)) * deg).toFixed(6), (Math.atan2(y, x) * deg).toFixed(6));
}
