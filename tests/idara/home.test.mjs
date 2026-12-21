// Run with Node 24 and jsdom. No live Supabase requests or credentials.
import {JSDOM} from 'jsdom';
import assert from 'node:assert/strict';
import {test} from 'node:test';

global.document=new JSDOM('<main id="app"></main><div id="toast"></div>',{url:'https://example.org'}).window.document;
global.window=document.defaultView;
window.HTMLDialogElement.prototype.showModal=function(){this.open=true};
window.HTMLDialogElement.prototype.close=function(){this.open=false};
global.scrollTo=()=>{};
let accept=true;
global.confirm=()=>accept;

const venues=Array.from({length:16},(_,i)=>({
  id:'v'+i,name:'Venue '+i,is_active:i!==15,is_demo:i===14,
  area:i<10?'Downtown':'North',category:i%2?'restaurant':'cafe',gallery:[],rating:5-i/10
}));
let config={sections:[{id:'plans',cards:[{place_id:'v1',second:'v2'}]}],banners:[]};
let writes=0,teamWrite;
const db={
  auth:{getSession:async()=>({data:{session:{user:{id:'admin'}}}})},
  from(){return {select(){return this},eq(){return this},order(){return {data:[]}},
    maybeSingle(){return {data:{is_admin:true}}},single(){return {data:{data:structuredClone(config)}}}}},
  async rpc(name,args){
    if(name==='admin_places')return {data:venues};
    if(name==='admin_save_settings'){writes++;config=structuredClone(args.p);return {data:null}}
    if(name==='admin_members')return {data:[
      {role:'owner',user_id:'owner',place_id:'v1',display_name:'Guest',place_name:'One'},
      {role:'staff',user_id:'worker',place_id:'v2',display_name:'Staff',place_name:'Two'}]};
    if(name==='admin_set_member'){teamWrite=args;return {data:null}}
    throw Error(name);
  }
};
global.supabase={createClient:()=>db};
const {show}=await import(process.env.IDARA_MODULE||'../../idara/app.js');
const next=()=>new Promise(r=>setTimeout(r,10));
const all=s=>[...document.querySelectorAll(s)];
const q=s=>{const el=document.querySelector(s);assert(el,s);return el};
const tap=s=>q(s).click();
function type(s,value,ev='input'){
  q(s).value=value;
  q(s).dispatchEvent(new window.Event(ev));
}
function click(t){
  const b=all('dialog button').find(el=>el.textContent===t);
  assert(b,t);b.click();
}
const plans='[data-id=plans] ';
const hit=id=>'.hc-results .hc-hit[data-id="'+id+'"]';
const last=plans+'.hc-cell:last-child .hc-face';
const cards=()=>config.sections[0].cards;
await next();

test('legacy two stops, multi-select, order, details, preview, draft and publish',async()=>{
  tap(plans+'.hc-face');
  assert.equal(all('.hc-station').length,2);
  tap('.hc-add-stops');
  assert.equal(all('.hc-results button').length,12);
  assert(!document.querySelector(hit('v2')));
  assert(!document.querySelector(hit('v14')));
  assert(!document.querySelector(hit('v15')));
  type('dialog select[aria-label="المنطقة"]','North','change');
  type('dialog select[aria-label="التصنيف"]','cafe','change');
  assert.equal(all('.hc-results button').length,2);
  tap(hit('v12'));tap(hit('v10'));tap(hit('v12'));tap(hit('v12'));
  tap('.hc-actions .main');
  assert.equal(all('.hc-station').length,4);
  type('.hc-station:last-child input[type=time]','20:10');
  type('.hc-station:last-child input:not([type=time])','  By the window  ');
  tap('.hc-station:last-child .hc-step-tools .quiet');
  tap('.hc-preview-route');
  assert.equal(q('.hc-route li b').textContent,'Venue 12');
  assert.equal(q('.hc-route time').textContent,'20:10');
  assert.equal(q('.hc-route p').textContent,'By the window');
  click('رجوع للتعديل');click('تم');
  assert.equal(writes,0);
  tap('.hc-tools button:nth-child(2)');
  assert.equal(window.sessionStorage.length,0);
  tap('.hc-redo');
  show('places');show('look');
  assert.match(q('.hc-draft').textContent,/مسودة/);
  tap('.hc-tools button:nth-child(3)');tap(plans+'.hc-face');
  assert.equal(all('.hc-route li').length,4);
  tap('dialog .hc-sheet-title button');tap('.hc-tools button:nth-child(3)');
  tap('.hc-tools .main');await next();
  assert.equal(writes,1);
  assert.equal(window.sessionStorage.length,0);
  const c=cards()[0];
  assert.deepEqual(c.stops.map(st=>st.place_id),['v12','v1','v2','v10']);
  assert.equal(c.place_id,'v12');assert.equal(c.second,'v1');
  assert.equal(c.stops[0].note,'By the window');
  assert.equal(c.stops[0].time,'20:10');
});

