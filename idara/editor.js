import { parseCoords } from './coords.js';
import { state, h, db, rpc, busy, toast, why, field, page, show, load, uploadPhoto } from './app.js';
const AMEN = { wifi: 'واي فاي', generator: 'مولدة', parking: 'باركينگ', family: 'عوائل', outdoor: 'جلسات خارجية', shisha: 'أرگيلة', outlets: 'شواحن', screen: 'شاشة مباريات', kids: 'ألعاب أطفال', prayer: 'مكان صلاة' };
const MOODS = { family: 'عائلي', youth: 'شباب', romantic: 'رومانسي', work: 'شغل', night: 'سهرة' };
const DAYS = [[6, 'السبت'], [7, 'الأحد'], [1, 'الإثنين'], [2, 'الثلاثاء'], [3, 'الأربعاء'], [4, 'الخميس'], [5, 'الجمعة']];
const BUILTIN = ['restaurant', 'cafe', 'entertainment'];
const ROAD = '#5f6180', MAP = { background: '#3d3f55', water: '#2f3b5b', park: '#4d5b60', road: ROAD };
/** The dark map used by the app: OpenFreeMap's free "Fiord" style, recoloured. */
async function mapStyle() {
  const st = await (await fetch('https://tiles.openfreemap.org/styles/fiord')).json();
  for (const l of st.layers) {
    const p = l.paint ||= {};
    if (l.id === 'background') p['background-color'] = MAP.background;
    else if (/^water/.test(l.id) && l.type === 'fill') p['fill-color'] = MAP.water;
    else if (l.id === 'landuse_residential') p['fill-opacity'] = 0;
    else if (l.id === 'park' || l.id === 'landcover_wood') { p['fill-color'] = MAP.park; p['fill-opacity'] = .8; }
    else if (/^highway_(minor|major|motorway)/.test(l.id) && l.type === 'line') { p['line-color'] = MAP.road; p['line-opacity'] = 1; }
    else if (l.type === 'symbol') { p['text-color'] = '#f1efe9'; p['text-halo-color'] = '#2c2d3c'; }
  }
  return st;
}
let rtl = false;

