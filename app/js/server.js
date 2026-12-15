/* KiCad Symbol Fields Editor – Komunikace se serverem (server.ps1): soubory, nedávné, rozložení, hlídání změn */
"use strict";

/* ============================================================
   Server mode – started by "KiCad Symbol Fields Editor.cmd":
   automatically opens the .kicad_sym next to the app and saves to it
   ============================================================ */
let serverMode=false, serverAvailable=false, serverPath='', serverMtime='';
const baseName=p=>p.split(/[\\/]/).pop();
const dirName=p=>p.slice(0,Math.max(p.lastIndexOf('\\'),p.lastIndexOf('/')));
async function api(url,opt){
  let r; try{ r=await fetch(url,Object.assign({cache:'no-store'},opt||{})); }
  catch(_){ throw new Error('spouštěč neběží – spusť znovu „KiCad Symbol Fields Editor.cmd“'); }
  if(!r.ok) throw new Error(await r.text()); return r;
}
async function serverLoad(path,keep){
  const r=await api('api/file?path='+encodeURIComponent(path));
  const text=await r.text();
  const wasMode=serverMode, wasPath=serverPath;
  serverMode=true; serverPath=path;
  if(loadText(text,baseName(path),null,keep)===false){ serverMode=wasMode; serverPath=wasPath; return; }
  serverMtime=r.headers.get('X-Mtime')||'';
}
let changedOnDisk=false, saving=false;
async function reloadLib(){
  if(!lib||(!serverMode&&!fileHandle)) return;
  commitEdit();
  if(isDirty() && !confirm('Zahodit neuložené změny a načíst knihovnu znovu z disku?')) return;
  try{
    if(serverMode) await serverLoad(serverPath,true);
    else { const f=await fileHandle.getFile(); loadText(await f.text(),f.name,fileHandle,true); }
  }catch(err){ status('Nelze znovu načíst: '+err.message,'err'); }
  markChanged(false);
}
function markChanged(on){
  changedOnDisk=on; const b=document.getElementById('btnReload'); b.classList.toggle('alert',on);
  if(on) status('Soubor byl změněn mimo aplikaci (např. v KiCadu) – „Znovu načíst“ (F5)','err');
}
setInterval(async()=>{
  if(!serverMode||!serverPath||saving||changedOnDisk||document.hidden) return;
  try{ const m=await (await fetch('api/mtime?path='+encodeURIComponent(serverPath),{cache:'no-store'})).text();
    if(!saving && m && serverMtime && m!==serverMtime) markChanged(true); }catch(_){}
},2000);

let recent=[];
async function refreshLibList(){
  if(!serverAvailable) return;
  try{ recent=(await (await api('api/state')).json()).recent||[]; }catch(_){ return; }
  let sel=document.getElementById('libSelect');
  if(!sel){
    sel=document.createElement('select'); sel.id='libSelect'; sel.title='Naposledy otevřené knihovny';
    sel.style.cssText='font:inherit;padding:3px 4px;border:1px solid var(--line);border-radius:5px;max-width:130px';
    sel.onchange=async()=>{ const target=sel.value; sel.selectedIndex=0; if(!target) return;
      if(isDirty() && !confirm('Neuložené změny budou ztraceny. Pokračovat?')) return;
      try{ await serverLoad(target); }catch(err){ status(err.message,'err'); } };
    document.getElementById('btnOpen').after(sel);
  }
  sel.innerHTML=''; sel.add(new Option('Nedávné…',''));
  for(const f of recent){ if(f.path===serverPath) continue;
    const o=new Option(baseName(f.path)+'  —  '+dirName(f.path)+(f.exists?'':'  (chybí)'),f.path); o.disabled=!f.exists; sel.add(o); }
  sel.style.display=sel.options.length>1?'':'none';
}
let layoutT=null;
function saveLayout(){
  if(!serverAvailable||!lib) return;
  clearTimeout(layoutT);
  layoutT=setTimeout(()=>{
    const merged=columns.slice(); for(const k of layout.order) if(!merged.includes(k)) merged.push(k);
    layout.order=merged; layout.hidden=[...new Set([...layout.hidden.filter(k=>!columns.includes(k)),...hiddenCols])];
    layout.side=document.getElementById('side').offsetWidth;
    layout.sort={...sortState};
    fetch('api/layout',{method:'PUT',body:JSON.stringify(layout)}).catch(()=>{});
  },600);
}
const clientId=Math.random().toString(36).slice(2);
const ping=()=>fetch('api/ping?id='+clientId,{cache:'no-store'}).catch(()=>{});
async function serverInit(){
  if(!/^https?:/.test(location.protocol)) return false;
  let st;
  try{ st=await (await api('api/state')).json(); }catch(_){ return false; }
  serverAvailable=true;
  const bs=document.getElementById('btnShortcut'); bs.style.display='';
  bs.onclick=()=>{ const d=document.getElementById('dlgSc'); d.showModal();
    document.getElementById('scCancel').onclick=()=>d.close();
    document.getElementById('scOk').onclick=async()=>{
      const desk=document.getElementById('scDesk').checked, start=document.getElementById('scStart').checked;
      d.close(); if(!desk&&!start) return;
      try{ const r=await (await api('api/shortcut?desktop='+(desk?1:0)+'&start='+(start?1:0))).json();
        status('Zástupce vytvořen: '+r.made.map(x=>dirName(x).split(/[\\/]/).pop()).join(', '),'ok');
      }catch(err){ status('Zástupce nešlo vytvořit: '+err.message,'err'); } }; };
  try{ const L=await (await api('api/layout')).json();
    if(L&&typeof L==='object'){ layout.order=Array.isArray(L.order)?L.order:[]; layout.hidden=Array.isArray(L.hidden)?L.hidden:[];
      Object.assign(layout.widths,L.widths||{}); layout.side=+L.side||0;
      if(L.sort&&typeof L.sort.col==='string') layout.sort={col:L.sort.col,dir:L.sort.dir<0?-1:1};
      if(layout.side) document.getElementById('side').style.width=Math.max(260,Math.min(innerWidth-300,layout.side))+'px'; } }catch(_){}
  refreshLibList();
  ping(); setInterval(ping,5000);
  document.addEventListener('visibilitychange',()=>{ if(!document.hidden) ping(); });
  addEventListener('pagehide',()=>navigator.sendBeacon('api/bye?id='+clientId));
  if(st.lastFile){
    if(st.exists){ try{ await serverLoad(st.lastFile); }catch(err){ status('Nelze načíst: '+err.message,'err'); } }
    else status('Naposledy použitá knihovna už neexistuje: '+st.lastFile,'err');
  }
  return true;
}
serverInit().then(ok=>{ if(!ok && !window.showOpenFilePicker) status('Tip: v Chrome/Edge lze ukládat přímo do souboru; tady jen stažením','err'); });