test('create a long plan, replace, reorder, remove, search and duplicate a row',async()=>{
  tap(plans+'.hc-plus');
  for(let i=0;i<12;i++)tap(hit('v'+i));
  tap('.hc-actions .main');
  assert.equal(all('.hc-station').length,12);
  tap('.hc-station .hc-hit');tap(hit('v13'));
  tap('.hc-station .hc-step:nth-child(2)');
  tap('.hc-station:nth-child(3) .bad');
  click('تم');
  tap('.hc-index');
  type('dialog input[type=search]','venue 13');
  tap('.hc-index-results .hc-hit');
  assert.equal(all('.hc-station').length,11);
  tap('dialog .hc-sheet-title button');
  tap(plans+'.hc-more');click('نسخ الصف');
  assert.equal(all('[data-id^=custom-] .hc-cell').length,2);
  tap('.hc-tools .main');await next();
  assert.equal(writes,2);
  assert.equal(cards().length,2);
  assert.equal(cards()[1].stops.length,11);
  assert.equal(cards()[1].place_id,'v1');
  assert.equal(cards()[1].second,'v13');
  assert.deepEqual(cards(),config.sections[1].cards);
});

test('return to a single venue, discard, guard concurrent saves',async()=>{
  tap(last);
  for(let i=0;i<10;i++)tap('.hc-station:last-child .bad');
  click('تم');
  tap('.hc-draft button');
  tap(last);assert.equal(all('.hc-station').length,11);
  for(let i=0;i<10;i++)tap('.hc-station:last-child .bad');
  click('تم');tap('.hc-tools .main');await next();
  assert.deepEqual(cards()[1],{place_id:'v1'});
  tap(plans+'.hc-x');
  config.headline='External edit';
  tap('.hc-tools .main');await next();
  assert.equal(writes,3);
  assert.equal(config.headline,'External edit');
});

test('role change is venue-scoped, filterable and confirmed',async()=>{
  show('team');await next();
  type('.team-search input','two');
  assert.equal(all('.team article').length,1);
  type('.team-search select','owner','change');
  assert.equal(all('.team article').length,0);
  type('.team-search select','staff','change');
  accept=false;tap('.team article .quiet');await next();
  assert.equal(teamWrite,undefined);
  accept=true;tap('.team article .quiet');await next();
  assert.deepEqual(teamWrite,{p_user:'worker',p_place:'v2',p_role:'owner'});
});

test('new row can add many places as individual cards in selection order',async()=>{
  config.headline=undefined;
  show('look');
  tap('.hc-add');
  type('dialog input','A weekend');
  click('إضافة عدة أماكن');
  tap(hit('v8'));tap(hit('v4'));tap(hit('v7'));tap('.hc-actions .main');
  const names=all('.hc-block:last-child .hc-caption b').map(el=>el.textContent);
  assert.deepEqual(names,['Venue 8','Venue 4','Venue 7']);
});

test('discovery order prioritizes manual placement with featured as a fallback',async()=>{
  const {appOrder}=await import(process.env.IDARA_MODULE||'../../idara/app.js');
  const list=[{id:'b',rating:5},{id:'c',rating:1,sort_order:2},{id:'a',featured:true},{id:'d',sort_order:1}];
  assert.deepEqual(list.sort(appOrder).map(v=>v.id),['d','c','a','b']);
});
