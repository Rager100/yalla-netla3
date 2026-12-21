import { layoutEditor } from './layout.js';
import { teamView } from './team.js';
import { placeEditor } from './editor.js';
export const URL_ = 'https://ntsofsyskrftlmqruyrh.supabase.co';
export const db = supabase.createClient(URL_, 'sb_publishable_NvNUob26LPwTxX6yRzg4wg_DAb4F7t8');
export const state = { places: [], cats: [], settings: {}, uid: null, tab: 'places' };
const app = document.getElementById('app');

/** Builds an element. Text is always set as text, never as HTML. */
export function h(tag, props, ...kids) {
  const el = document.createElement(tag);
  for (const [k, v] of Object.entries(props || {})) {
    if (v == null || v === false) continue;
    if (k.startsWith('on')) el.addEventListener(k.slice(2), v);
    else if (k === 'class') el.className = v;
    else if (k in el && k !== 'list') el[k] = v;
    else el.setAttribute(k, v === true ? '' : v);
  }
  el.append(...kids.flat(3).filter(x => x != null && x !== false));
  return el;
}
let timer;
export function toast(text) {
  const t = document.getElementById('toast');
  t.textContent = text; t.classList.add('on'); clearTimeout(timer); timer = setTimeout(() => t.classList.remove('on'), 3200);
}
export function why(e) {
  const m = e?.message || '';
  if (/[\u0600-\u06FF]/.test(m)) return m;
  if (/admins only|JWT|permission/i.test(m)) return 'انتهى الدخول أو ما عندك صلاحية. سجل دخول من جديد.';
  if (/fetch|network|load failed/i.test(m)) return 'ماكو اتصال. تأكد من النت وجرب مرة ثانية.';
  return 'ما ضبطت العملية' + (m ? ': ' + m : '');
}
/** Runs a job with the button locked; shows the reason if it fails. */
export async function busy(btn, job) {
  if (btn.disabled) return;
  const label = btn.textContent; btn.disabled = true; btn.textContent = 'لحظة…';
  try { return await job(); } catch (e) { toast(why(e)); } finally { btn.disabled = false; btn.textContent = label; }
}
export async function rpc(name, args) {
  const { data, error } = await db.rpc(name, args);
  if (error) throw error;
  return data;
}
export const field = (label, input) => h('label', { class: 'f' }, h('span', null, label), input);
export const catName = id => state.cats.find(c => c.id === id)?.singular_ar || id;
/** Resizes to JPEG in the browser (this also drops the photo's hidden location), then uploads. */
export async function uploadPhoto(file, prefix = 'venue') {
  const url = URL.createObjectURL(file);
  try {
    const img = new Image(); img.src = url;
    try { await img.decode(); } catch { throw new Error('هذي الصورة ما تنفتح. جرب صورة ثانية.'); }
    const k = Math.min(1, 1600 / Math.max(img.naturalWidth, img.naturalHeight));
    const c = h('canvas', { width: Math.round(img.naturalWidth * k), height: Math.round(img.naturalHeight * k) });
    c.getContext('2d').drawImage(img, 0, 0, c.width, c.height);
    const blob = await new Promise(r => c.toBlob(r, 'image/jpeg', 0.85));
    if (!blob) throw new Error('هذي الصورة ما تنفتح. جرب صورة ثانية.');
    const path = `${state.uid}/${prefix}_${crypto.randomUUID()}.jpg`;
    const { error } = await db.storage.from('review-media').upload(path, blob, { contentType: 'image/jpeg', cacheControl: '31536000' });
    if (error) throw error;
    return db.storage.from('review-media').getPublicUrl(path).data.publicUrl;
  } finally { URL.revokeObjectURL(url); }
}
export async function load() {
  const [places, cats, settings] = await Promise.all([
    rpc('admin_places'), db.from('categories').select().order('position'), db.from('app_settings').select('data').single()]);
  if (cats.error || settings.error) throw cats.error || settings.error;
  state.places = places; state.cats = cats.data; state.settings = settings.data.data;
}

