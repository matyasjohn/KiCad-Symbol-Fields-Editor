/* KiCad Symbol Fields Editor – Tabulka: vykreslení, výběr, editace, klávesnice, schránka, přesun a šířky sloupců */
"use strict";

/* ============================================================
   Table
   ============================================================ */
const grid=document.getElementById('grid'), wrap=document.getElementById('tableWrap');
let cellEls=[]; // [r][c] -> td  (c index into visCols)
let visCols=[];
function computeView(){
  const f=filterText.toLowerCase();
  view=lib.syms.map((_,i)=>i).filter(i=>{
    const s=lib.syms[i]; if(s.deleted) return false;
    if(!f) return true;
    if(s.name.toLowerCase().includes(f)) return true;
    return s.entries.some(e=>!e.deleted && e.value.toLowerCase().includes(f));
  });
  if(sortState.col){
    const c=sortState.col, d=sortState.dir;
    view.sort((a,b)=>{ const sa=lib.syms[a], sb=lib.syms[b];
      const r=eCompare(getVal(sa,c)??'',getVal(sb,c)??'');
      return d*(r||eCompare(sa.name,sb.name)); });
  }
}
function colLabel(c){ return c==='__name'?'Název symbolu':(LABELS[c]||c); }
function renderTable(){
  if(!lib){ grid.innerHTML=''; return; }
  computeView();
  visCols=columns.filter(c=>!hiddenCols.has(c));
  const parts=['<colgroup><col style="width:44px">'];
  for(const c of visCols) parts.push(`<col style="width:${colWidths[c]||(c==='__name'?230:c==='Datasheet'||c==='Description'||c==='ki_fp_filters'?220:c==='Footprint'?240:130)}px">`);
  parts.push('</colgroup><thead><tr><th class="rownum">#</th>');
  visCols.forEach((c,ci)=>{
    const sort=sortState.col===c?`<span class="sort">${sortState.dir>0?'▲':'▼'}</span>`:'';
    const key=LABELS[c]?`<span class="key">${esc(c)}</span>`:'';
    parts.push(`<th data-ci="${ci}" class="${c==='__name'?'namecol':''}" title="${esc(c==='__name'?'Název symbolu v knihovně':c)}">${esc(colLabel(c))}${key}${sort}<span class="rs" data-ci="${ci}"></span></th>`);
  });
  parts.push('</tr></thead><tbody></tbody>');
  grid.innerHTML=parts.join('');
  const tb=grid.tBodies[0]; const frag=document.createDocumentFragment();
  cellEls=[];
  view.forEach((si,r)=>{
    const s=lib.syms[si]; const tr=document.createElement('tr');
    const tdn=document.createElement('td'); tdn.className='rownum'; tdn.title='pořadí v souboru'; tdn.textContent=s.isNew?'+':si+1; if(s.isNew) tdn.title='nový, zatím neuložený'; tr.appendChild(tdn);
    const row=[];
    visCols.forEach((c,ci)=>{ const td=document.createElement('td'); td.dataset.r=r; td.dataset.c=ci; fillCell(td,s,c); tr.appendChild(td); row.push(td); });
    if(symDirty(s)) tr.classList.add('rowdirty');
    cellEls.push(row); frag.appendChild(tr);
  });
  tb.appendChild(frag);
  grid.style.width=[...grid.querySelectorAll('col')].reduce((a,c)=>a+parseInt(c.style.width),0)+'px';
  clampSel(); paintSel(); saveLayout();
}
function esc(s){ return String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c])); }
function fillCell(td,s,c){
  const v=getVal(s,c);
  td.className=(c==='__name'?'namecol ':'')+(v===null?'absent ':'')+(cellDirty(s,c)?'dirty':'');
  if(c==='__name'){
    td.textContent=v;
    if(s.ext){ const b=document.createElement('span'); b.className='badge'; b.textContent='← '+(parentOf(s)?.name||s.ext); td.appendChild(b); }
    if(s.power){ const b=document.createElement('span'); b.className='badge'; b.textContent='power'; td.appendChild(b); }
    td.title=v;
  } else { td.textContent=v??''; td.title=v??'(pole neexistuje)'; }
}
function refreshCells(){
  // cheap refresh of all cells without rebuilding structure
  view.forEach((si,r)=>{ const s=lib.syms[si]; visCols.forEach((c,ci)=>fillCell(cellEls[r][ci],s,c));
    cellEls[r][0].parentElement.classList.toggle('rowdirty',symDirty(s)); });
  paintSel();
}
function clampSel(){
  const R=view.length-1, C=visCols.length-1;
  for(const p of [act,anchor]){ p.r=Math.max(0,Math.min(R,p.r)); p.c=Math.max(0,Math.min(C,p.c)); }
}
let painted=[];
function selRect(){ return {r0:Math.min(act.r,anchor.r),r1:Math.max(act.r,anchor.r),c0:Math.min(act.c,anchor.c),c1:Math.max(act.c,anchor.c)}; }
function paintSel(){
  for(const td of painted) td.classList.remove('sel','active');
  grid.querySelectorAll('tr.activeRow').forEach(t=>t.classList.remove('activeRow'));
  painted=[]; if(!view.length) return;
  const q=selRect();
  for(let r=q.r0;r<=q.r1;r++) for(let c=q.c0;c<=q.c1;c++){ const td=cellEls[r]?.[c]; if(td){ td.classList.add('sel'); painted.push(td);} }
  const a=cellEls[act.r]?.[act.c]; if(a){ a.classList.add('active'); painted.push(a); a.parentElement.classList.add('activeRow'); }
}
function scrollToActive(){
  const td=cellEls[act.r]?.[act.c]; if(!td) return;
  const W=wrap.getBoundingClientRect(), T=td.getBoundingClientRect();
  const stickyL=44+(visCols[0]==='__name'&&act.c>0?(colWidths.__name||230):0), headH=28;
  if(T.top<W.top+headH) wrap.scrollTop-=W.top+headH-T.top;
  else if(T.bottom>W.bottom-14) wrap.scrollTop+=T.bottom-W.bottom+14;
  if(T.left<W.left+stickyL) wrap.scrollLeft-=W.left+stickyL-T.left;
  else if(T.right>W.right-14) wrap.scrollLeft+=T.right-W.right+14;
}
function moveTo(r,c,extend){
  act.r=r; act.c=c; clampSel(); if(!extend){ anchor.r=act.r; anchor.c=act.c; }
  paintSel(); scrollToActive(); renderPreview();
}

