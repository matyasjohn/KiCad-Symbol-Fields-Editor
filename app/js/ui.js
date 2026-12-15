/* KiCad Symbol Fields Editor – Lišta, správa polí, dialogy, stavový řádek, rozdělovač panelů */
"use strict";

/* ---------- column menu / management ---------- */
const menu=document.getElementById('menu'), colsPanel=document.getElementById('colsPanel');
function hideMenus(){ menu.style.display='none'; colsPanel.style.display='none'; }
addEventListener('mousedown',e=>{ if(!menu.contains(e.target)) menu.style.display='none'; if(!colsPanel.contains(e.target)&&e.target.id!=='btnCols') colsPanel.style.display='none'; });
function colMenu(c,x,y){
  const mand=c==='__name'||MANDATORY.includes(c);
  const items=[
    ['Seřadit A→Z',()=>{sortState={col:c,dir:1};renderTable();}],
    ['Seřadit Z→A',()=>{sortState={col:c,dir:-1};renderTable();}],
    ['-'],
    ['Přejmenovat pole…',()=>renameField(c),mand],
    ['Smazat pole ze všech symbolů…',()=>deleteField(c),mand],
    ['Skrýt sloupec',()=>{hiddenCols.add(c);renderTable();},c==='__name'],
    ['-'],
    ['Přidat nové pole…',addField],
  ];
  menu.innerHTML='';
  for(const [t,fn,dis] of items){
    if(t==='-'){ menu.appendChild(document.createElement('hr')); continue; }
    const d=document.createElement('div'); d.textContent=t; if(dis) d.className='dis';
    d.onclick=()=>{ hideMenus(); fn(); }; menu.appendChild(d);
  }
  menu.style.display='block';
  menu.style.left=Math.min(x,innerWidth-210)+'px'; menu.style.top=Math.min(y,innerHeight-menu.offsetHeight-8)+'px';
}
function validFieldName(n){
  if(!n) return 'Prázdný název'; if(n==='__name') return 'Neplatný název';
  if(columns.includes(n)) return 'Pole „'+n+'“ už existuje';
  return null;
}
function addField(){
  const n=(prompt('Název nového pole (např. "Manufacturer", "MPN", "LCSC Part #"):')||'').trim();
  if(!n) return; const err=validFieldName(n); if(err){ status(err,'err'); return; }
  change(()=>{ columns.push(n); });
  renderTable(); moveTo(act.r,visCols.indexOf(n));
  status('Pole „'+n+'“ přidáno – vyplň hodnoty (prázdné se do souboru nezapíšou)','ok');
}
function renameField(c){
  const n=(prompt('Nový název pole „'+c+'“:',c)||'').trim();
  if(!n||n===c) return; const err=validFieldName(n); if(err){ status(err,'err'); return; }
  change(()=>{ for(const s of lib.syms) for(const e of s.entries) if(!e.deleted&&e.key===c) e.key=n;
    columns[columns.indexOf(c)]=n; });
  if(colWidths[c]) colWidths[n]=colWidths[c];
  renderTable();
}
function deleteField(c){
  const cnt=lib.syms.filter(s=>liveEntry(s,c)).length;
  if(!confirm('Smazat pole „'+c+'“ z '+cnt+' symbolů?')) return;
  change(()=>{ for(const s of lib.syms){ for(let i=s.entries.length-1;i>=0;i--){ const e=s.entries[i];
      if(!e.deleted&&e.key===c){ if(e.ni<0) s.entries.splice(i,1); else e.deleted=true; } } }
    columns=columns.filter(x=>x!==c); });
  renderTable();
}
document.getElementById('btnCols').onclick=e=>{
  if(colsPanel.style.display==='block'){ colsPanel.style.display='none'; return; }
  colsPanel.innerHTML='';
  for(const c of columns){ if(c==='__name') continue;
    const l=document.createElement('label'); const cb=document.createElement('input'); cb.type='checkbox'; cb.checked=!hiddenCols.has(c);
    cb.onchange=()=>{ cb.checked?hiddenCols.delete(c):hiddenCols.add(c); renderTable(); };
    const cnt=lib.syms.filter(s=>liveEntry(s,c)).length;
    l.append(cb,document.createTextNode(colLabel(c)+'  '),Object.assign(document.createElement('span'),{textContent:'('+cnt+')',style:'color:var(--muted)'}));
    colsPanel.appendChild(l); }
  const r=e.target.getBoundingClientRect(); colsPanel.style.left=r.left+'px'; colsPanel.style.top=(r.bottom+4)+'px'; colsPanel.style.display='block';
};