const TABS = { places: 'الأماكن', order: 'الترتيب', cats: 'التصنيفات', look: 'الرئيسية', team: 'الفريق' };
export function show(tab = state.tab) {
  state.tab = tab;
  const nav = h('nav', { 'aria-label': 'الأقسام' }, Object.entries(TABS).map(([id, name]) =>
    h('button', { type: 'button', 'aria-current': id === tab ? 'page' : null, onclick: () => show(id) }, name)));
  app.replaceChildren(({ places: placesView, order: orderView, cats: catsView, look: lookView, team: teamView })[tab](), nav);
  scrollTo(0, 0);
}
export const page = (...kids) => { app.replaceChildren(...kids.filter(Boolean)); scrollTo(0, 0); };

let query = '', filter = 'all';
function placesView() {
  const list = h('div');
  const draw = () => {
    const q = query.trim().toLowerCase();
    const rows = state.places.filter(p => (filter === 'demo') === p.is_demo
      && (filter === 'all' || filter === 'demo' || (filter === 'on' ? p.is_active : filter === 'off' ? !p.is_active : !p.gallery.length && !p.cover_url))
      && (!q || [p.name, p.area, p.type_label, catName(p.category)].join(' ').toLowerCase().includes(q)));
    list.replaceChildren(...rows.map(p => h('button', { class: 'item', type: 'button', onclick: () => placeEditor(p) },
      thumb(p), h('span', { class: 'grow', style: 'flex:1;min-width:0' }, h('b', null, p.name), h('span', { class: 'hint' }, `${p.type_label} · ${p.area}`)),
      p.featured && h('span', { class: 'tag' }, 'مميز'), h('span', { class: 'tag' + (p.is_active ? ' on' : '') }, p.is_active ? 'ظاهر' : 'مخفي'))));
    if (!rows.length) list.append(h('p', { class: 'empty' }, 'ماكو أماكن بهذا الاختيار'));
  };
  const chips = h('div', { class: 'chips' });
  const drawChips = () => chips.replaceChildren(...[['all', 'الكل'], ['on', 'الظاهرة'], ['off', 'المخفية'], ['nophoto', 'بدون صور'], ['demo', 'التجريبية']].map(([id, t]) =>
    h('button', { type: 'button', 'aria-pressed': String(filter === id), onclick: () => { filter = id; drawChips(); draw(); } }, t)));
  drawChips(); draw();
  return h('section', null,
    h('div', { class: 'row' }, h('h1', { class: 'grow' }, 'الأماكن'), h('button', { class: 'main', type: 'button', onclick: () => placeEditor(null) }, 'أضف مكان')),
    h('input', { type: 'search', placeholder: 'دوّر بالاسم أو المنطقة', 'aria-label': 'بحث', value: query, oninput: e => { query = e.target.value; draw(); } }),
    h('button', { type:'button', class:'team-link', onclick:()=>show('team') }, 'المالكين والموظفين', h('span',{'aria-hidden':'true'},'←')),
    h('div', { style: 'height:10px' }), chips, list,
    h('button', { class: 'quiet', type: 'button', onclick: async () => { await db.auth.signOut({ scope: 'local' }); login(); } }, 'تسجيل خروج'));
}
const thumb = p => { const u = p.gallery[0] || p.cover_url; return u ? h('img', { class: 'pic', src: u, alt: '', loading: 'lazy' }) : h('span', { class: 'pic' }, 'بلا صورة'); };