/* mouse selection */
let dragSel=false;
grid.addEventListener('mousedown',e=>{
  const rs=e.target.closest('.rs'); if(rs){ startResize(e,+rs.dataset.ci); return; }
  const th=e.target.closest('th[data-ci]'); if(th){ if(e.button===0) startColDrag(e,+th.dataset.ci,th); return; }
  if(e.target.closest('th')) return;
  const td=e.target.closest('td[data-r]'); if(!td || td.classList.contains('editing')) return;
  if(e.button!==0) return;
  commitEdit();
  const r=+td.dataset.r, c=+td.dataset.c;
  if(e.shiftKey){ act.r=r; act.c=c; } else { act.r=anchor.r=r; act.c=anchor.c=c; }
  dragSel=true; paintSel(); renderPreview(); wrap.focus({preventScroll:true}); e.preventDefault();
});
grid.addEventListener('mouseover',e=>{
  if(!dragSel) return; const td=e.target.closest('td[data-r]'); if(!td) return;
  act.r=+td.dataset.r; act.c=+td.dataset.c; paintSel();
});
addEventListener('mouseup',()=>{ if(dragSel){ dragSel=false; renderPreview(); } });
grid.addEventListener('dblclick',e=>{ const td=e.target.closest('td[data-r]'); if(td) startEdit(); });
let suppressClick=false;
function startColDrag(e,ci,th){
  const key=visCols[ci]; if(key==='__name') return;
  e.preventDefault(); commitEdit();
  const x0=e.clientX, mark=document.getElementById('dropMark'), ghost=document.getElementById('dragGhost');
  let dragging=false, target=-1;
  const minIdx=visCols[0]==='__name'?1:0;
  const mm=ev=>{
    if(!dragging){ if(Math.abs(ev.clientX-x0)<6) return; dragging=true; th.classList.add('dragging'); ghost.textContent=colLabel(key); ghost.style.display='block'; }
    ghost.style.left=(ev.clientX+12)+'px'; ghost.style.top=(ev.clientY+8)+'px';
    const ths=[...grid.querySelectorAll('thead th[data-ci]')];
    target=visCols.length;
    for(let i=minIdx;i<ths.length;i++){ const r=ths[i].getBoundingClientRect(); if(ev.clientX<r.left+r.width/2){ target=i; break; } }
    const W=wrap.getBoundingClientRect();
    const ref=target<ths.length?ths[target].getBoundingClientRect().left:ths[ths.length-1].getBoundingClientRect().right;
    mark.style.left=(ref-W.left+wrap.scrollLeft-1)+'px'; mark.style.top=wrap.scrollTop+'px'; mark.style.height=wrap.clientHeight+'px';
    mark.style.display=(target===ci||target===ci+1)?'none':'block';
    // auto-scroll near edges
    if(ev.clientX>W.right-30) wrap.scrollLeft+=20; else if(ev.clientX<W.left+60) wrap.scrollLeft-=20;
  };
  const mu=()=>{
    removeEventListener('mousemove',mm); removeEventListener('mouseup',mu);
    mark.style.display='none'; ghost.style.display='none'; th.classList.remove('dragging');
    if(!dragging) return;
    suppressClick=true; setTimeout(()=>suppressClick=false,0);
    if(target<0||target===ci||target===ci+1) return;
    const actKey=visCols[act.c], ancKey=visCols[anchor.c];
    const before=target<visCols.length?visCols[target]:null;
    columns.splice(columns.indexOf(key),1);
    if(before) columns.splice(columns.indexOf(before),0,key); else columns.push(key);
    renderTable(); act.c=visCols.indexOf(actKey); anchor.c=visCols.indexOf(ancKey); paintSel();
  };
  addEventListener('mousemove',mm); addEventListener('mouseup',mu);
}
grid.addEventListener('click',e=>{
  if(suppressClick) return;
  const th=e.target.closest('th[data-ci]'); if(!th||e.target.closest('.rs')) return;
  const c=visCols[+th.dataset.ci];
  // asc -> desc -> back to the default (by name); the name column just toggles
  if(sortState.col===c){ if(sortState.dir>0) sortState.dir=-1; else sortState=c==='__name'?{col:c,dir:1}:{...DEFAULT_SORT}; }
  else sortState={col:c,dir:1};
  const cur=view[act.r]; renderTable(); const r=view.indexOf(cur); if(r>=0) moveTo(r,act.c);
});
grid.addEventListener('contextmenu',e=>{
  const th=e.target.closest('th[data-ci]'); if(!th) return; e.preventDefault();
  colMenu(visCols[+th.dataset.ci],e.clientX,e.clientY);
});

