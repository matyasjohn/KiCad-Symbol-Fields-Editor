/* KiCad Symbol Fields Editor – Ukládání: změny se zapisují jen do upravených míst původního textu */
"use strict";

/* ============================================================
   Saving: compute text edits against the original file
   ============================================================ */
function buildOutput(){
  const T=lib.text, edits=[]; const EOL=T.includes('\r\n')?'\r\n':'\n';
  const rep=(tok,str)=>edits.push({s:tok.s,e:tok.e,t:str});
  const lineStart=n=>{ const k=T.lastIndexOf('\n',n.s-1);
    return (k>=0 && /^[ \t]*$/.test(T.slice(k+1,n.s)))?((k>0&&T[k-1]==='\r')?k-1:k):n.s; };
  const indentOf=n=>{ const ls=T.lastIndexOf('\n',n.s-1)+1; return T.slice(ls,n.s).match(/^[ \t]*/)[0]; };
  const cloneProp=(src,key,value)=>{
    const body=T.slice(src.s,src.e);
    return body.slice(0,src.c[1].s-src.s)+quote(key)+' '+quote(value)+body.slice((src.c[2]&&src.c[2].t!=='l'?src.c[2]:src.c[1]).e-src.s);
  };
  const genericProp=(key,value,ind)=>{ const nl=EOL+ind;
    return '(property '+quote(key)+' '+quote(value)+nl+'\t(at 0 0 0)'+nl+'\t(hide yes)'+nl+'\t(effects'+nl+'\t\t(font'+nl+'\t\t\t(size 1.27 1.27)'+nl+'\t\t)'+nl+'\t)'+nl+')'; };
  const isHidden=p=>hasFlag(p,'hide')||hasFlag(kid(p,'effects'),'hide');
  // new derived symbols: inserted right after their parent (and its existing derived symbols), KiCad needs parent first
  const newAt=new Map();
  for(const s of lib.syms){
    if(!s.isNew||s.deleted) continue;
    const root=s.parentRef;
    let pos=root.node.e;
    for(const o of lib.syms) if(!o.isNew && o.ext===root.origName && o.node.e>pos) pos=o.node.e;
    const si=indentOf(root.node), pi=si+'\t';
    let t=EOL+si+'(symbol '+quote(s.name)+EOL+pi+'(extends '+quote(root.name)+')';
    for(const f of ['exclude_from_sim','in_bom','on_board','in_pos_files']){ const n=kid(root.node,f); if(n) t+=EOL+pi+T.slice(n.s,n.e); }
    const hiddenSrc=s.entries.map(e=>e.src).find(p=>p&&isHidden(p));
    for(const e of s.entries){
      if(e.deleted||(e.value===''&&!MANDATORY.includes(e.key))) continue;
      const src=e.src||hiddenSrc;
      t+=EOL+pi+(src?cloneProp(src,e.key,e.value):genericProp(e.key,e.value,pi));
    }
    const ef=kid(root.node,'embedded_fonts'); if(ef) t+=EOL+pi+T.slice(ef.s,ef.e);
    t+=EOL+si+')';
    newAt.set(pos,(newAt.get(pos)||'')+t);
  }
  for(const [pos,t] of newAt) edits.push({s:pos,e:pos,t});
  for(const s of lib.syms){
    if(s.isNew) continue;
    if(s.deleted){ edits.push({s:lineStart(s.node),e:s.node.e,t:''}); continue; }
    if(s.name!==s.origName){
      rep(s.node.c[1],quote(s.name));
      for(const sub of s.subs) if(sub.name.startsWith(s.origName+'_')) rep(sub.node.c[1],quote(s.name+sub.name.slice(s.origName.length)));
    }
    if(s.ext){
      const parent=lib.syms.find(p=>p.origName===s.ext);
      if(parent && parent.name!==parent.origName) rep(s.extNode,quote(parent.name));
    }
    const inserts=[];
    for(const e of s.entries){
      if(e.ni>=0){
        const pn=s.propNodes[e.ni];
        if(e.deleted){ edits.push({s:lineStart(pn),e:pn.e,t:''}); continue; }
        const o=origOf(s,e);
        if(o.key!==e.key) rep(pn.c[1],quote(e.key));
        if(o.value!==e.value){
          if(pn.c[2]&&pn.c[2].t!=='l') rep(pn.c[2],quote(e.value));
          else edits.push({s:pn.c[1].e,e:pn.c[1].e,t:' '+quote(e.value)});
        }
      } else if(!e.deleted && e.value!=='') inserts.push(e);
    }
    if(inserts.length){
      const last=s.propNodes[s.propNodes.length-1]; const ind=indentOf(last);
      const src=s.propNodes.find(isHidden);
      let txt='';
      for(const e of inserts) txt+=EOL+ind+(src&&src.c[2]&&src.c[2].t!=='l'?cloneProp(src,e.key,e.value):genericProp(e.key,e.value,ind));
      edits.push({s:last.e,e:last.e,t:txt});
    }
  }
  edits.sort((a,b)=>b.s-a.s||b.e-a.e);
  let out=T;
  for(let i=0;i<edits.length;i++){
    const d=edits[i];
    if(i>0 && d.e>edits[i-1].s) throw new Error('Interní chyba: překrývající se úpravy');
    out=out.slice(0,d.s)+d.t+out.slice(d.e);
  }
  return {text:out,count:edits.length};
}

