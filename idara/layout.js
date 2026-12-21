import { stopsOf, setStops } from './stops.js';
import { h, db, state, appOrder, field, uploadPhoto, rpc, toast, why } from './app.js';

const copy = value => structuredClone(value);
function signature(value) {
  return JSON.stringify(value,(_,v)=>v && typeof v==='object' && !Array.isArray(v)
    ? Object.fromEntries(Object.keys(v).sort().map(k=>[k,v[k]])) : v);
}
const button = (text, onclick, cls = 'quiet', title = '') =>
  h('button', { type:'button', class:cls, onclick, title, 'aria-label':title || null }, text);
const art = p => p?.gallery?.[0] || p?.cover_url;
const normalize = s => s.trim().toLowerCase().replace(/[أإآ]/g,'ا').replace(/ة/g,'ه').replace(/ى/g,'ي').replace(/[ـً-ٟ]/g,'');
const defaults = { nearby:'أماكن بـبغداد', areas:'اكتشف مناطق بغداد', plans:'خطة الليلة' };
const heading = (obj, name, label, hint='', maxLength=60) => field(label,
  h('input',{value:obj[name] || '', placeholder:hint, maxLength, oninput:e=>obj[name]=e.target.value}));
const portrait = (p, url=art(p)) => {
  const cover=h('span',{class:'hc-photo'},h('span',{class:'hc-letter'},p?.name?.trim()[0]||'✦'));
  if (/^#[\da-f]{6}$/i.test(p?.color)) cover.style.backgroundColor=p.color;
  if (url) cover.append(h('img',{src:url,alt:'',loading:'lazy',onerror:e=>e.target.remove()}));
  return cover;
};
let canExit = () => true;
export const leaveHome = () => canExit();

export function suggestions(id, places) {
  if(id==='nearby'||id==='plans')places=[...places].sort(appOrder);
  const cards=places.map(p=>({place_id:p.id}));
  if (id==='nearby'||id==='top') return cards.slice(0,10);
  if (id==='plans') {
    const options=places.some(p=>p.sort_order!=null)?places:
      [...places.filter(p=>p.category==='restaurant'),...places.filter(p=>p.category!=='restaurant')];
    return options.slice(0,3).map(p=>{
      const other=places.filter(q=>q.area===p.area && q.category!==p.category);
      const second=other.find(q=>q.category==='cafe')||other[0];
      return {place_id:p.id, ...(second?{second:second.id}:{})};
    });
  }
  if(id==='areas'){
    const byArea=new Map();
    for(const p of places)if(p.area&&!art(byArea.get(p.area)))byArea.set(p.area,p);
    return [...byArea].map(([title,p])=>({place_id:p.id,title}));
  }
  if(id==='moods')return [
    ['روقان',places.find(p=>p.category==='cafe')],
    ['ويّا الربع',places.find(p=>p.category==='restaurant'||p.moods?.includes('youth'))],
    ['حماس',places.find(p=>p.category==='entertainment')]
  ].filter(([,p])=>p).map(([title,p])=>({place_id:p.id,title}));
  return [];
}

export function homeEditor(names){
  let s=copy(state.settings), dirty=false, saving=false, preview=false;
  const history=[],future=[];
  const places=state.places.filter(p=>p.is_active&&!p.is_demo).sort((a,b)=>
    (b.rating||0)-(a.rating||0)||(b.review_count||0)-(a.review_count||0)||
    Number(!!b.featured)-Number(!!a.featured)||(a.id<b.id?-1:a.id>b.id?1:0));
  const byId=new Map(places.map(p=>[p.id,p]));
  const get=id=>byId.get(id);
  s.sections ||= [];
  s.banners ||= [];
  for(const id in names)if(!s.sections.some(r=>r.id===id))s.sections.push({id,visible:true});
  let baseline=signature(state.settings);
  let published=copy(s);
  // Session drafts are private to this admin and tab. Never silently rebase a stale draft.
  const draftKey='outly.home.'+state.uid;
  const draftBar=h('div',{class:'hc-draft'});
  let persisted=false;
  try{
    const draft=JSON.parse(window.sessionStorage.getItem(draftKey));
    if(draft?.baseline===baseline&&Array.isArray(draft?.value?.sections)&&Array.isArray(draft?.value?.banners)){
      s=draft.value;
      dirty=persisted=true;
    }else if(draft){
      toast('تغيّرت الرئيسية المنشورة، ففتحنا أحدث نسخة بدل المسودة القديمة.');
    }
  }catch{ /* Storage can be unavailable in private browsing. */ }
  function keepDraft(){
    dirty=signature(s)!==signature(published);
    persisted=false;
    try{
      if(dirty)window.sessionStorage.setItem(draftKey,JSON.stringify({baseline,value:s}));
      else window.sessionStorage.removeItem(draftKey);
      persisted=dirty;
    }catch{ /* Manual publish and undo still work. */ }
  }
  const label=r=>r.title?.trim()||defaults[r.id]||names[r.id]||'صف جديد';
  const custom=r=>r.id.startsWith('custom-');
  const auto=r=>!custom(r)&&r.id!=='banners'&&!r.cards?.length;
  const cards=r=>r.id==='banners'?s.banners:auto(r)?suggestions(r.id,places):r.cards||[];
  const root=h('section',{class:'hc'});
  const body=h('div',{class:'hc-body'});
  const dialog=h('dialog',{class:'hc-sheet'});
  const beforeLeave=e=>{if(dirty){e.preventDefault();e.returnValue='';}};
  window.addEventListener('beforeunload',beforeLeave);
  canExit=()=>{
    if(saving || (dirty&&!persisted&&!confirm('تترك التعديلات بدون حفظ؟')))return false;
    window.removeEventListener('beforeunload',beforeLeave);
    return true;
  };
  function cleanup(){
    const list=dialog.querySelector('.hc-stations');
    if(list)window.Sortable?.get?.(list)?.destroy();
  }
  const close=()=>{cleanup();if(dialog.open)dialog.close()};
  let dismiss=close;
  dialog.oncancel=e=>{e.preventDefault();dismiss()};

  function sheet(title,...nodes) {
    cleanup();dismiss=close;
    dialog.replaceChildren(h('div',{class:'hc-sheet-title'},h('h2',null,title),button('×',()=>dismiss(),'quiet','إغلاق')), ...nodes.flat(3).filter(v=>v!=null&&v!==false));
    if(!dialog.open)dialog.showModal();
    dialog.scrollTop=0;
  }
  function change(fn,focus) {
    history.push(copy(s));
    if(history.length>30)history.shift();
    future.length=0;fn();keepDraft();close();draw(focus);
  }
  function setCards(r,next){
    if (r.id==='banners')s.banners=next;
    else r.cards=next;
    // Empty pinned rows must not silently repopulate the deleted venues.
    if(!next.length)r.visible=false;
  }
  function editCards(r,fn,focus){
    const list=copy(cards(r));
    fn(list);
    change(()=>setCards(r,list), focus==null?null:[r.id,focus]);
  }
  function move(r,from,to){
    editCards(r,a=>a.splice(to,0,...a.splice(from,1)),to);
  }
  function remove(r,i){
    editCards(r,a=>a.splice(i,1));
    toast('انشال من هذا الصف فقط. تگدر تتراجع قبل النشر.');
  }
  function moveRow(from,to){
    change(()=>s.sections.splice(to,0,...s.sections.splice(from,1)),[s.sections[from].id]);
  }
  function picker(title,select,skip=[],back=null,multiple=false){
    const excluded=new Set(skip);
    const selected=new Map();
    const results=h('div',{class:'hc-results'});
    const search=h('input',{type:'search',placeholder:'اسم المكان أو المنطقة', 'aria-label':'بحث بالأماكن',oninput:filter});
    const categories=new Map(state.cats.map(c=>[c.id,c.singular_ar||c.name_ar]));
    const names={restaurant:'مطعم',cafe:'كافيه',entertainment:'ترفيه'};
    const category=h('select',{'aria-label':'التصنيف',onchange:filter},h('option',{value:''},'كل التصنيفات'),
      [...new Set(places.map(p=>p.category).filter(Boolean))].map(id=>h('option',{value:id},categories.get(id)||names[id]||id)));
    const area=h('select',{'aria-label':'المنطقة',onchange:filter},h('option',{value:''},'كل المناطق'),
      [...new Set(places.map(p=>p.area).filter(Boolean))].sort((a,b)=>a.localeCompare(b,'ar')).map(v=>h('option',{value:v},v)));
    const apply=button('',()=>select([...selected.values()]),'main');
    function selection(){
      const order=new Map([...selected.keys()].map((id,i)=>[id,i+1]));
      for(const b of results.querySelectorAll('button')){
        const index=order.get(b.dataset.id);
        b.setAttribute('aria-pressed',String(!!index));
        b.lastChild.textContent=index||'＋';
      }
      apply.textContent=selected.size?'إضافة المحدد ('+selected.size+')':'اختار الأماكن بالترتيب';
      apply.disabled=!selected.size;
    }
    function filter(){
      const q=normalize(search.value);
      const hits=places.filter(p=>!excluded.has(p.id)&&(!category.value||category.value===p.category)&&
        (!area.value||area.value===p.area)&&normalize([p.name,p.area,p.type_label].join(' ')).includes(q));
      results.replaceChildren(...hits.map(p=>{
        const b=button([portrait(p),h('span',null,h('b',null,p.name),h('small',null,[p.type_label,p.area].filter(Boolean).join(' · '))),h('span',{class:'hc-number'},'＋')],()=>{
          if(!multiple)return select(p);
          if(selected.has(p.id))selected.delete(p.id);else selected.set(p.id,p);
          selection();
        },'hc-hit');
        b.dataset.id=p.id;
        return b;
      }));
      if(!hits.length)results.append(h('p',{class:'hint'},'ماكو مكان إضافي يطابق البحث. جرّب تصنيف أو منطقة ثانية.'));
      if(multiple)selection();
      results.scrollTop=0;
    }
    filter();
    sheet(title,h('div',{class:'row'},back&&button('رجوع',back),search),h('div',{class:'two'},category,area),
      results,multiple&&h('div',{class:'hc-actions'},apply));
    if(back)dismiss=back;
  }
  function add(r){
    if(r.id==='banners')return editCard(r,cards(r).length,{});
    if(r.id==='plans')return picker('محطات الخطة الجديدة',selected=>{
      const draft={};
      setStops(draft,selected.map(p=>({place_id:p.id})));
      editCard(r,cards(r).length,draft);
    },[],null,true);
    picker('أضف مكان إلى '+label(r),p=>{
      const pos=cards(r).length;
      editCards(r,a=>a.push({place_id:p.id}),pos);
    });
  }
  function itinerary(title,stops,back){
    const active=stops.filter(st=>get(st.place_id));
    sheet(title,h('ol',{class:'hc-route'},active.map((st,j)=>{
      const p=get(st.place_id);
      return h('li',null,h('span',{class:'hc-number'},j+1),portrait(p),
        h('div',null,st.time&&h('time',{dir:'ltr'},st.time),h('b',null,p.name),
        h('small',null,[p.area,p.type_label].filter(Boolean).join(' · ')),st.note&&h('p',null,st.note)));
    })),back&&h('div',{class:'hc-actions'},button('رجوع للتعديل',back,'main')));
    if(back)dismiss=back;
  }
  function editCard(r,i,source,focus){
    const c=copy(source), fresh=i===cards(r).length, banner=r.id==='banners';
    const stops=stopsOf(c);
    const p=get(c.place_id);
    const again=index=>{if(!banner)setStops(c,stops);editCard(r,i,c,index)};
    const error=h('p',{class:'err',role:'alert'});
    function sync(){
      if(banner)return true;
      setStops(c,stops);
      const missing=stops.findIndex(st=>!get(st.place_id));
      if(missing===-1)return true;
      error.textContent='المحطة '+(missing+1)+' غير متاحة. بدّلها أو احذفها.';
      error.scrollIntoView?.({block:'center'});
      return false;
    }
    function refresh(index){
      setStops(c,stops);
      if(c.place_id!==p?.id && c.title===p?.name)delete c.title;
      again(index);
    }
    function reorder(from,to){
      if(from===to||to<0||to>=stops.length)return;
      stops.splice(to,0,...stops.splice(from,1));
      refresh(to);
    }
    function replace(j){
      picker('تبديل المحطة '+(j+1),v=>{
        stops[j].place_id=v.id;
        refresh(j);
      },stops.map(st=>st.place_id),()=>again(j));
    }
    const stationList=h('div',{class:'hc-stations'},!banner&&stops.map((st,j)=>{
      const venue=get(st.place_id);
      const time=h('input',{type:'time',dir:'ltr',value:st.time||'','aria-label':'وقت المحطة '+(j+1),
        oninput:e=>st.time=e.target.value});
      const earlier=button('↑',()=>reorder(j,j-1),'hc-step','تقديم المحطة '+(j+1));
      const later=button('↓',()=>reorder(j,j+1),'hc-step','تأخير المحطة '+(j+1));
      earlier.disabled=j===0;later.disabled=j===stops.length-1;
      return h('section',{class:'hc-station','data-index':j},
        h('div',{class:'hc-station-name'},
          button('⠿',()=>{},'hc-handle','اسحب لترتيب المحطة '+(j+1)),
          button([portrait(venue),h('span',null,h('b',null,(j+1)+'. '+(venue?.name||'مكان غير متاح')),
            h('small',null,venue?.area||'بدّل المحطة')),'تبديل'],()=>replace(j),'hc-hit')),
        h('div',{class:'hc-step-tools'},
          stops.length>1&&[earlier,later,j>1&&button('للأول',()=>reorder(j,0),'quiet')],
          h('details',{open:!!st.note||!!st.time},h('summary',null,'وقت وملاحظة'),
            h('div',{class:'row'},time,button('مسح الوقت',()=>{time.value='';delete st.time})),
            heading(st,'note','ملاحظة تظهر للزبون','مثلاً، القعدة على النهر',100)),
          stops.length>1&&button('حذف',()=>{stops.splice(j,1);refresh(Math.min(j,stops.length-1))},'bad','حذف المحطة '+(j+1))));
    }));
    const addStops=button('＋ أضف محطات',()=>picker('اختار المحطات بالترتيب',selected=>{
      const start=stops.length;
      stops.push(...selected.map(v=>({place_id:v.id})));
      refresh(start);
    },stops.map(st=>st.place_id),()=>again(stops.length-1),true),'hc-plus hc-add-stops');
    const chooseBanner=()=>picker('اختار مكان',v=>{c.place_id=v.id;again()},[],()=>again());
    const file=h('input',{type:'file',accept:'image/*',hidden:true});
    const photo=button(c.image?'تبديل الصورة':'رفع صورة',()=>file.click());
    const apply=button('تم',()=>{
      if(banner&&!c.title?.trim()){error.textContent='اكتب عنوان للبانر';return;}
      if(!sync())return;
      editCards(r,a=>a[i]=c,i);
    },'main');
    file.onchange=async()=>{
      if(!file.files[0])return;
      apply.disabled=photo.disabled=true;photo.textContent='جاري الرفع…';
      const controls=[...dialog.querySelectorAll('button:enabled,select:enabled')].filter(el=>!el.closest('.hc-sheet-title'));
      controls.forEach(el=>el.disabled=true);
      try{c.image=await uploadPhoto(file.files[0],'banner');if(dialog.open&&file.isConnected)again()}
      catch(e){
        controls.forEach(el=>el.disabled=false);
        error.textContent=why(e);apply.disabled=photo.disabled=false;photo.textContent='إعادة الرفع';
      }
    };
    const list=cards(r);
    const transfer=h('select',{onchange:e=>{
      const dest=s.sections.find(x=>x.id===e.target.value);
      if(!dest||!sync()){e.target.value='';return;}
      const target=copy(cards(dest)), from=copy(list); from.splice(i,1);target.push(c);
      change(()=>{setCards(r,from);setCards(dest,target)},[dest.id,target.length-1]);
    }},h('option',{value:''},'نقل إلى صف آخر…'),
      s.sections.filter(x=>x!==r&&x.id!=='banners').map(x=>h('option',{value:x.id},label(x))));
    function shift(to){
      if(!sync())return;
      editCards(r,a=>{a.splice(i,1);a.splice(to,0,c)},to);
    }
    const isPlan=r.id==='plans'||stops.length>1||stops.some(st=>st.time||st.note);
    sheet(banner?'تعديل البانر':isPlan?(fresh?'خطة جديدة':'تعديل الخطة'):p?.name||'تعديل البطاقة',
      banner?[button([portrait(p,c.image||art(p)),h('span',null,h('b',null,p?.name||'اختيار مكان'),h('small',null,p?.area||'')),'تبديل'],chooseBanner,'hc-hit'),
        c.place_id&&button('بدون رابط',()=>{delete c.place_id;again()})]:[
        h('div',{class:'hc-title'},h('b',null,'المحطات ('+stops.length+')'),addStops),
        stationList,
        isPlan&&button('معاينة المسار',()=>{if(sync())itinerary(c.title?.trim()||label(r),stops,()=>again())},'quiet hc-preview-route')
      ],
      heading(c,'title','العنوان',p?.name),heading(c,'subtitle','الوصف','اختياري',90),heading(c,'action','نص الزر',isPlan?'شوف الخطة':'شوف المكان',25),
      c.image&&h('div',{class:'hc-cover'},portrait(p,c.image)),
      h('div',{class:'row wrap'},file,photo,c.image&&button('إزالة الصورة',()=>{delete c.image;again()}),
        button(c.active===false||c.visible===false?'إظهار البطاقة':'إخفاء البطاقة',()=>{
          const hide=c.active!==false&&c.visible!==false;c.active=c.visible=!hide;again();
        })),
      h('div',{class:'row wrap'},!fresh&&i>0&&button('قبل',()=>shift(i-1)),
        i<list.length-1&&button('بعد',()=>shift(i+1)),
        !fresh&&button('نسخ',()=>{if(sync())editCards(r,a=>a.splice(i+1,0,c),i+1)})),
      !banner&&!fresh?transfer:h('span'),error,
      h('div',{class:'hc-actions'},apply,!fresh&&button('إزالة من الصف',()=>remove(r,i),'bad')));
    dismiss=()=>{
      const original=copy(list[i]||{});
      const before=stopsOf(original);
      if(!banner&&before.length)setStops(original,before);
      const current=copy(c);
      if(!banner&&stops.length)setStops(current,stops);
      if(signature(original)===signature(current)||confirm('تغلق البطاقة وتلغي التعديلات اللي ما ثبّتها بزر تم؟'))close();
    };
    if(!banner&&window.Sortable&&stops.length>1)new window.Sortable(stationList,{
      handle:'.hc-handle',animation:150,ghostClass:'ghost',onEnd:e=>reorder(e.oldIndex,e.newIndex)
    });
    if(Number.isInteger(focus))stationList.children[focus]?.scrollIntoView?.({block:'nearest'});
  }
  function rowSettings(r){
    const draft=copy(r), i=s.sections.indexOf(r), isNew=i<0;
    const cols=h('select',{onchange:e=>draft.columns=Number(e.target.value)},
      ['سحب أفقي','عمود واحد','عمودين','٣ أعمدة','٤ أعمدة'].map((text,j)=>h('option',{value:String(j),selected:j===(draft.columns||0)},text)));
    const explanation=h('p',{class:'hint'},auto(r)
      ?'أول تعديل على البطاقات يثبّت الأماكن الظاهرة بهذا الصف. تگدر ترجع للتلقائي من هنا.'
      :'تعديلاتك تخص هذا الصف فقط. الأماكن تبقى بالدليل والخريطة.');
    const done=button(isNew?'اختار أول مكان':'تم',()=>{
      if(isNew){
        picker('أول مكان بالصف',p=>change(()=>{
          draft.cards=[{place_id:p.id}];s.sections.push(draft);
        },[draft.id,0]),[],()=>rowSettings(draft));return;
      }
      change(()=>{
        if(draft.columns&&auto(r)&&cards(r).length)draft.cards=copy(cards(r));
        Object.assign(r,draft);
      },[r.id]);
    },'main');
    sheet(isNew?'صف جديد':label(r),heading(draft,'title','عنوان الصف',label(r)),field('توزيع البطاقات',cols),explanation,
      h('div',{class:'row wrap'},i>0&&button('↑ لفوگ',()=>moveRow(i,i-1)),i>=0&&i<s.sections.length-1&&button('↓ لجوه',()=>moveRow(i,i+1)),
        !['plans','banners'].includes(r.id)&&button('إضافة عدة أماكن',()=>{
          const list=copy(cards(r));
          picker('بطاقة لكل مكان',selected=>{
            const first=list.length;
            list.push(...selected.map(p=>({place_id:p.id})));
            change(()=>{
              if(isNew)s.sections.push(draft);
              else Object.assign(r,draft);
              setCards(isNew?draft:r,list);
            },[r.id,first]);
          },list.map(c=>c.place_id),()=>isNew?rowSettings(draft):rowSettings(r),true);
        }),
        !isNew&&cards(r).length>0&&r.id!=='banners'&&button('نسخ الصف',()=>{
          const clone={...draft,id:'custom-'+crypto.randomUUID(),title:'نسخة من '+label(draft),cards:copy(cards(r))};
          change(()=>s.sections.splice(i+1,0,clone),[clone.id]);
        }),
        !isNew&&button(r.visible===false?'إظهار الصف':'إخفاء الصف',()=>change(()=>r.visible=r.visible===false))),
      h('div',null,!custom(r)&&r.cards?.length>0&&button('رجّع الاقتراحات التلقائية',()=>{
        if(confirm('تلغي اختياراتك اليدوية لهذا الصف؟'))change(()=>{r.cards=[];r.columns=0;r.visible=true});
      }),!isNew&&custom(r)&&button('حذف الصف',()=>change(()=>s.sections.splice(i,1)),'bad')),
      h('div',{class:'hc-actions'},done));
  }
  function headerSettings(){
    const draft={headline:s.headline,searchHint:s.searchHint,accent:s.accent||'#093AE0'};
    sheet('أعلى الرئيسية',heading(draft,'headline','العنوان','وين نطلع الليلة؟'),
      heading(draft,'searchHint','عبارة البحث','دوّر على مكان أو فعالية'),
      field('اللون الرئيسي',h('input',{type:'color',value:draft.accent,oninput:e=>draft.accent=e.target.value})),
      button('تم',()=>change(()=>Object.assign(s,draft)),'main'));
  }
  function cardView(r,c,i,hero,native){
    const p=get(c.place_id);
    const stops=stopsOf(c), available=stops.filter(st=>get(st.place_id));
    const hasPlan=available.length>1||available.some(st=>st.time||st.note);
    const next=get(available[1]?.place_id);
    if(preview&&(c.visible===false||c.active===false||(!p&&(r.id!=='banners'||c.place_id))))return null;
    const title=c.title?.trim()||(hero?(p?.area?'سهرة في '+p.area:'ليلة ببغداد'):p?.name)||'مكان غير متاح';
    const subtitle=c.subtitle?.trim()||[title!==p?.name&&p?.name,next?.name].filter(Boolean).join(' · ');
    const image=c.image||(hero&&(!art(p)||(i===0&&auto(r)))?'/tigris.webp':art(p));
    const face=button([
      portrait(p,image),
      native&&r.id==='top'&&h('span',{class:'hc-rank'},String(i+1)),
      hero&&h('span',{class:'hc-badge'},'✦ '+label(r)),
      h('span',{class:'hc-caption'},
        !preview&&available.length<stops.length&&h('span',{class:'hc-alert'},'محطة غير متاحة'),
        h('b',null,title),
        native?h('small',null,h('span',{class:'hc-star'},'★ '),p?.review_count?Number(p.rating).toFixed(1):'جديد','  ·  ',p?.area):
          [subtitle&&h('small',null,subtitle),p&&h('strong',null,c.action||(hasPlan?'شوف الخطة ←':'شوف المكان ←'),available.length>2?' · '+available.length+' محطات':'')])
    ],()=>preview?itinerary(title,available):editCard(r,i,c),'hc-face',(preview?'معاينة ':'تعديل ')+title);
    face.disabled=preview&&!hasPlan;
    return h('div',{class:'hc-cell'+(native?' simple':'')+(hero?' hero':'')+(c.visible===false||c.active===false?' faded':''),'data-index':String(i)},face,
      !preview&&button('×',()=>remove(r,i),'hc-x','إزالة '+title+' من الصف'),
      !preview&&button('⠿',()=>editCard(r,i,c),'hc-grip','ترتيب '+title));
  }
  function renderRow(r){
    if(r.visible===false&&preview)return;
    const items=cards(r);
    const hero=r.id==='plans'&&!r.columns&&(auto(r)||items.every(c=>!c.subtitle&&!c.action&&!c.image));
    const native=['nearby','top'].includes(r.id)&&!r.columns&&items.every(c=>!c.title&&!c.subtitle&&!c.image&&!c.second&&!c.stops?.length&&!c.action);
    const hidden=r.visible===false;
    const headingButton=button(label(r),()=>rowSettings(r),'hc-label');
    const head=h('div',{class:'hc-title'},!preview&&button('⠿',()=>rowSettings(r),'hc-row-grip','ترتيب '+label(r)),
      preview?h('h2',null,label(r)):headingButton,
      !preview&&button(hidden?'إظهار':r.id==='plans'?'＋ خطة':'＋ مكان',()=>hidden?change(()=>r.visible=true):add(r),'hc-plus'),
      !preview&&button('•••',()=>rowSettings(r),'hc-more','خيارات '+label(r)));
    const block=h('section',{class:'hc-block','data-id':r.id});
    if (r.columns || !auto(r)) block.classList.add('pinned');
    if(!preview||!hero)block.append(head);
    if(hidden){block.classList.add('muted');return block}
    if(!items.length){
      if(r.id==='ask')block.append(button([h('b',null,label(r)),h('small',null,'خلّي Outly يختارلك')],()=>{if(!preview)rowSettings(r)},'hc-ask'));
      else if(preview)return;
      else block.append(h('small',{class:'hint'},({recent:'هذا الصف يختلف حسب سجل كل زبون',events:'يظهر عند توفر فعاليات',offers:'يظهر عند توفر عروض',banners:'أضف بانر ليظهر هنا'})[r.id]||'أضف مكان حتى يظهر الصف'));
      return block;
    }
    const n=r.columns||0;
    const strip=h('div',{class:'hc-strip '+(n?'grid':'rail')+(hero?' plans':'')+' type-'+r.id.split('-')[0]},
      items.map((c,i)=>cardView(r,c,i,hero,native)));
    if(!strip.children.length)return;
    if(n)strip.style.setProperty('--n',String(n));
    strip.dataset.cols=String(n);
    block.append(strip);
    if(!preview&&window.Sortable)new window.Sortable(strip,{handle:'.hc-grip',animation:150,ghostClass:'ghost',onEnd:e=>{
      if(e.oldIndex!==e.newIndex)move(r,e.oldIndex,e.newIndex);
    }});
    return block;
  }
  function indexHome(){
    const results=h('div',{class:'hc-index-results'});
    const search=h('input',{type:'search',placeholder:'اسم مكان، محطة، صف أو منطقة','aria-label':'بحث بالرئيسية',oninput:filter});
    const scope=h('select',{'aria-label':'عرض',onchange:filter},
      [['all','كل المحتوى'],['plans','خطط متعددة المحطات'],['off','المخفي'],['missing','أماكن غير متاحة']].map(([value,name])=>h('option',{value},name)));
    function filter(){
      const q=normalize(search.value);
      const groups=[];
      for(const r of s.sections){
        const matches=[];
        const rowMatch=normalize(label(r)).includes(q);
        cards(r).forEach((c,i)=>{
          const stops=stopsOf(c);
          const venues=stops.map(st=>get(st.place_id));
          const missing=venues.some(p=>!p);
          const off=r.visible===false||c.visible===false||c.active===false;
          if((scope.value==='missing'&&!missing)||(scope.value==='off'&&!off)||(scope.value==='plans'&&stops.length<2))return;
          if(!rowMatch&&!normalize([c.title,c.subtitle,...venues.flatMap(v=>[v?.name,v?.area]),...stops.map(st=>st.note)].join(' ')).includes(q))return;
          const info=[off&&'مخفي',missing&&'مكان غير متاح',stops.length>1&&stops.length+' محطات',venues[0]?.area].filter(Boolean).join(' · ');
          matches.push(button([portrait(venues[0],c.image||art(venues[0])),h('span',null,h('b',null,c.title||venues[0]?.name||'مكان غير متاح'),h('small',null,info)),'تعديل'],
            ()=>editCard(r,i,c),'hc-hit'));
        });
        if(matches.length||rowMatch&&(scope.value==='all'||(scope.value==='off'&&r.visible===false))){
          groups.push(h('section',null,button(label(r)+(r.visible===false?' · مخفي':''),()=>rowSettings(r),'quiet'),matches));
        }
      }
      results.replaceChildren(...groups);
      if(!groups.length)results.append(h('p',{class:'hint'},scope.value==='missing'&&!q?'كل الأماكن المرتبطة متاحة.':'ماكو نتيجة مطابقة.'));
    }
    filter();
    sheet('بحث بالرئيسية',search,scope,results);
  }
  function draw(focus){
    const old=new Map([...body.querySelectorAll('.hc-strip')].map(x=>[x.parentElement.dataset.id,x.scrollLeft]));
    for(const el of body.querySelectorAll('.hc-strip,.hc-rows'))window.Sortable?.get?.(el)?.destroy();
    const rows=h('div',{class:'hc-rows'});
    for(const r of s.sections){const el=renderRow(r);if(el)rows.append(el)}
    if(!preview&&window.Sortable)new window.Sortable(rows,{handle:'.hc-row-grip',animation:150,ghostClass:'ghost',onEnd:e=>{
      if(e.oldIndex!==e.newIndex)moveRow(e.oldIndex,e.newIndex);
    }});
    const top=button([
      h('span',{class:'hc-brand'},h('i',{dir:'ltr'},'Outly ✦'),h('span',null,'بغداد ﹀')),
      h('span',{class:'hc-headline'},s.headline?.trim()||'وين نطلع الليلة؟'),
      h('span',{class:'hc-search'},'⌕  '+(s.searchHint?.trim()||'دوّر على مكان أو فعالية'),'  ☷')
    ],()=>{if(!preview)headerSettings()},'hc-header');
    body.replaceChildren(top,h('div',{class:'hc-filters'},['سهرة','قهوة','عشاء','لعب'].map(t=>h('span',null,t))),rows);
    root.classList.toggle('hc-preview',preview);
    undo.disabled=!history.length||preview;
    redo.disabled=!future.length||preview;
    draftBar.replaceChildren();
    if(dirty)draftBar.append(persisted?'مسودة محفوظة بهذا التبويب بس':'مسودة غير محفوظة',button('إلغاء التعديلات',()=>{
      if(confirm('ترجع للنسخة المنشورة وتلغي تعديلات المسودة؟'))change(()=>s=copy(published));
    },'quiet'));

    toggle.textContent=preview?'رجوع للتعديل':'معاينة';
    save.disabled=!dirty;save.textContent=dirty?'نشر التغييرات':'تم الحفظ';
    for(const el of rows.querySelectorAll('.hc-strip'))el.scrollLeft=old.get(el.parentElement.dataset.id)||0;
    if(focus){
      const target=[...rows.children].find(el=>el.dataset.id===focus[0]);
      (target?.querySelector('[data-index="'+focus[1]+'"]')||target)?.scrollIntoView?.({block:'nearest',inline:'nearest'});
    }
  }
  function step(from,to){
    if(!from.length)return;
    to.push(s);s=from.pop();keepDraft();draw();
  }
  const undo=button('تراجع',()=>step(history,future));
  const redo=button('إعادة',()=>step(future,history),'quiet hc-redo','إعادة آخر تعديل');
  const toggle=button('معاينة',()=>{preview=!preview;draw()});
  const save=button('نشر التغييرات',async()=>{
    if(!dirty||saving)return;
    const channels=s.accent?.match(/[0-9a-f]{2}/gi)?.map(x=>parseInt(x,16)/255).map(x=>x<=.04045?x/12.92:((x+.055)/1.055)**2.4);
    if(s.accent!==state.settings.accent&&channels&&1.05/(.05+channels[0]*.2126+channels[1]*.7152+channels[2]*.0722)<4.5){
      toast('اختار لون أغمق من أعلى الرئيسية حتى ينقري النص الأبيض');return;
    }
    saving=true;root.inert=true;save.textContent='جاري النشر…';
    try{
      const current=await db.from('app_settings').select('data').single();
      if(current.error)throw current.error;
      if(signature(current.data.data)!==baseline)throw Error('تغيّر المحتوى بجلسة ثانية. حدّث الصفحة قبل النشر حتى ما تضيع التعديلات.');
      await rpc('admin_save_settings',{p:s});
      history.length=future.length=0;state.settings=copy(s);
      baseline=signature(s);published=copy(s);keepDraft();
      toast('اننشرت الرئيسية. اسحب للتحديث بالتطبيق الداعم.');
    }catch(e){toast(why(e))}
    finally{saving=false;root.inert=false;draw()}
  },'main');
  const addRow=button('＋ صف',()=>rowSettings({id:'custom-'+crypto.randomUUID(),title:'',columns:2,visible:true,cards:[]}), 'hc-add');
  const browse=button('⌕ بحث بالرئيسية',indexHome,'quiet hc-index');
  root.append(h('div',{class:'hc-tools'},save,undo,toggle,redo,addRow),draftBar,
    h('div',{class:'hc-tips'},browse,h('span',null,'اضغط بطاقة للتعديل واسحب ⠿ للترتيب')),body,dialog);
  draw();
  return root;
}
