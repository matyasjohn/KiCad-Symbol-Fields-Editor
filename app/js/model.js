/* KiCad Symbol Fields Editor – Datový model knihovny: symboly, pole, undo/redo, přejmenování, odvozené symboly */
"use strict";

/* ============================================================
   Library model
   ============================================================ */
const MANDATORY=['Reference','Value','Footprint','Datasheet','Description'];
const LABELS={ki_keywords:'Klíčová slova',ki_fp_filters:'Filtry pouzder'};
const BASECOLS=['Reference','Value','Footprint','Datasheet','Description','ki_keywords','ki_fp_filters'];

let lib=null;           // {text, root, syms[], version}
let columns=[];         // ['__name', field keys...]
let hiddenCols=new Set();
let layout={order:[],widths:{},hidden:[],side:0};
let colWidths=layout.widths;
let fileHandle=null, fileName='';
let undoStack=[], redoStack=[];
let view=[];            // indexes into lib.syms (after filter/sort)
const DEFAULT_SORT={col:'__name',dir:1};
let sortState={...DEFAULT_SORT};
let filterText='';
let act={r:0,c:1}, anchor={r:0,c:1};
let editing=null;
let pvUnit=1, pvStyle=1, pvSymName=null;

function buildLib(text){
  const root=parseSexpr(text);
  if(head(root)!=='kicad_symbol_lib') throw new Error('Toto není knihovna symbolů KiCad (kicad_symbol_lib)');
  const syms=[];
  for(const node of kids(root,'symbol')){
    const name=node.c[1].v;
    const propNodes=kids(node,'property');
    const entries=propNodes.map((p,ni)=>({key:p.c[1].v,value:p.c[2]&&p.c[2].t!=='l'?p.c[2].v:'',deleted:false,ni}));
    const ext=kid(node,'extends');
    const subs=kids(node,'symbol').map(sn=>{
      const nm=sn.c[1].v; const m=/_(\d+)_(\d+)$/.exec(nm);
      return {node:sn,name:nm,unit:m?+m[1]:0,style:m?+m[2]:1};
    });
    syms.push({node,origName:name,name,propNodes,entries,ext:ext?ext.c[1].v:null,extNode:ext?ext.c[1]:null,subs,
      power:!!kid(node,'power'),pinNames:kid(node,'pin_names'),pinNumbers:kid(node,'pin_numbers')});
  }
  const ver=kid(root,'version');
  return {text,root,syms,version:ver?ver.c[1].v:'?'};
}
function liveEntry(s,k){ return s.entries.find(e=>!e.deleted&&e.key===k); }
function getVal(s,col){ if(col==='__name') return s.name; const e=liveEntry(s,col); return e?e.value:null; }
function origOf(s,e){ const p=s.propNodes[e.ni]; return {key:p.c[1].v,value:p.c[2]&&p.c[2].t!=='l'?p.c[2].v:''}; }
function cellDirty(s,col){
  if(col==='__name') return s.name!==s.origName;
  const e=liveEntry(s,col);
  if(e){ if(e.ni<0) return true; const o=origOf(s,e); return o.value!==e.value||o.key!==e.key; }
  return s.entries.some(x=>x.deleted&&x.ni>=0&&x.key===col);
}
function symDirty(s){
  if(s.isNew) return !s.deleted;
  if(s.deleted) return true;
  if(s.name!==s.origName) return true;
  return s.entries.some(e=>e.ni<0?!e.deleted:(e.deleted||(()=>{const o=origOf(s,e);return o.key!==e.key||o.value!==e.value})()));
}
function isDirty(){ return lib && lib.syms.some(symDirty); }
const liveSyms=()=>lib.syms.filter(s=>!s.deleted);
function parentOf(s){ return s.parentRef || (s.ext?lib.syms.find(p=>!p.isNew&&p.origName===s.ext):null); }

function collectColumns(keepOrder){
  const counts=new Map();
  for(const s of liveSyms()) for(const e of s.entries) if(!e.deleted) counts.set(e.key,(counts.get(e.key)||0)+1);
  const cols=['__name'];
  if(keepOrder) for(const c of keepOrder) if(c!=='__name' && !cols.includes(c) && (counts.has(c)||MANDATORY.includes(c)||keepOrder._extra?.has(c))) cols.push(c);
  for(const b of BASECOLS) if(!cols.includes(b) && (counts.has(b)||MANDATORY.includes(b))) cols.push(b);
  const rest=[...counts.keys()].filter(k=>!cols.includes(k)).sort((a,b)=>counts.get(b)-counts.get(a)||a.localeCompare(b));
  return cols.concat(rest);
}

