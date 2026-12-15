/* KiCad Symbol Fields Editor – Parser S-výrazů (formát .kicad_sym) – zachovává pozice v textu pro přesné úpravy */
"use strict";

/* ============================================================
   S-expression parser (keeps source offsets for surgical edits)
   ============================================================ */
function parseSexpr(text){
  let i=0; const n=text.length;
  const isWs=c=>c===32||c===9||c===10||c===13;
  function skip(){ while(i<n && isWs(text.charCodeAt(i))) i++; }
  function list(){
    const node={t:'l',s:i,c:[]}; i++;
    for(;;){
      skip();
      if(i>=n) throw new Error('Neočekávaný konec souboru');
      const ch=text[i];
      if(ch===')'){ i++; node.e=i; return node; }
      if(ch==='('){ node.c.push(list()); continue; }
      if(ch==='"'){
        const s=i; i++; let parts=[]; let st=i;
        while(i<n && text[i]!=='"'){
          if(text[i]==='\\'){
            parts.push(text.slice(st,i)); const e=text[i+1];
            parts.push(e==='n'?'\n':e==='t'?'\t':e==='r'?'\r':e); i+=2; st=i;
          } else i++;
        }
        parts.push(text.slice(st,i)); i++;
        node.c.push({t:'s',v:parts.join(''),s,e:i}); continue;
      }
      const s=i;
      while(i<n){ const c=text.charCodeAt(i); if(isWs(c)||c===40||c===41) break; i++; }
      node.c.push({t:'a',v:text.slice(s,i),s,e:i});
    }
  }
  skip();
  if(text[i]!=='(') throw new Error('Soubor nezačíná „(“');
  return list();
}
const head=n=>n&&n.t==='l'&&n.c[0]?n.c[0].v:null;
const kids=(n,h)=>n.c.filter(x=>x.t==='l'&&head(x)===h);
const kid=(n,h)=>n.c.find(x=>x.t==='l'&&head(x)===h);
const num=(n,k)=>parseFloat(n.c[k].v);
const quote=s=>'"'+String(s).replace(/\\/g,'\\\\').replace(/"/g,'\\"').replace(/\n/g,'\\n')+'"';
function hasFlag(n,flag){ // (hide yes) | (hide) | bare atom hide
  if(!n) return false;
  for(const x of n.c){
    if(x.t==='a' && x.v===flag) return true;
    if(x.t==='l' && head(x)===flag) return !x.c[1] || x.c[1].v!=='no';
  }
  return false;
}
