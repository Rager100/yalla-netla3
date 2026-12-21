import { h, db, state, field, uploadPhoto, rpc, toast, why } from './app.js';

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
  const cards=places.map(p=>({place_id:p.id}));
  if (id==='nearby'||id==='top') return cards.slice(0,10);
  if (id==='plans') {
    return [...places.filter(p=>p.category==='restaurant'),...places.filter(p=>p.category!=='restaurant')].slice(0,3).map(p=>{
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
  const history=[];
  const places=state.places.filter(p=>p.is_active&&!p.is_demo).sort((a,b)=>
    (b.rating||0)-(a.rating||0)||(b.review_count||0)-(a.review_count||0)||
    Number(!!b.featured)-Number(!!a.featured)||(a.id<b.id?-1:a.id>b.id?1:0));
  const byId=new Map(places.map(p=>[p.id,p]));
  const get=id=>byId.get(id);
  s.sections ||= [];
  s.banners ||= [];
  for(const id in names)if(!s.sections.some(r=>r.id===id))s.sections.push({id,visible:true});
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
    if(saving || (dirty&&!confirm('تترك التعديلات بدون حفظ؟')))return false;
    window.removeEventListener('beforeunload',beforeLeave);
    return true;
  };
  const close=()=>{if(dialog.open)dialog.close()};
  function sheet(title,...nodes) {
    dialog.replaceChildren(h('div',{class:'hc-sheet-title'},h('h2',null,title),button('×',close,'quiet','إغلاق')), ...nodes);
    if(!dialog.open)dialog.showModal();
    dialog.scrollTop=0;
  }
  function change(fn,focus) {
    history.push(copy(s));
    if(history.length>30)history.shift();
    fn(); dirty=true;close();draw(focus);
  }
  function setCards(r,next){
    if (r.id==='banners')s.banners=next;
    else r.cards=next;
    // Empty pinned rows must not silently repopulate the deleted venues.
    r.visible=next.length>0;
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
  function picker(title,select,skip='',back=null){
    const results=h('div',{class:'hc-results'});
    const search=h('input',{type:'search',placeholder:'اسم المطعم أو المنطقة', 'aria-label':'بحث بالأماكن',oninput:filter});
    function filter(){
      const q=normalize(search.value);
      const hits=places.filter(p=>p.id!==skip&&normalize([p.name,p.area,p.type_label].join(' ')).includes(q));
      results.replaceChildren(...hits.map(p=>button([portrait(p),h('span',null,h('b',null,p.name),h('small',null,[p.type_label,p.area].filter(Boolean).join(' · '))),'＋'],()=>select(p),'hc-hit')));
      if(!hits.length)results.append(h('p',{class:'hint'},'ماكو مكان ظاهر يطابق البحث.'));
    }
    filter();sheet(title,h('div',{class:'row'},back&&button('رجوع',back),search),results);
    search.focus();
  }
  function add(r){
    if(r.id==='banners')return editCard(r,cards(r).length,{});
    picker('أضف مكان إلى '+label(r),p=>{
      const pos=cards(r).length;
      editCards(r,a=>a.push({place_id:p.id}),pos);
    });
  }
  function editCard(r,i,source){
    const c=copy(source), fresh=i===cards(r).length, banner=r.id==='banners';
    const again=()=>editCard(r,i,c);
    const p=get(c.place_id), next=get(c.second);
    const pick=()=>picker('اختار مكان',v=>{
      if(v.id!==c.place_id){
        c.place_id=v.id;
        if(c.second===v.id)delete c.second;
        if(!banner){delete c.image; if(c.title===p?.name)delete c.title;}
      }
      again();
    },'',again);
    const file=h('input',{type:'file',accept:'image/*',hidden:true});
    const photo=button('رفع صورة',()=>file.click());
    const error=h('p',{class:'err',role:'alert'});
    const apply=button('تم',()=>{
      if(banner&&!c.title?.trim()){error.textContent='اكتب عنوان للبانر';return;}
      if(c.place_id&&c.place_id===c.second){error.textContent='اختار مكان ثاني للمحطة الثانية';return;}
      if(!banner&&!get(c.place_id)){error.textContent='اختار المكان';return;}
      editCards(r,a=>a[i]=c,i);
    },'main');
    file.onchange=async()=>{
      if(!file.files[0])return;
      apply.disabled=photo.disabled=true;photo.textContent='جاري الرفع…';
      try{c.image=await uploadPhoto(file.files[0],'banner');if(dialog.open&&file.isConnected)again()}
      catch(e){error.textContent=why(e);apply.disabled=photo.disabled=false;photo.textContent='إعادة الرفع'}
    };
    const list=cards(r);
    const transfer=h('select',{onchange:e=>{
      const dest=s.sections.find(x=>x.id===e.target.value);
      if(!dest)return;
      const target=copy(cards(dest)), from=copy(list); from.splice(i,1);target.push(c);
      change(()=>{setCards(r,from);setCards(dest,target)},[dest.id,target.length-1]);
    }},h('option',{value:''},'نقل إلى صف آخر…'),
      s.sections.filter(x=>x!==r&&x.id!=='banners').map(x=>h('option',{value:x.id},label(x))));
    sheet(p?.name||'تعديل البطاقة',
      button([portrait(p,c.image||art(p)),h('span',null,h('b',null,p?.name||'اختيار مكان'),h('small',null,p?.area||'')),'تبديل'],pick,'hc-hit'),
      banner&&p?button('بدون رابط',()=>{delete c.place_id;again()}):h('span'),
      h('div',{class:'row wrap'}, !banner&&button(next?'المحطة الثانية · '+next.name:'＋ محطة ثانية',()=>picker('المحطة الثانية',v=>{c.second=v.id;again()},c.place_id,again)),
        next&&button('إلغاء المحطة',()=>{delete c.second;again()})),
      heading(c,'title','العنوان',p?.name),heading(c,'subtitle','الوصف','اختياري',90),heading(c,'action','نص الزر','شوف المكان',25),
      h('div',{class:'row wrap'},file,photo,c.image&&button('إزالة الصورة',()=>{delete c.image;again()}),
        button(c.active===false||c.visible===false?'إظهار البطاقة':'إخفاء البطاقة',()=>{
          const hide=c.active!==false&&c.visible!==false;c.active=c.visible=!hide;again();
        })),
      h('div',{class:'row wrap'},!fresh&&i>0&&button('قبل',()=>move(r,i,i-1)),
        i<list.length-1&&button('بعد',()=>move(r,i,i+1)),
        !fresh&&button('نسخ',()=>editCards(r,a=>a.splice(i+1,0,c),i+1))),
      !banner&&!fresh?transfer:h('span'),error,
      h('div',{class:'hc-actions'},apply,!fresh&&button('إزالة من الصف',()=>remove(r,i),'bad')));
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
        },[draft.id,0]),'',()=>rowSettings(draft));return;
      }
      change(()=>{
        if(draft.columns&&auto(r)&&cards(r).length)draft.cards=copy(cards(r));
        Object.assign(r,draft);
      },[r.id]);
    },'main');
    sheet(isNew?'صف جديد':label(r),heading(draft,'title','عنوان الصف',label(r)),field('توزيع البطاقات',cols),explanation,
      h('div',{class:'row wrap'},i>0&&button('↑ لفوگ',()=>moveRow(i,i-1)),i>=0&&i<s.sections.length-1&&button('↓ لجوه',()=>moveRow(i,i+1)),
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
    const p=get(c.place_id),next=get(c.second);
    if(preview&&(c.visible===false||c.active===false||(!p&&r.id!=='banners')))return null;
    const title=c.title?.trim()||(hero?(p?.area?'سهرة في '+p.area:'ليلة ببغداد'):p?.name)||'مكان غير متاح';
    const subtitle=c.subtitle?.trim()||[title!==p?.name&&p?.name,next?.name].filter(Boolean).join(' · ');
    const image=c.image||(hero&&(!art(p)||(i===0&&auto(r)))?'/tigris.webp':art(p));
    const face=button([
      portrait(p,image),
      native&&r.id==='top'&&h('span',{class:'hc-rank'},String(i+1)),
      hero&&h('span',{class:'hc-badge'},'✦ '+label(r)),
      h('span',{class:'hc-caption'},h('b',null,title),
        native?h('small',null,h('span',{class:'hc-star'},'★ '),p?.review_count?Number(p.rating).toFixed(1):'جديد','  ·  ',p?.area):
          [subtitle&&h('small',null,subtitle),p&&h('strong',null,c.action||(next?'شوف الخطة ←':'شوف المكان ←'))])
    ],()=>editCard(r,i,c),'hc-face','تعديل '+title);
    face.disabled=preview;
    return h('div',{class:'hc-cell'+(native?' simple':'')+(hero?' hero':'')+(c.visible===false||c.active===false?' faded':''),'data-index':String(i)},face,
      !preview&&button('×',()=>remove(r,i),'hc-x','إزالة '+title+' من الصف'),
      !preview&&button('⠿',()=>editCard(r,i,c),'hc-grip','ترتيب '+title));
  }
  function renderRow(r){
    if(r.visible===false&&preview)return;
    const items=cards(r);
    const hero=r.id==='plans'&&!r.columns&&(auto(r)||items.every(c=>!c.subtitle&&!c.action&&!c.image));
    const native=['nearby','top'].includes(r.id)&&!r.columns&&items.every(c=>!c.title&&!c.subtitle&&!c.image&&!c.second&&!c.action);
    const hidden=r.visible===false;
    const headingButton=button(label(r),()=>rowSettings(r),'hc-label');
    const head=h('div',{class:'hc-title'},!preview&&button('⠿',()=>rowSettings(r),'hc-row-grip','ترتيب '+label(r)),
      preview?h('h2',null,label(r)):headingButton,
      !preview&&button(hidden?'إظهار':'＋ مكان',()=>hidden?change(()=>r.visible=true):add(r),'hc-plus'),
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
    toggle.textContent=preview?'رجوع للتعديل':'معاينة';
    save.disabled=!dirty;save.textContent=dirty?'نشر التغييرات':'تم الحفظ';
    for(const el of rows.querySelectorAll('.hc-strip'))el.scrollLeft=old.get(el.parentElement.dataset.id)||0;
    if(focus){
      const target=[...rows.children].find(el=>el.dataset.id===focus[0]);
      (target?.querySelector('[data-index="'+focus[1]+'"]')||target)?.scrollIntoView?.({block:'nearest',inline:'nearest'});
    }
  }
  const undo=button('تراجع',()=>{s=history.pop();dirty=true;draw()});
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
      dirty=false;history.length=0;state.settings=copy(s);
      baseline=signature(s);
      toast('اننشرت الرئيسية. اسحب للتحديث بالتطبيق الداعم.');
    }catch(e){toast(why(e))}
    finally{saving=false;root.inert=false;draw()}
  },'main');
  let baseline=signature(state.settings);
  const addRow=button('＋ صف',()=>rowSettings({id:'custom-'+crypto.randomUUID(),title:'',columns:2,visible:true,cards:[]}), 'hc-add');
  root.append(h('div',{class:'hc-tools'},save,undo,toggle,addRow),
    h('p',{class:'hc-tips'},'اضغط على البطاقة للتبديل، × لإزالتها من الصف، واسحب ⠿ للترتيب.'),body,dialog);
  draw();
  return root;
}