/* ---------- undo ---------- */
function snap(){
  return {cols:columns.slice(),list:lib.syms.slice(),st:lib.syms.map(s=>({name:s.name,deleted:!!s.deleted,entries:s.entries.map(e=>({...e}))}))};
}
function restore(st){
  columns=st.cols.slice(); lib.syms=st.list.slice();
  st.st.forEach((x,i)=>{ const s=lib.syms[i]; s.name=x.name; s.deleted=x.deleted; s.entries=x.entries.map(e=>({...e})); });
}
function change(fn){
  const before=snap();
  const ok=fn();
  if(ok===false) return false;
  undoStack.push(before); if(undoStack.length>300) undoStack.shift();
  redoStack=[]; afterChange(); return true;
}
function undo(){ if(!undoStack.length) return; redoStack.push(snap()); restore(undoStack.pop()); afterChange(true); }
function redo(){ if(!redoStack.length) return; undoStack.push(snap()); restore(redoStack.pop()); afterChange(true); }
function afterChange(structural){ if(structural) renderTable(); else refreshCells(); updateButtons(); renderPreview(); }

/* ---------- value setting ---------- */
const NAME_BAD=/[:\t\n\r]/;
function checkName(val,self){
  if(!val){ status('Název symbolu nesmí být prázdný','err'); return false; }
  if(NAME_BAD.test(val)){ status('Název nesmí obsahovat „:“','err'); return false; }
  if(lib.syms.some(o=>o!==self&&!o.deleted&&o.name===val)){ status('Symbol „'+val+'“ už v knihovně existuje','err'); return false; }
  return true;
}
function setCell(s,col,val){
  if(col==='__name'){
    val=val.trim();
    if(val===s.name) return true;
    if(!checkName(val,s)) return false;
    const old=s.name; s.name=val;
    if(document.getElementById('syncValue').checked){ const v=liveEntry(s,'Value'); if(v&&v.value===old) v.value=val; }
    return true;
  }
  const e=liveEntry(s,col);
  if(e){
    // empty value: KiCad's mandatory fields stay (empty), any other field is removed from the symbol
    if(val==='' && !MANDATORY.includes(col)){ if(e.ni<0) s.entries.splice(s.entries.indexOf(e),1); else e.deleted=true; return true; }
    e.value=val; return true;
  }
  if(val==='') return true;
  const dead=s.entries.find(x=>x.deleted&&x.key===col);
  if(dead){ dead.deleted=false; dead.value=val; return true; }
  s.entries.push({key:col,value:val,deleted:false,ni:-1});
  return true;
}

/* ---------- derived symbols & deleting symbols ---------- */
let newId=0;
function makeDerived(root,name,valueSync){
  const entries=root.entries.filter(e=>!e.deleted).map(e=>({key:e.key,value:e.value,deleted:false,ni:-1,
    src:e.ni>=0?root.propNodes[e.ni]:(e.src||null)}));
  if(valueSync){ const v=entries.find(e=>e.key==='Value'); if(v) v.value=name; }
  return {isNew:true,origName:'\u0000new'+(++newId),name,ext:root.origName,parentRef:root,node:null,propNodes:[],entries,subs:[],
    power:false,pinNames:null,pinNumbers:null};
}
function rootOf(s){ let g=s,guard=0; while(guard++<10){ const p=parentOf(g); if(!p) break; g=p; } return g; }
function selectedSyms(){ const q=selRect(), out=[]; for(let r=q.r0;r<=q.r1;r++){ const s=lib.syms[view[r]]; if(s&&!out.includes(s)) out.push(s); } return out; }
function deleteSymbols(){
  if(!lib||!view.length) return;
  const list=selectedSyms();
  const blocked=list.filter(s=>lib.syms.some(c=>!c.deleted&&!list.includes(c)&&parentOf(c)===s));
  if(blocked.length){ status('„'+blocked[0].name+'“ má odvozené symboly – smaž nejdřív je (nebo je označ spolu s ním)','err'); return; }
  if(!confirm(list.length===1?'Smazat symbol „'+list[0].name+'“ z knihovny?':'Smazat '+list.length+' symbolů z knihovny?\n\n'+list.map(s=>s.name).slice(0,20).join('\n')+(list.length>20?'\n…':''))) return;
  change(()=>{ for(const s of list) s.deleted=true; });
  renderTable(); moveTo(Math.min(act.r,view.length-1),act.c);
  status('Smazáno: '+list.length+' (Ctrl+Z vrátí)','ok');
}