/* column resize */
function startResize(e,ci){
  e.preventDefault(); e.stopPropagation();
  const col=grid.querySelectorAll('col')[ci+1], c=visCols[ci], x0=e.clientX, w0=parseInt(col.style.width);
  const mm=ev=>{ const w=Math.max(50,w0+ev.clientX-x0); col.style.width=w+'px'; colWidths[c]=w;
    grid.style.width=[...grid.querySelectorAll('col')].reduce((a,c)=>a+parseInt(c.style.width),0)+'px'; };
  const mu=()=>{ removeEventListener('mousemove',mm); removeEventListener('mouseup',mu); saveLayout(); };
  addEventListener('mousemove',mm); addEventListener('mouseup',mu);
}

/* editing */
function startEdit(initial){
  if(!view.length) return;
  commitEdit();
  const td=cellEls[act.r][act.c]; const s=lib.syms[view[act.r]], c=visCols[act.c];
  const inp=document.createElement('input');
  inp.value=initial!=null?initial:(getVal(s,c)??'');
  td.textContent=''; td.classList.add('editing'); td.appendChild(inp);
  inp.focus(); if(initial==null) inp.select(); else inp.setSelectionRange(inp.value.length,inp.value.length);
  editing={td,inp,s,c,r:act.r,ci:act.c};
  inp.addEventListener('keydown',ev=>{
    if(ev.key==='Enter'){ ev.preventDefault(); commitEdit(); moveTo(act.r+(ev.shiftKey?-1:1),act.c); wrap.focus(); }
    else if(ev.key==='Tab'){ ev.preventDefault(); commitEdit(); moveTo(act.r,act.c+(ev.shiftKey?-1:1)); wrap.focus(); }
    else if(ev.key==='Escape'){ ev.preventDefault(); cancelEdit(); wrap.focus(); }
    ev.stopPropagation();
  });
  inp.addEventListener('blur',()=>setTimeout(()=>{ if(editing&&editing.inp===inp) commitEdit(); },0));
}
function commitEdit(){
  if(!editing) return; const ed=editing; editing=null;
  ed.td.classList.remove('editing');
  const v=ed.inp.value;
  if(v!==(getVal(ed.s,ed.c)??'')) change(()=>setCell(ed.s,ed.c,v));
  fillCell(ed.td,ed.s,ed.c); paintSel();
}
function cancelEdit(){ if(!editing) return; const ed=editing; editing=null; ed.td.classList.remove('editing'); fillCell(ed.td,ed.s,ed.c); paintSel(); }