/** Same order the app uses: manual position, then featured, then rating. */
const appOrder = (a, b) => (a.sort_order ?? 1e9) - (b.sort_order ?? 1e9) || b.featured - a.featured || b.rating - a.rating;
const sortable = (el, onEnd) => new Sortable(el, { handle: '.drag', animation: 150, ghostClass: 'ghost', onEnd });
function orderView() {
  const rows = state.places.filter(p => p.is_active).sort(appOrder);
  const list = h('div', null, rows.map(p => {
    const star = h('button', { type: 'button', class: 'star' });
    const paint = () => { star.textContent = p.featured ? '★' : '☆'; star.setAttribute('aria-pressed', String(p.featured)); star.setAttribute('aria-label', `${p.name}: مميز`); };
    star.onclick = () => busy(star, async () => { await rpc('admin_set_place_flags', { p_place: p.id, p_featured: !p.featured }); p.featured = !p.featured; }).then(paint);
    paint();
    const row = h('div', { class: 'item' }, h('span', { class: 'drag', 'aria-hidden': 'true' }, '≡'),
      h('span', { style: 'flex:1;min-width:0' }, h('b', null, p.name), h('span', { class: 'hint' }, p.type_label)),
      h('button', { type: 'button', class: 'quiet', 'aria-label': `خلّي ${p.name} أول واحد`, onclick: () => list.prepend(row) }, 'للأول'), star);
    row.dataset.id = p.id; return row;
  }));
  setTimeout(() => sortable(list));
  const save = h('button', { class: 'main', type: 'button' }, 'احفظ الترتيب');
  const apply = async ids => { await rpc('admin_order_places', { p_ids: ids }); await load(); show(); toast('انحفظ الترتيب'); };
  save.onclick = () => busy(save, () => apply([...list.children].map(x => x.dataset.id)));
  const auto = h('button', { type: 'button' }, 'تلقائي');
  auto.onclick = () => confirm('ترجع الترتيب تلقائي: المميز أول، وبعده الأعلى تقييم؟') && busy(auto, () => apply([]));
  return h('section', null, h('h1', null, 'ترتيب الأماكن'), h('p', { class: 'hint' }, 'اسحب من علامة ≡ حتى ترتب، والنجمة تخلي المكان مميز. الترتيب يبين بالتطبيق من ينزل التحديث الجاي على App Store.'), list, h('div', { class: 'bar' }, save, auto));
}

const ICONS = { restaurant: 'مطعم', cafe: 'كافيه', games: 'ألعاب', spa: 'جمال وسبا', scissors: 'حلاقة', sports: 'رياضة', gym: 'جيم', hotel: 'فندق', shopping: 'تسوق', park: 'حديقة', cinema: 'سينما', museum: 'متحف', medical: 'طبي', car: 'سيارات', kids: 'أطفال', place: 'عام' };
function catsView() {
  const edit = c => {
    const v = { ...c }, isNew = !c.id;
    const inp = (k, ltr) => h('input', { value: v[k] || '', maxLength: 40, class: ltr ? 'ltr' : '', oninput: e => v[k] = e.target.value });
    const icon = h('select', { onchange: e => v.icon = e.target.value }, Object.entries(ICONS).map(([id, t]) => h('option', { value: id, selected: id === (v.icon || 'place') }, t)));
    const on = h('input', { type: 'checkbox', checked: v.active !== false, onchange: e => v.active = e.target.checked });
    const save = h('button', { class: 'main', type: 'button' }, 'احفظ');
    save.onclick = () => busy(save, async () => {
      for (const [k, t] of [['name_ar', 'الاسم بالعربي'], ['name_en', 'الاسم بالإنگليزي']]) if (!v[k]?.trim()) throw new Error('اكتب ' + t);
      if (isNew) {
        v.id = v.name_en.toLowerCase().replace(/[^a-z0-9]+/g, '_').replace(/^[_0-9]+|_+$/g, '').slice(0, 40);
        if (v.id.length < 2) throw new Error('اكتب الاسم الإنگليزي بحروف إنگليزية');
        if (state.cats.some(x => x.id === v.id)) throw new Error('هذا التصنيف موجود');
        v.position = Math.max(0, ...state.cats.map(x => x.position)) + 1;
      }
      v.singular_ar = v.singular_ar?.trim() || v.name_ar; v.singular_en = v.singular_en?.trim() || v.name_en;
      await rpc('admin_save_category', { p: v }); await load(); show(); toast('انحفظ التصنيف');
    });
    page(h('h1', null, isNew ? 'تصنيف جديد' : c.name_ar), h('div', { class: 'card' },
      field('الاسم (جمع)، مثل: مطاعم', inp('name_ar')), field('المفرد، مثل: مطعم', inp('singular_ar')),
      field('بالإنگليزي (جمع)', inp('name_en', 1)), field('بالإنگليزي (مفرد)', inp('singular_en', 1)), field('الأيقونة', icon),
      h('label', { class: 'switch' }, 'ظاهر بالتطبيق', on)), h('div', { class: 'bar' }, save, h('button', { type: 'button', onclick: () => show() }, 'رجوع')));
  };
  const list = h('div', null, state.cats.map(c => {
    const n = state.places.filter(p => p.category === c.id && p.is_active).length;
    const row = h('div', { class: 'item' }, h('span', { class: 'drag', 'aria-hidden': 'true' }, '≡'), h('span', { style: 'flex:1' }, h('b', null, c.name_ar), h('span', { class: 'hint' }, `${n} مكان ظاهر${c.active ? '' : ' · مخفي'}`)),
      h('button', { type: 'button', onclick: () => edit(c) }, 'عدّل'));
    row.dataset.id = c.id; return row;
  }));
  setTimeout(() => sortable(list, async () => {
    try {
      for (const [i, el] of [...list.children].entries()) {
        const c = state.cats.find(x => x.id === el.dataset.id);
        if (c.position !== i + 1) { await rpc('admin_save_category', { p: { ...c, position: i + 1 } }); c.position = i + 1; }
      }
      state.cats.sort((a, b) => a.position - b.position); toast('انحفظ الترتيب');
    } catch (e) { toast(why(e)); }
  }));
  return h('section', null, h('div', { class: 'row' }, h('h1', { class: 'grow' }, 'التصنيفات'), h('button', { class: 'main', type: 'button', onclick: () => edit({}) }, 'أضف تصنيف')),
    h('p', { class: 'warn' }, 'نسخة التطبيق الحالية تعرض أي تصنيف جديد كـ«مطعم». لا تظهر أماكن بتصنيف جديد لحد ما ينزل التحديث على App Store.'), list);
}

