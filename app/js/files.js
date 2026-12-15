/* KiCad Symbol Fields Editor – Načítání knihovny, otevírání souborů, přetažení souboru */
"use strict";

/* ============================================================
   Loading
   ============================================================ */
function layoutOrder(){ const o=layout.order.slice(); o._extra=new Set(); return o; }
function loadText(text,name,handle,keep){
  let newLib; try{ newLib=buildLib(text); }catch(err){ status('Nelze načíst: '+err.message,'err'); return false; }
  const prev=keep&&lib?{name:view[act.r]!=null?lib.syms[view[act.r]].name:null,col:visCols[act.c],
    aname:view[anchor.r]!=null?lib.syms[view[anchor.r]].name:null,acol:visCols[anchor.c],st:wrap.scrollTop,sl:wrap.scrollLeft}:null;
  lib=newLib;
  fileHandle=handle||null; fileName=name; changedOnDisk=false;
  columns=collectColumns(layoutOrder()); hiddenCols=new Set(layout.hidden); undoStack=[]; redoStack=[];
  if(!prev){ sortState={...(layout.sort||DEFAULT_SORT)}; filterText=''; document.getElementById('search').value=''; }
  document.getElementById('search').disabled=false;
  act={r:0,c:1}; anchor={r:0,c:1};
  document.getElementById('empty').style.display='none';
  showFileName();
  renderTable();
  if(prev){
    const find=(n,c)=>({r:Math.max(0,view.findIndex(i=>lib.syms[i].name===n)),c:Math.max(0,visCols.indexOf(c))});
    if(prev.name){ act=find(prev.name,prev.col); anchor=prev.aname?find(prev.aname,prev.acol):{...act}; }
    paintSel(); wrap.scrollTop=prev.st; wrap.scrollLeft=prev.sl;
  }
  updateButtons(); renderPreview();
  wrap.focus({preventScroll:true});
  status(prev?'Znovu načteno z disku '+new Date().toLocaleTimeString('cs-CZ')+' · '+liveSyms().length+' symbolů':lib.syms.length+' symbolů · formát '+lib.version,prev?'ok':'');
  refreshLibList();
  return true;
}
function showFileName(){
  const el=document.getElementById('fileName');
  if(serverMode){ el.innerHTML='<bdi>'+esc(serverPath)+'</bdi>'; el.title=serverPath; }
  else { el.textContent=fileName+(fileHandle?'':' (jen čtení – ulož přes „Uložit jako“)');
    el.title='Prohlížeč nezná celou cestu k souboru – pro zobrazení cesty spouštěj aplikaci přes „KiCad Symbol Fields Editor.cmd“'; }
}
async function openFile(){
  if(isDirty() && !confirm('Neuložené změny budou ztraceny. Pokračovat?')) return;
  if(serverAvailable){
    try{
      const r=await api('api/browse?dir='+encodeURIComponent(serverPath?dirName(serverPath):''));
      const path=(await r.json()).path; if(path) await serverLoad(path);
      return;
    }catch(err){ status('Systémový dialog nešel otevřít ('+err.message+') – používám dialog prohlížeče','err'); }
  }
  if(window.showOpenFilePicker){
    try{
      const [h]=await window.showOpenFilePicker();
      const f=await h.getFile(); serverMode=false; loadText(await f.text(),f.name,h);
    }catch(err){ if(err.name!=='AbortError') status(err.message,'err'); }
  } else document.getElementById('fileInput').click();
}
document.getElementById('fileInput').onchange=async e=>{ const f=e.target.files[0]; serverMode=false; if(f) loadText(await f.text(),f.name,null); e.target.value=''; };

/* drag & drop */
let dragDepth=0; const dropEl=document.getElementById('drop');
addEventListener('dragenter',e=>{ e.preventDefault(); dragDepth++; dropEl.style.display='flex'; });
addEventListener('dragleave',e=>{ if(--dragDepth<=0){ dragDepth=0; dropEl.style.display='none'; } });
addEventListener('dragover',e=>e.preventDefault());
addEventListener('drop',async e=>{
  e.preventDefault(); dragDepth=0; dropEl.style.display='none';
  if(isDirty() && !confirm('Neuložené změny budou ztraceny. Pokračovat?')) return;
  const it=e.dataTransfer.items&&e.dataTransfer.items[0];
  let handle=null;
  if(it && it.getAsFileSystemHandle){ try{ handle=await it.getAsFileSystemHandle(); }catch(_){} }
  const f=handle&&handle.kind==='file'?await handle.getFile():e.dataTransfer.files[0];
  if(!f) return;
  serverMode=false;
  loadText(await f.text(),f.name,handle&&handle.kind==='file'?handle:null);
});
addEventListener('beforeunload',e=>{ if(isDirty()){ e.preventDefault(); e.returnValue=''; } });
