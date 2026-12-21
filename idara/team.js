import { h, state, rpc, busy, field, toast, why, show } from './app.js';

export function teamView() {
  const list = h('div', {'aria-live':'polite'});
  const result = h('div', {'aria-live':'polite'});
  const email = h('input', {type:'email', required:true, dir:'ltr', placeholder:'name@example.com',
    oninput:()=>result.replaceChildren()});
  const search = h('button', {type:'submit',class:'main'}, 'بحث عن حساب');
  const button = (text, onclick, cls='quiet') => h('button',{type:'button',class:cls,onclick},text);
  const roleName = r => r==='owner'?'مالك':'موظف';
  const uid = state.uid;
  let revision = 0;
  async function reload() {
    const version = ++revision;
    list.replaceChildren('جاري تحميل الفريق…');
    try {
      const rows = await rpc('admin_members');
      if(version!==revision || uid!==state.uid) return;
      list.replaceChildren(h('h2',null,'الحسابات المرتبطة ('+rows.length+')'),
        !rows.length && h('p',{class:'hint'},'بعد ماكو حسابات مرتبطة.'),
        ...rows.map(m=>h('article',{class:'card'},
          h('strong',null,m.display_name || m.email),h('bdi',{class:'hint'},m.email),
          h('p',null,roleName(m.role)+' · '+m.place_name),
          button('إلغاء الربط', e=>busy(e.currentTarget,async()=>{
            if(!confirm('تلغي ربط '+m.email+' بمكان '+m.place_name+'؟ الحساب يبقى موجود.'))return;
            await rpc('admin_remove_member',{p_user:m.user_id,p_place:m.place_id});
            await reload(); toast('انلغى الربط');
          }),'bad'))));
    } catch(e) {
      if(version===revision)list.replaceChildren(h('p',{class:'err'},why(e)),button('إعادة المحاولة',reload));
    }
  }
  function find(e) {
    e.preventDefault();
    const address=email.value.trim().toLowerCase();
    result.replaceChildren();
    busy(search,async()=>{
      const [account]=await rpc('admin_find_user',{p_email:address});
      if(email.value.trim().toLowerCase()!==address || uid!==state.uid)return;
      if(!account)return result.replaceChildren('ما لقينا حساب مسجل بهذا الإيميل.');
      const places = state.places.filter(p=>p.is_active && !p.is_demo);
      const venue = h('select',null,h('option',{value:''},'اختار المكان'),
        places.map(p=>h('option',{value:p.id},p.name+' · '+p.area)));
      const role = h('select',null,h('option',{value:'staff'},'موظف'),h('option',{value:'owner'},'مالك'));
      result.replaceChildren(h('p',null,account.display_name,' · ',h('bdi',null,account.email)),
        field('المكان',venue),field('الصلاحية',role),
        h('p',{class:'hint'},'إذا الحساب مرتبط بهذا المكان، راح تتحدث صلاحيته.'),
        button('حفظ الربط',ev=>busy(ev.currentTarget,async()=>{
          const place=places.find(p=>p.id===venue.value);
          if(!place)return toast('اختار مكان أولاً');
          if(!confirm('تثبّت '+account.email+' بصفة '+roleName(role.value)+' في '+place.name+'؟'))return;
          await rpc('admin_set_member',{p_user:account.id,p_place:place.id,p_role:role.value});
          if(email.value.trim().toLowerCase()===address){result.replaceChildren();email.value='';}
          await reload();toast('انحفظ الربط');
        }),'main'));
    });
  }
  reload();
  return h('section',{class:'team'},button('→ الأماكن',()=>show('places')),
    h('h1',null,'المالكين والموظفين'),
    h('form',{class:'card',onsubmit:find},field('إيميل الحساب المسجّل',email),search,result),list);
}
