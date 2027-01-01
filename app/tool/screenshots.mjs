// Screenshots of the Flutter web build at iPhone size, for design review in CI.
// Usage: node screenshots.mjs <base-url> <output-dir>
// (run from a folder where `npm i playwright` was done)
import { chromium, devices } from 'playwright';
import { mkdirSync } from 'node:fs';

const base = process.argv[2] ?? 'http://localhost:8080';
const out = process.argv[3] ?? 'screenshots';
mkdirSync(out, { recursive: true });

// [file name, route, wait ms after load, scroll steps (px) to capture after the first shot]
const shots = [
  ['01-home', '/', 9000, [650, 1300, 1950, 2600, 3250]],
  ['02-search-restaurants', '/search?cat=restaurant', 6000, []],
  ['03-map', '/map', 10000, []],
  ['04-place', '/place/a8dd268f-dee5-4b49-a264-fbfe691499f7', 8000, [650, 1300, 1950]],
  ['05-place-no-photos', '/place/mulino-yarmouk', 8000, []],
  ['06-trips', '/account/saved', 6000, []],
  ['07-review', '/review', 6000, []],
  ['08-account', '/account', 6000, [600]],
  ['09-auth', '/auth', 6000, []],
  ['10-ask', '/ask', 6000, []],
  ['11-search-open-now', '/search?open=1', 6000, []],
  ['12-settings', '/account/settings', 6000, []],
  ['13-levels', '/account/levels', 6000, []],
];
// The same screens again in dark mode (the app follows the system appearance).
const darkShots = ['01-home', '03-map', '04-place', '06-trips', '07-review', '08-account', '10-ask', '12-settings'];

const device = devices['iPhone 13'];
// Flutter web divides wheel deltas by the pixel ratio; scale them back up.
const dpr = device.deviceScaleFactor;
const browser = await chromium.launch();

for (const scheme of ['light', 'dark']) {
  const context = await browser.newContext({ ...device, locale: 'ar-IQ', colorScheme: scheme });
  const page = await context.newPage();
  page.on('pageerror', (e) => console.log('pageerror:', e.message));
  const list = scheme === 'light'
    ? shots
    : shots.filter(([n]) => darkShots.includes(n)).map(([n, r, w]) => [`dark-${n}`, r, w, []]);

  for (const [name, route, wait, scrolls] of list) {
    try {
      await page.goto(`${base}/#${route}`, { waitUntil: 'load', timeout: 60000 });
      await page.waitForTimeout(wait);
      await page.screenshot({ path: `${out}/${name}.png` });
      let total = 0;
      for (const [i, y] of scrolls.entries()) {
        await page.mouse.move(195, 420);
        await page.mouse.wheel(0, (y - total) * dpr);
        total = y;
        await page.waitForTimeout(2500);
        await page.screenshot({ path: `${out}/${name}-${i + 2}.png` });
      }
      console.log('ok', name);
    } catch (e) {
      console.log('failed', name, e.message);
    }
  }
  await context.close();
}

await browser.close();