export function placeEditor(place) {
  const v = place ? structuredClone(place) : { name: '', area: '', category: 'restaurant', type_label: '', price_level: null, tags: [], moods: [], amenities: [], hours: {}, gallery: [], featured: false, is_active: false, lat: null, lng: null };
  if (!v.gallery.length && v.cover_url) v.gallery = [v.cover_url];
  const before = JSON.stringify(v);
  const text = (k, p) => h('input', { value: v[k] ?? '', ...p, oninput: e => v[k] = e.target.value });
  const chips = (all, key) => h('div', { class: 'chips' }, Object.entries(all).map(([id, t]) => h('button', { type: 'button', 'aria-pressed': String(v[key].includes(id)), onclick: e => {
    v[key] = v[key].includes(id) ? v[key].filter(x => x !== id) : [...v[key], id]; e.currentTarget.setAttribute('aria-pressed', String(v[key].includes(id))); } }, t)));

  // Photos
  const photos = h('div', { class: 'photos' });
  const drawPhotos = () => photos.replaceChildren(...v.gallery.map((u, i) => h('div', { class: 'photo' }, h('img', { src: u, alt: `صورة ${i + 1}` }), i === 0 && h('span', { class: 'cover' }, 'الغلاف'),
    h('div', { class: 'row' }, i > 0 && h('button', { type: 'button', onclick: () => { v.gallery.unshift(...v.gallery.splice(i, 1)); drawPhotos(); } }, 'غلاف'),
      h('button', { type: 'button', class: 'bad', onclick: () => { v.gallery.splice(i, 1); drawPhotos(); } }, 'شيل')))));
  drawPhotos();
  const files = h('input', { type: 'file', accept: 'image/*', multiple: true, hidden: true });
  const add = h('button', { type: 'button', onclick: () => files.click() }, 'أضف صور');
  files.onchange = () => busy(add, async () => {
    const chosen = [...files.files], room = 10 - v.gallery.length; files.value = '';
    if (chosen.length > room) toast('لحد ١٠ صور للمكان');
    for (const f of chosen.slice(0, room)) { v.gallery.push(await uploadPhoto(f)); drawPhotos(); }
  });

  // Location
  const box = h('div', { class: 'map' }), where = h('p', { class: 'hint', role: 'status' }), found = h('div');
  let map, pin;
  const say = t => where.textContent = t;
  const current = () => say(v.lat == null ? 'بعده ماكو موقع. الصق رابط، أو اضغط على الخريطة.' : `الموقع محدد: ${(+v.lat).toFixed(5)}, ${(+v.lng).toFixed(5)}`);
  const put = (lat, lng, move = true) => {
    v.lat = +(+lat).toFixed(6); v.lng = +(+lng).toFixed(6); current();
    if (!map) return;
    if (!pin) { pin = new maplibregl.Marker({ draggable: true, color: '#093AE0', scale: 1.3 }); pin.on('dragend', () => { const p = pin.getLngLat(); put(p.lat, p.lng, false); }); }
    pin.setLngLat([v.lng, v.lat]).addTo(map);
    if (move) map.jumpTo({ center: [v.lng, v.lat], zoom: Math.max(map.getZoom(), 16) });
  };
  setTimeout(async () => {
    try {
      if (!rtl) { rtl = true; maplibregl.setRTLTextPlugin('https://cdn.jsdelivr.net/npm/@mapbox/mapbox-gl-rtl-text@0.3.0/dist/mapbox-gl-rtl-text.js', true); }
      const style = await mapStyle(); if (!box.isConnected) return;
      map = new maplibregl.Map({ container: box, style, center: [v.lng ?? 44.3661, v.lat ?? 33.3152], zoom: v.lat == null ? 11 : 16, dragRotate: false });
      map.touchZoomRotate.disableRotation(); map.addControl(new maplibregl.NavigationControl({ showCompass: false }));
      map.on('click', e => put(e.lngLat.lat, e.lngLat.lng, false));
      if (v.lat != null) put(v.lat, v.lng, false);
    } catch { say('الخريطة ما انفتحت، بس تگدر تلصق رابط أو إحداثيات.'); }
  });
  current();
  const link = h('input', { class: 'ltr', placeholder: 'https://maps.app.goo.gl/…', autocapitalize: 'off', autocomplete: 'off' });
  let last = '';
  const readLink = async () => {
    const raw = link.value.trim(); if (!raw || raw === last) return; last = raw;
    const url = raw.match(/https?:\/\/\S+/)?.[0];
    let c = parseCoords(url || raw);
    if (!c && url) {
      say('دا أقرأ الرابط…');
      try {
        const { data: { session } } = await db.auth.getSession();
        const r = await fetch('/api/resolve?u=' + encodeURIComponent(url), { headers: { authorization: 'Bearer ' + session?.access_token } });
        if (r.ok) c = parseCoords((await r.json()).url);
      } catch { /* reported below */ }
    }
    if (last !== raw) return;
    if (!c) return say('هذا الرابط ما بيه إحداثيات. بـGoogle Maps اضغط مطولاً على المكان وانسخ الأرقام، والصقها هنا.');
    put(c.lat, c.lng); if (c.approx) say('هذا موقع تقريبي. تأكد من الدبوس واسحبه للمكان الصحيح.');
  };
  link.oninput = readLink; link.onchange = readLink;
  const me = h('button', { type: 'button' }, 'موقعي الحالي');
  me.onclick = () => busy(me, () => new Promise((ok, no) => navigator.geolocation.getCurrentPosition(p => { put(p.coords.latitude, p.coords.longitude); if (p.coords.accuracy > 60) say(`الدقة ${Math.round(p.coords.accuracy)} متر. اسحب الدبوس للمكان الصحيح.`); ok(); },
    e => no(new Error(e.code === 1 ? 'اسمح للموقع من إعدادات Safari' : 'ما گدرنا نحدد موقعك')), { enableHighAccuracy: true, timeout: 12000 })));
  const q = h('input', { type: 'search', placeholder: 'اسم مكان أو منطقة', 'aria-label': 'بحث عن موقع' }), find = h('button', { type: 'button' }, 'دوّر');
  find.onclick = () => busy(find, async () => {
    if (!q.value.trim()) return;
    const known = state.places.filter(p => p.lat != null && !p.is_demo && [p.name, p.area].join(' ').toLowerCase().includes(q.value.trim().toLowerCase())).slice(0, 3).map(p => ({ t: `${p.name} · ${p.area}`, lat: p.lat, lng: p.lng }));
    const r = await fetch('https://photon.komoot.io/api?' + new URLSearchParams({ q: q.value.trim(), lat: 33.3152, lon: 44.3661, bbox: '43.9,32.9,44.9,33.8', limit: 6 }));
    const geo = r.ok ? (await r.json()).features.map(f => ({ t: [f.properties.name, f.properties.street, f.properties.district || f.properties.locality || f.properties.city].filter(Boolean).join(' · '), lat: f.geometry.coordinates[1], lng: f.geometry.coordinates[0] })) : [];
    found.replaceChildren(...[...known, ...geo].map(x => h('button', { type: 'button', class: 'item', onclick: () => { put(x.lat, x.lng); found.replaceChildren(); } }, x.t)));
    if (!found.children.length) say('ما لگيناه بالخريطة المجانية. افتحه بـGoogle Maps والصق الرابط.');
  });
  q.onkeydown = e => { if (e.key === 'Enter') { e.preventDefault(); find.click(); } };

  // Hours
  const hours = h('div'), all = ['10:00', '23:00'];
  const time = (val, set, label) => h('input', { type: 'time', value: val, 'aria-label': label, onchange: e => e.target.value && set(e.target.value) });
  const drawHours = () => hours.replaceChildren(...DAYS.map(([d, t]) => { const x = v.hours[d];
    return h('div', { class: 'day' }, h('label', null, h('input', { type: 'checkbox', checked: !!x, onchange: e => { if (e.target.checked) v.hours[d] = [...all]; else delete v.hours[d]; drawHours(); } }), t),
      ...(x ? [time(x[0], n => x[0] = n, `يفتح ${t}`), time(x[1], n => x[1] = n, `يسد ${t}`)] : [h('span', { class: 'hint' }, 'مسدود أو غير محدد')])); }));
  drawHours();

  const warn = h('p', { class: 'warn', hidden: true });
  const check = () => { warn.hidden = !v.is_active || BUILTIN.includes(v.category); warn.textContent = 'نسخة التطبيق الحالية تعرض هذا التصنيف كـ«مطعم». الأحسن يبقى مخفي لحد ما ينزل التحديث.'; };
  const label = text('type_label', { maxLength: 60, placeholder: 'مثل: ملعب بادل' });
  const cat = h('select', { onchange: e => { v.category = e.target.value; check(); } }, state.cats.filter(c => c.active || c.id === v.category).map(c => h('option', { value: c.id, selected: c.id === v.category }, c.name_ar)));
  const sw = (t, k) => h('label', { class: 'switch' }, t, h('input', { type: 'checkbox', checked: v[k], disabled: v.is_demo, onchange: e => { v[k] = e.target.checked; check(); } }));
  check();
  const num = (k, p) => h('input', { type: 'number', inputMode: 'numeric', value: v[k] ?? '', min: 0, ...p, oninput: e => v[k] = e.target.value === '' ? null : +e.target.value });
  const save = h('button', { class: 'main', type: 'button' }, 'احفظ');
  save.onclick = () => busy(save, async () => {
    if (add.disabled) throw new Error('انتظر الصور تكمل');
    const keys = ['name', 'area', 'category', 'type_label', 'price_level', 'price_per_person', 'phone', 'whatsapp', 'lat', 'lng', 'tags', 'moods', 'amenities', 'wifi_mbps', 'hours', 'gallery', 'featured', 'is_active'];
    const old = JSON.parse(before), body = {};
    for (const k of keys) if (!place || JSON.stringify(v[k]) !== JSON.stringify(old[k])) body[k] = v[k] ?? null;
    if ('lat' in body || 'lng' in body) { body.lat = v.lat; body.lng = v.lng; }
    await rpc('admin_save_place', { p_id: place?.id ?? null, p: body }); await load(); show('places'); toast(v.is_active ? 'انحفظ، وظاهر بالتطبيق' : 'انحفظ، وهو مخفي');
  });
  const back = () => { if (JSON.stringify(v) === before || confirm('تطلع بدون حفظ؟')) show('places'); };
  page(h('h1', null, place ? v.name : 'مكان جديد'), v.is_demo && h('p', { class: 'warn' }, 'هذا مكان تجريبي وما ينعرض بالتطبيق.'),
    h('div', { class: 'card' }, sw('ظاهر بالتطبيق', 'is_active'), sw('مميز', 'featured'), warn),
    h('div', { class: 'card' }, h('div', { class: 'row' }, h('h2', { class: 'grow' }, 'الصور'), add, files), photos, h('p', { class: 'hint' }, 'لحد ١٠ صور. الأولى هي الغلاف.')),
    h('div', { class: 'card' }, h('h2', null, 'المعلومات'), field('الاسم', text('name', { maxLength: 100 })), field('المنطقة', text('area', { maxLength: 80 })),
      field('التصنيف', cat), field('النوع اللي يبين للناس', label),
      h('div', { class: 'two' }, field('الهاتف', text('phone', { type: 'tel', class: 'ltr' })), field('الواتساب', text('whatsapp', { type: 'tel', class: 'ltr' }))),
      h('div', { class: 'two' }, field('مستوى الأسعار', h('select', { onchange: e => v.price_level = +e.target.value || null }, ['غير محدد', 'اقتصادي', 'متوسط', 'مرتفع'].map((t, i) => h('option', { value: i || '', selected: (v.price_level || 0) === i }, t)))), field('سعر الشخص (دينار)', num('price_per_person', { max: 1000000, step: 500 }))),
      field('كلمات تساعد بالبحث، بينها فارزة', h('input', { value: v.tags.join('، '), oninput: e => v.tags = e.target.value.split(/[،,]/).map(x => x.trim()).filter(Boolean) }))),
    h('div', { class: 'card' }, h('h2', null, 'الموقع'), field('الصق رابط Google Maps', link), h('div', { class: 'row' }, h('div', { class: 'grow' }, q), find), h('div', { style: 'height:8px' }), me, found, where, box, h('p', { class: 'hint' }, 'اسحب الدبوس أو اضغط على الخريطة حتى تعدّل.')),
    h('div', { class: 'card' }, h('div', { class: 'row' }, h('h2', { class: 'grow' }, 'أوقات الدوام'), h('button', { type: 'button', onclick: () => { const x = Object.values(v.hours)[0] || all; for (const [d] of DAYS) v.hours[d] = [...x]; drawHours(); } }, 'نفس الوقت لكل الأيام')), hours),
    h('div', { class: 'card' }, h('h2', null, 'الخدمات'), chips(AMEN, 'amenities'), field('سرعة الواي فاي (Mbps)', num('wifi_mbps', { min: 1, max: 2000 })), h('h2', null, 'الأجواء'), chips(MOODS, 'moods')),
    h('div', { class: 'bar' }, save, h('button', { type: 'button', onclick: back }, 'رجوع')));
}
