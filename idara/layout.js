import {h,state,field,busy,uploadPhoto} from './app.js';

export function layoutEditor(s, names) {
  const rows=s.sections, list=h('div'), preview=h('div',{class:'mock'});
  const btn=(label,fn)=>h('button',{type:'button',onclick:fn},label);
  const text=(obj,key,label,limit=60)=>field(label,h('input',{value:obj[key]||'',maxLength:limit,oninput:e=>{obj[key]=e.target.value;paint()}}));
  const venues=state.places.filter(p=>p.is_active&&!p.is_demo);
  const place=(c,key,label)=>field(label,h('select',{onchange:e=>{c[key]=e.target.value;paint()}},
    h('option',{value:''},'اختر المكان'),venues.map(p=>h('option',{value:p.id,selected:p.id===c[key]},p.name+' · '+p.area))));
  const visible=(o)=>h('label',{class:'switch'},'ظاهر',h('input',{type:'checkbox',checked:o.visible!==false,onchange:e=>{o.visible=e.target.checked;paint()}}));
  function move(a,i,j){a.splice(j,0,...a.splice(i,1));draw()}
  const controls=(a,i,remove)=>h('div',{class:'row wrap'},visible(a[i]),
    i>0&&btn('↑ قبل',()=>move(a,i,i-1)),i<a.length-1&&btn('↓ بعد',()=>move(a,i,i+1)),
    remove&&btn('حذف',()=>{if(confirm('تحذف هذا العنصر من التصميم؟')){a.splice(i,1);draw()}}));
  function drag(el,a){
    if(!window.Sortable||window.Sortable.get?.(el))return;
    new window.Sortable(el,{handle:'.drag',animation:150,ghostClass:'ghost',onEnd:e=>move(a,e.oldIndex,e.newIndex)});
  }
  const label=r=>r.title?.trim()||names[r.id]||'صف مخصص';
  function paint(){
    preview.replaceChildren(h('b',null,s.headline||'وين نطلع الليلة؟'),rows.filter(r=>r.visible!==false).map(r=>
      h('div',{class:'sample'},label(r),h('div',{class:'tiles',style:'--cols:'+(Number(r.columns)||1)},
       (r.cards||[]).filter(c=>c.visible!==false).map(c=>h('span',null,c.title||venues.find(p=>p.id===c.place_id)?.name||'بطاقة'))))));
  }
  const grip=()=>h('span',{class:'drag'},'⠿');
  function picture(c){
    const input=h('input',{type:'file',accept:'image/*',hidden:true});
    const upload=btn('رفع صورة',()=>input.click());
    input.onchange=()=>input.files[0]&&busy(upload,async()=>{c.image=await uploadPhoto(input.files[0],'banner');draw()});
    return h('div',null,c.image&&h('img',{src:c.image,alt:'صورة البطاقة',style:'width:100%;max-height:140px;object-fit:cover'}),input,upload,
      c.image&&btn('رجوع لصورة المكان',()=>{delete c.image;draw()}));
  }
  function draw(){
    list.replaceChildren(...rows.map((r,i)=>{
      const custom=r.id.startsWith('custom-'), editable=r.id!=='banners';
      const body=h('details',{open:r.expanded===true,ontoggle:e=>r.expanded=e.target.open},
        h('summary',null,'تعديل النص والتوزيع'),text(r,'title','عنوان القسم'));
      if(editable){
        r.cards ||= [];
        const cards=h('div');
        const columns=h('select',{onchange:e=>{r.columns=Number(e.target.value);paint()}},
          ['سحب أفقي','عمود واحد','عمودين','٣ أعمدة','٤ أعمدة'].map((v,j)=>h('option',{value:String(j),selected:j===(r.columns||0)},v)));
        body.append(field('التوزيع',columns));
        if(!custom)body.append(h('p',{class:'hint'},'إضافة بطاقات تستبدل المحتوى التلقائي لهذا الصف. احذف البطاقات حتى يرجع تلقائي.'));
        cards.append(...r.cards.map((c,j)=>h('div',{class:'card'},grip(),' بطاقة '+(j+1),controls(r.cards,j,true),
          text(c,'title','النص الرئيسي أو اتركه لاسم المكان'),text(c,'subtitle','الوصف',90),
          place(c,'place_id','المكان'),place(c,'second','محطة ثانية اختيارية'),
          text(c,'action','نص الزر',25),picture(c),
          btn('نسخ البطاقة',()=>{r.cards.splice(j+1,0,{...c});draw()}),
          field('نقل إلى صف آخر',h('select',{onchange:e=>{
            const dest=rows.find(x=>x.id===e.target.value);if(!dest)return;
            r.cards.splice(j,1);dest.cards.push(c);dest.expanded=true;draw();
          }},h('option',{value:''},'اختر الصف'),rows.filter(x=>x!==r&&x.id!=='banners').map(x=>h('option',{value:x.id},label(x))))))));
        drag(cards,r.cards);
        body.append(cards,btn('＋ أضف بطاقة',()=>{r.cards.push({});r.expanded=true;draw()}));
      }
      return h('article',{class:'card'},h('div',{class:'row'},grip(),h('b',null,(i+1)+' · '+label(r))),controls(rows,i,custom),body);
    }));
    paint();
  }
  const add=btn('＋ أضف صف جديد',()=>{
    rows.push({id:'custom-'+crypto.randomUUID(),title:'صف جديد',columns:2,visible:true,expanded:true,cards:[{}]});
    draw();list.lastChild.scrollIntoView?.({block:'center'});
  });
  draw();drag(list,rows);
  const layout=h('div',null,text(s,'headline','عنوان الرئيسية'),text(s,'searchHint','نص البحث'),
    h('details',null,h('summary',null,'معاينة توزيع الصفوف'),preview),list,add);
  function validate(){
    for(const r of rows){
      delete r.expanded;
      if(r.visible===false)continue;
      if(r.id.startsWith('custom-')&&!r.cards.some(c=>c.visible!==false))throw Error('ضيف بطاقة ظاهرة في '+label(r));
      for(const c of r.cards||[]){
        if(c.visible===false)continue;
        if(!venues.some(p=>p.id===c.place_id))throw Error('اختار مكان متاح في '+label(r));
        if(c.second&&(c.second===c.place_id||!venues.some(p=>p.id===c.second)))throw Error('راجع المحطة الثانية في '+label(r));
      }
    }
  }
  return {layout,validate};
}