/* ---------- toolbar ---------- */
document.getElementById('btnOpen').onclick=openFile;
document.getElementById('btnSave').onclick=()=>save(false);
document.getElementById('btnSaveAs').onclick=()=>save(true);
document.getElementById('btnReload').onclick=()=>reloadLib();
document.getElementById('btnUndo').onclick=undo;
document.getElementById('btnRedo').onclick=redo;
document.getElementById('btnAddField').onclick=addField;
document.getElementById('btnDelSym').onclick=deleteSymbols;
document.getElementById('btnDerive').onclick=deriveDialog;
function deriveDialog(){
  if(!lib||!view.length) return; commitEdit();
  const root=rootOf(lib.syms[view[act.r]]);
  if(root.isNew) return;
  const dlg=document.getElementById('dlg');
  document.getElementById('dlgTitle').textContent='Nové odvozené symboly z „'+root.name+'“';
  const ta=document.getElementById('dlgNames'); ta.value='';
  ta.placeholder=root.name+'_10k\n'+root.name+'_4k7\n'+root.name+'_100R';
  document.getElementById('dlgSync').checked=document.getElementById('syncValue').checked;
  document.getElementById('dlgErr').textContent='';
  dlg.showModal(); ta.focus();
  document.getElementById('dlgOk').onclick=()=>{
    const names=ta.value.split(/\r?\n/).map(x=>x.trim()).filter(Boolean);
    if(!names.length){ dlg.close(); return; }
    const err=names.find((n,i)=>!n||NAME_BAD.test(n)||names.indexOf(n)!==i||lib.syms.some(o=>!o.deleted&&o.name===n));
    if(err!==undefined){ document.getElementById('dlgErr').textContent='Neplatný nebo duplicitní název: „'+err+'“'; return; }
    const sync=document.getElementById('dlgSync').checked;
    const made=names.map(n=>makeDerived(root,n,sync));
    change(()=>{
      let idx=lib.syms.indexOf(root);
      for(let i=idx+1;i<lib.syms.length;i++) if(rootOf(lib.syms[i])===root) idx=i;
      lib.syms.splice(idx+1,0,...made);
    });
    dlg.close();
    if(filterText){ filterText=''; document.getElementById('search').value=''; }
    renderTable();
    // select the new rows (a block if they ended up next to each other in the current sort)
    const rows=made.map(m=>view.indexOf(lib.syms.indexOf(m))).sort((a,b)=>a-b);
    const vc=visCols.indexOf('Value')>=0?visCols.indexOf('Value'):0;
    const contiguous=rows[rows.length-1]-rows[0]===rows.length-1;
    anchor={r:rows[0],c:vc}; act={r:contiguous?rows[rows.length-1]:rows[0],c:vc};
    paintSel(); scrollToActive(); renderPreview(); wrap.focus();
    status('Vytvořeno '+made.length+' odvozených symbolů – uprav hodnoty a ulož','ok');
  };
  document.getElementById('dlgCancel').onclick=()=>dlg.close();
}
document.getElementById('search').addEventListener('input',e=>{ filterText=e.target.value; renderTable(); renderPreview(); });
document.getElementById('search').addEventListener('keydown',e=>{ if(e.key==='Enter'||e.key==='Escape'){ if(e.key==='Escape'){e.target.value='';filterText='';renderTable();} wrap.focus(); } });
function updateButtons(){
  const d=isDirty();
  document.getElementById('btnSave').disabled=!lib||!d;
  document.getElementById('btnSaveAs').disabled=!lib;
  document.getElementById('btnReload').disabled=!lib||(!serverMode&&!fileHandle);
  document.getElementById('btnUndo').disabled=!undoStack.length;
  document.getElementById('btnRedo').disabled=!redoStack.length;
  document.getElementById('btnAddField').disabled=!lib;
  document.getElementById('btnDerive').disabled=!lib||!view.length;
  document.getElementById('btnDelSym').disabled=!lib||!view.length;
  document.getElementById('btnCols').disabled=!lib;
  document.title=(d?'● ':'')+(fileName?fileName+' – ':'')+'KiCad Symbol Fields Editor';
  if(lib){ const n=lib.syms.filter(symDirty).length; if(n) status(n+' upravených symbolů – neuloženo'); }
}
let stT=null;
function status(msg,cls){ const el=document.getElementById('status'); el.textContent=msg; el.className=cls||''; clearTimeout(stT);
  if(cls==='err') stT=setTimeout(()=>{ el.className=''; updateButtons(); },5000); }

/* splitter */
document.getElementById('splitter').addEventListener('mousedown',e=>{
  e.preventDefault(); const side=document.getElementById('side'); const x0=e.clientX, w0=side.offsetWidth;
  const mm=ev=>{ side.style.width=Math.max(260,Math.min(innerWidth-300,w0-(ev.clientX-x0)))+'px'; };
  const mu=()=>{ removeEventListener('mousemove',mm); removeEventListener('mouseup',mu); fitView(); saveLayout(); };
  addEventListener('mousemove',mm); addEventListener('mouseup',mu);
});