/* keyboard */
wrap.addEventListener('keydown',e=>{
  if(!lib||editing) return;
  const k=e.key, ctrl=e.ctrlKey||e.metaKey;
  const pageRows=Math.max(1,Math.floor(wrap.clientHeight/25)-2);
  if(k==='ArrowDown'){ e.preventDefault(); moveTo(ctrl?view.length-1:act.r+1,act.c,e.shiftKey); }
  else if(k==='ArrowUp'){ e.preventDefault(); moveTo(ctrl?0:act.r-1,act.c,e.shiftKey); }
  else if(k==='ArrowRight'){ e.preventDefault(); moveTo(act.r,ctrl?visCols.length-1:act.c+1,e.shiftKey); }
  else if(k==='ArrowLeft'){ e.preventDefault(); moveTo(act.r,ctrl?0:act.c-1,e.shiftKey); }
  else if(k==='PageDown'){ e.preventDefault(); moveTo(act.r+pageRows,act.c,e.shiftKey); }
  else if(k==='PageUp'){ e.preventDefault(); moveTo(act.r-pageRows,act.c,e.shiftKey); }
  else if(k==='Home'){ e.preventDefault(); moveTo(ctrl?0:act.r,0,e.shiftKey); }
  else if(k==='End'){ e.preventDefault(); moveTo(ctrl?view.length-1:act.r,visCols.length-1,e.shiftKey); }
  else if(k==='Tab'){ e.preventDefault(); moveTo(act.r,act.c+(e.shiftKey?-1:1)); }
  else if(k==='Enter'||k==='F2'){ e.preventDefault(); startEdit(); }
  else if(k==='Delete'||k==='Backspace'){ e.preventDefault(); clearSel(); }
  else if(ctrl && (k==='a'||k==='A')){ e.preventDefault(); anchor={r:0,c:0}; act={r:view.length-1,c:visCols.length-1}; paintSel(); }
  else if(ctrl && (k==='d'||k==='D')){ e.preventDefault(); fillDown(); }
  else if(!ctrl && !e.altKey && k.length===1){ e.preventDefault(); startEdit(k); }
});
addEventListener('keydown',e=>{
  const ctrl=e.ctrlKey||e.metaKey;
  if(ctrl && (e.key==='s'||e.key==='S')){ e.preventDefault(); save(false); }
  else if(ctrl && (e.key==='o'||e.key==='O')){ e.preventDefault(); openFile(); }
  else if(e.key==='F5'||(ctrl && !e.shiftKey && (e.key==='r'||e.key==='R'))){ e.preventDefault(); reloadLib(); }
  else if(ctrl && (e.key==='f'||e.key==='F') && lib){ e.preventDefault(); document.getElementById('search').focus(); }
  else if(ctrl && !editing && !/^(INPUT|TEXTAREA)$/.test(document.activeElement?.tagName||'') && (e.key==='z'||e.key==='Z')){ e.preventDefault(); e.shiftKey?redo():undo(); }
  else if(ctrl && !editing && !/^(INPUT|TEXTAREA)$/.test(document.activeElement?.tagName||'') && (e.key==='y'||e.key==='Y')){ e.preventDefault(); redo(); }
  else if(e.key==='Escape'){ hideMenus(); }
});
function selCells(){ const q=selRect(), out=[]; for(let r=q.r0;r<=q.r1;r++) for(let c=q.c0;c<=q.c1;c++) out.push([r,c]); return out; }
function clearSel(){
  let skipped=0;
  change(()=>{ let any=false;
    for(const [r,c] of selCells()){ const col=visCols[c]; if(col==='__name'){skipped++;continue;}
      const s=lib.syms[view[r]]; if((getVal(s,col)??'')!==''){ setCell(s,col,''); any=true; } }
    return any; });
  if(skipped) status('Názvy symbolů nelze vymazat','err');
}
function fillDown(){
  const q=selRect(); if(q.r1===q.r0) return;
  change(()=>{ for(let c=q.c0;c<=q.c1;c++){ const col=visCols[c]; if(col==='__name') continue;
    const v=getVal(lib.syms[view[q.r0]],col)??''; for(let r=q.r0+1;r<=q.r1;r++) setCell(lib.syms[view[r]],col,v); } });
}
document.addEventListener('copy',e=>{
  if(!lib||editing||document.activeElement!==wrap) return;
  const q=selRect(), rows=[];
  for(let r=q.r0;r<=q.r1;r++){ const row=[]; for(let c=q.c0;c<=q.c1;c++) row.push(getVal(lib.syms[view[r]],visCols[c])??''); rows.push(row.join('\t')); }
  e.clipboardData.setData('text/plain',rows.join('\n')); e.preventDefault();
  status('Zkopírováno '+(q.r1-q.r0+1)+'×'+(q.c1-q.c0+1));
});
document.addEventListener('paste',e=>{
  if(!lib||editing||document.activeElement!==wrap) return;
  e.preventDefault();
  let txt=e.clipboardData.getData('text/plain'); if(txt==null) return;
  txt=txt.replace(/\r\n?/g,'\n'); if(txt.endsWith('\n')) txt=txt.slice(0,-1);
  const data=txt.split('\n').map(l=>l.split('\t'));
  const q=selRect(); let errs=0;
  change(()=>{
    if(data.length===1&&data[0].length===1){
      for(const [r,c] of selCells()) if(setCell(lib.syms[view[r]],visCols[c],data[0][0])===false) errs++;
    } else {
      data.forEach((row,dr)=>row.forEach((v,dc)=>{ const r=q.r0+dr,c=q.c0+dc;
        if(r<view.length&&c<visCols.length) if(setCell(lib.syms[view[r]],visCols[c],v)===false) errs++; }));
      act.r=Math.min(view.length-1,q.r0+data.length-1); act.c=Math.min(visCols.length-1,q.c0+Math.max(...data.map(r=>r.length))-1);
      anchor.r=q.r0; anchor.c=q.c0;
    }
  });
  if(errs) status(errs+' buněk nešlo vložit (neplatný/duplicitní název)','err');
});