const SECTIONS = { plans: 'خطة الليلة', nearby: 'أماكن بالمنطقة', banners: 'البانرات مالتك', events: 'شنو صاير ببغداد', moods: 'طلعتك على مزاجك', offers: 'عروض إلك', top: 'الأعلى تقييماً', areas: 'مناطق بغداد', recent: 'شفتها مؤخراً', ask: 'بعدك محتار؟' };
const contrast = hex => { const [r, g, b] = [1, 3, 5].map(i => { const c = parseInt(hex.slice(i, i + 2), 16) / 255; return c <= .03928 ? c / 12.92 : ((c + .055) / 1.055) ** 2.4; }); return 1.05 / (.2126 * r + .7152 * g + .0722 * b + .05); };
function lookView() {
  const s = structuredClone(state.settings);
  s.accent ||= '#093AE0'; s.banners ||= [];
  const saved = (s.sections || []).filter(x => SECTIONS[x.id] || x.id.startsWith('custom-'));
  s.sections = [...saved, ...Object.keys(SECTIONS).filter(id => !saved.some(x => x.id === id)).map(id => ({ id, visible: true }))];
  const sw = h('span', { class: 'swatch' }, 'زر تجريبي'), note = h('p', { class: 'err' });
  const paint = () => { sw.style.background = s.accent; note.textContent = contrast(s.accent) < 4.5 ? 'هذا اللون فاتح، والكتابة البيضاء ما تنقري عليه زين. اختار أغمق.' : ''; };
  paint();
  const {layout:secs,validate}=layoutEditor(s,SECTIONS);
  const bans = h('div');
  const drawBans = () => bans.replaceChildren(...s.banners.map((b, i) => {
    const pick = h('input', { type: 'file', accept: 'image/*', hidden: true });
    const btn = h('button', { type: 'button', onclick: () => pick.click() }, b.image ? 'بدّل الصورة' : 'أضف صورة');
    pick.onchange = () => pick.files[0] && busy(btn, async () => { b.image = await uploadPhoto(pick.files[0], 'banner'); drawBans(); });
    return h('div', { class: 'card' }, b.image && h('img', { src: b.image, alt: '', style: 'width:100%;border-radius:12px;max-height:150px;object-fit:cover' }),
      field('العنوان', h('input', { value: b.title || '', maxLength: 60, oninput: e => b.title = e.target.value })),
      field('سطر صغير تحته', h('input', { value: b.subtitle || '', maxLength: 90, oninput: e => b.subtitle = e.target.value })),
      field('من يضغط عليه يفتح', h('select', { onchange: e => b.place_id = e.target.value || null }, h('option', { value: '' }, 'ولا شي'), state.places.filter(p => p.is_active || p.id === b.place_id).map(p => h('option', { value: p.id, selected: p.id === b.place_id }, p.name)))),
      h('label', { class: 'switch' }, 'ظاهر', h('input', { type: 'checkbox', checked: b.active !== false, onchange: e => b.active = e.target.checked })),
      h('div', { class: 'row wrap' }, btn, pick, i > 0 && h('button', { type: 'button', onclick: () => { s.banners.splice(i - 1, 0, ...s.banners.splice(i, 1)); drawBans(); } }, 'لفوك'),
        h('button', { type: 'button', class: 'bad', onclick: () => { s.banners.splice(i, 1); drawBans(); } }, 'احذف')));
  }));
  drawBans();
  const save = h('button', { class: 'main', type: 'button' }, 'احفظ الرئيسية');
  save.onclick = () => busy(save, async () => {
    if (contrast(s.accent) < 4.5) throw new Error('اختار لون أغمق حتى تنقري الكتابة');
    if (s.banners.some(b => !b.title?.trim())) throw new Error('كل بانر لازم له عنوان');
    validate();
    await rpc('admin_save_settings', { p: s }); state.settings = s; toast('انحفظت الرئيسية');
  });
  return h('section', null, h('h1', null, 'تحرير الرئيسية'), h('p', { class: 'warn' }, 'اسحب من علامة ⠿ أو استخدم أزرار الترتيب. بعد الحفظ، اسحب الرئيسية للتحديث في نسخة التطبيق الداعمة.'),
    h('div', { class: 'card' }, h('h2', null, 'اللون الرئيسي'), h('div', { class: 'row' }, h('input', { type: 'color', value: s.accent, 'aria-label': 'اللون الرئيسي', oninput: e => { s.accent = e.target.value; paint(); } }), sw), note),
    h('h2', null, 'أقسام الرئيسية'), secs,
    h('div', { class: 'row' }, h('h2', { class: 'grow' }, 'البانرات'), h('button', { type: 'button', onclick: () => { if (s.banners.length >= 8) return toast('لحد ٨ بانرات'); s.banners.push({ title: '', active: true }); drawBans(); } }, 'أضف بانر')), bans, h('div', { class: 'bar' }, save));
}