/* Order the top-level symbols the way KiCad writes them: base symbols first, then derived ones
   (by inheritance depth), each group by name compared character by character. Saving here and
   then in KiCad (or the other way round) therefore doesn't shuffle the file. */
function kicadOrder(text){
  const root=parseSexpr(text);
  const nodes=kids(root,'symbol');
  if(nodes.length<2) return text;
  const byName=new Map(nodes.map(n=>[n.c[1].v,n]));
  const depth=n=>{ let d=0, cur=n, guard=0;
    while(guard++<20){ const e=kid(cur,'extends'); if(!e) break; const p=byName.get(e.c[1].v); if(!p) break; d++; cur=p; }
    return d; };
  const items=nodes.map((n,i)=>({n,i,name:n.c[1].v,d:depth(n)}));
  const sorted=items.slice().sort((a,b)=>a.d-b.d||(a.name<b.name?-1:a.name>b.name?1:0));
  if(sorted.every((x,i)=>x.i===i)) return text;
  // each block = from the start of its line to its closing parenthesis; between blocks only whitespace
  const lineStart=n=>text.lastIndexOf('\n',n.s-1)+1;
  for(let i=1;i<nodes.length;i++) if(!/^\s*$/.test(text.slice(nodes[i-1].e,lineStart(nodes[i])))) return text;
  const EOL=text.includes('\r\n')?'\r\n':'\n';
  const first=nodes[0], last=nodes[nodes.length-1];
  return text.slice(0,lineStart(first))+sorted.map(x=>text.slice(lineStart(x.n),x.n.e)).join(EOL)+text.slice(last.e);
}

async function save(as){ try{ await save0(as); } finally{ saving=false; } }
async function save0(as){
  if(!lib) return;
  commitEdit();
  let out;
  try{ out=buildOutput(); out.text=kicadOrder(out.text); parseSexpr(out.text); }catch(err){ status('Uložení selhalo: '+err.message,'err'); return; }
  try{
    if(serverMode){
      saving=true;
      let path=serverPath, force=false;
      if(as){
        const r=await api('api/saveas?path='+encodeURIComponent(serverPath));
        path=(await r.json()).path; if(!path) return; force=true;
      }
      let r=await fetch('api/file?path='+encodeURIComponent(path),{method:'PUT',headers:force?{'X-Force':'1'}:{'X-Mtime':serverMtime},body:out.text});
      if(r.status===409){
        if(!confirm('Soubor\n'+path+'\nbyl mezitím změněn na disku (např. KiCadem).\n\nPřepsat ho přesto tvými změnami?')) { status('Neuloženo – soubor byl změněn na disku','err'); return; }
        r=await fetch('api/file?path='+encodeURIComponent(path),{method:'PUT',headers:{'X-Force':'1'},body:out.text});
      }
      if(!r.ok) throw new Error(await r.text());
      serverMtime=r.headers.get('X-Mtime')||''; serverPath=path; fileName=baseName(path);
      finishSave(out.text); showFileName(); refreshLibList(); markChanged(false); return;
    }
    let h=fileHandle;
    if(as || !h){
      if(window.showSaveFilePicker){
        h=await window.showSaveFilePicker({suggestedName:fileName||'library.kicad_sym'});
      } else { download(out.text,fileName||'library.kicad_sym'); finishSave(out.text); return; }
    }
    if(h.requestPermission && (await h.queryPermission({mode:'readwrite'}))!=='granted'){
      if((await h.requestPermission({mode:'readwrite'}))!=='granted'){ status('Bez oprávnění k zápisu','err'); return; }
    }
    const w=await h.createWritable(); await w.write(out.text); await w.close();
    fileHandle=h; fileName=h.name; serverMode=false; refreshLibList();
    finishSave(out.text);
  }catch(err){ if(err.name!=='AbortError') status('Uložení selhalo: '+(err.message==='Failed to fetch'?'spouštěč neběží – spusť znovu „KiCad Symbol Fields Editor.cmd“':err.message),'err'); }
}
function download(text,name){
  const a=document.createElement('a');
  a.href=URL.createObjectURL(new Blob([text],{type:'text/plain'})); a.download=name; a.click();
  setTimeout(()=>URL.revokeObjectURL(a.href),2000);
}
function finishSave(text){
  const activeName=view[act.r]!=null?lib.syms[view[act.r]].name:null;
  const keep=columns.slice(); keep._extra=new Set();
  lib=buildLib(text);
  columns=collectColumns(keep);
  undoStack=[]; redoStack=[];
  renderTable();
  if(activeName){ const r=view.findIndex(i=>lib.syms[i].name===activeName); if(r>=0){act.r=anchor.r=r;} }
  paintSel(); updateButtons(); renderPreview();
  showFileName();
  status('Uloženo '+new Date().toLocaleTimeString('cs-CZ'),'ok');
}