function login(message) {
  const email = h('input', { type: 'email', autocomplete: 'username', required: true, class: 'ltr' }), pw = h('input', { type: 'password', autocomplete: 'current-password', required: true, class: 'ltr' });
  const go = h('button', { class: 'main', style: 'width:100%' }, 'دخول'), err = h('p', { class: 'err', role: 'alert' }, message || '');
  page(h('form', { class: 'login', onsubmit: async e => {
    e.preventDefault(); err.textContent = ''; go.disabled = true;
    const { error } = await db.auth.signInWithPassword({ email: email.value.trim(), password: pw.value });
    go.disabled = false;
    if (error) err.textContent = /invalid/i.test(error.message) ? 'الإيميل أو كلمة السر غلط' : why(error); else start();
  } }, h('img', { src: '/icon.png', alt: '' }), h('h1', null, 'إدارة أوتلي'), field('الإيميل', email), field('كلمة السر', pw), go, err));
}
export async function start() {
  const { data: { session } } = await db.auth.getSession();
  if (!session) return login();
  try {
    const { data, error } = await db.from('profiles').select('is_admin').eq('id', session.user.id).maybeSingle();
    if (error) throw error;
    if (!data?.is_admin) { await db.auth.signOut({ scope: 'local' }); return login('هذا الحساب مو أدمن'); }
    state.uid = session.user.id; await load(); show('places');
  } catch (e) { page(h('p', { class: 'empty' }, why(e)), h('button', { class: 'main', type: 'button', onclick: start }, 'جرب مرة ثانية'), h('button', { class: 'quiet', type: 'button', onclick: () => login() }, 'تسجيل دخول')); }
}
start();
