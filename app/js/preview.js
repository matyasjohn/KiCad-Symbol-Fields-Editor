/* KiCad Symbol Fields Editor – Náhled symbolu (SVG) */
"use strict";

/* ============================================================
   Symbol preview (SVG)
   ============================================================ */
const svg=document.getElementById('svg');
const COL={body:'#840000',fillBg:'#ffffc2',pin:'#840000',pinName:'#006464',pinNum:'#a90000',field:'#006464',text:'#006464',hidden:'#a9a9a9'};
const DEF_W=0.1524, FONT_K=1.4;
let vb=null, bbox=null;

function renderPreview(){
  const nm=document.getElementById('pvName'), ctl=document.getElementById('pvCtl'), info=document.getElementById('info');
  if(!lib||!view.length){ nm.textContent='—'; ctl.innerHTML=''; info.innerHTML=''; svg.innerHTML=''; return; }
  const s=lib.syms[view[act.r]];
  if(pvSymName!==s.origName){ pvSymName=s.origName; pvUnit=1; pvStyle=1; }
  // graphics come from the root parent for derived symbols
  const g=rootOf(s);
  const units=Math.max(1,...g.subs.map(x=>x.unit));
  const styles=Math.max(1,...g.subs.map(x=>x.style));
  if(pvUnit>units) pvUnit=1; if(pvStyle>styles) pvStyle=1;
  nm.textContent=s.name;
  ctl.innerHTML='';
  if(units>1){
    const sel=document.createElement('select');
    for(let u=1;u<=units;u++){ const sub=g.subs.find(x=>x.unit===u); const un=sub&&kid(sub.node,'unit_name');
      sel.add(new Option('Jednotka '+String.fromCharCode(64+u)+(un?' – '+un.c[1].v:''),u)); }
    sel.value=pvUnit; sel.onchange=()=>{ pvUnit=+sel.value; draw(s,g); fitView(); };
    ctl.appendChild(sel);
  }
  if(styles>1){
    const sel=document.createElement('select'); sel.add(new Option('Standard',1)); sel.add(new Option('De Morgan',2));
    sel.value=pvStyle; sel.onchange=()=>{ pvStyle=+sel.value; draw(s,g); fitView(); }; ctl.appendChild(sel);
  }
  const fb=document.createElement('button'); fb.textContent='Celý'; fb.onclick=fitView; ctl.appendChild(fb);
  const tags=[]; if(s.ext) tags.push('odvozen z '+(parentOf(s)?.name||s.ext)); if(s.power) tags.push('napájecí symbol');
  if(tags.length) ctl.appendChild(Object.assign(document.createElement('span'),{textContent:tags.join(' · ')}));
  const pinCount=g.subs.reduce((a,x)=>a+kids(x.node,'pin').length,0);
  const derived=lib.syms.filter(x=>!x.deleted&&parentOf(x)===s).map(x=>x.name);
  const rows=[['Jednotek',units],['Pinů',pinCount]];
  if(derived.length) rows.push(['Odvozené symboly',derived.join(', ')]);
  const flags=['in_bom','on_board','exclude_from_sim'].map(f=>{ const n=kid((s.node||g.node),f); return n?f+': '+n.c[1].v:null; }).filter(Boolean);
  if(flags.length) rows.push(['Příznaky',flags.join(' · ')]);
  for(const e of s.entries) if(!e.deleted && !['Reference','Value'].includes(e.key) && e.value) rows.push([colLabel(e.key),e.value]);
  info.innerHTML='<dl>'+rows.map(([a,b])=>{
    const v=/^https?:\/\//.test(String(b))?`<a href="${esc(b)}" target="_blank" rel="noopener">${esc(b)}</a>`:esc(b);
    return `<dt>${esc(a)}</dt><dd>${v}</dd>`; }).join('')+'</dl>';
  const keep=vb&&svg.dataset.sym===s.origName+'|'+pvUnit+'|'+pvStyle;
  draw(s,g);
  if(!keep) fitView(); else applyVB();
}

function draw(s,g){
  svg.dataset.sym=s.origName+'|'+pvUnit+'|'+pvStyle;
  const out=[]; const bb={x0:Infinity,y0:Infinity,x1:-Infinity,y1:-Infinity};
  const ext=(x,y)=>{ if(x<bb.x0)bb.x0=x; if(x>bb.x1)bb.x1=x; if(y<bb.y0)bb.y0=y; if(y>bb.y1)bb.y1=y; };
  const P=(n)=>[num(n,1),-num(n,2)]; // lib y-up → svg y-down
  const strokeOf=n=>{ const st=kid(n,'stroke'); const w=st&&kid(st,'width')?num(kid(st,'width'),1):0;
    let col=COL.body; const cc=st&&kid(st,'color'); if(cc&&(+cc.c[4].v)>0&&(+cc.c[1].v+ +cc.c[2].v+ +cc.c[3].v)>0) col=`rgba(${cc.c[1].v},${cc.c[2].v},${cc.c[3].v},${cc.c[4].v})`;
    const tp=st&&kid(st,'type'); const dash=tp?({dash:'0.6 0.3',dot:'0.1 0.3',dash_dot:'0.6 0.3 0.1 0.3'}[tp.c[1].v]||''):'';
    return `stroke="${col}" stroke-width="${w>0?w:DEF_W}"${dash?` stroke-dasharray="${dash}"`:''}`; };
  const fillOf=n=>{ const f=kid(n,'fill'); const t=f&&kid(f,'type')?kid(f,'type').c[1].v:'none';
    if(t==='outline') return `fill="${COL.body}"`; if(t==='background') return `fill="${COL.fillBg}"`;
    if(t==='color'){ const c=kid(f,'color'); if(c) return `fill="rgba(${c.c[1].v},${c.c[2].v},${c.c[3].v},${c.c[4].v})"`; }
    return 'fill="none"'; };
  const subs=g.subs.filter(x=>(x.unit===0||x.unit===pvUnit)&&(x.style===0||x.style===pvStyle));
  // filled shapes first (background), then the rest – like KiCad
  const items=[]; for(const sub of subs) for(const it of sub.node.c) if(it.t==='l') items.push(it);
  const order=it=>{ const f=kid(it,'fill'); const t=f&&kid(f,'type')?kid(f,'type').c[1].v:''; return t==='background'?0:1; };
  items.sort((a,b)=>order(a)-order(b));
  const pinNamesN=s.pinNames||g.pinNames, pinNumbersN=s.pinNumbers||g.pinNumbers;
  const nameOffset=pinNamesN&&kid(pinNamesN,'offset')?num(kid(pinNamesN,'offset'),1):0.508;
  const namesHidden=hasFlag(pinNamesN,'hide'), numbersHidden=hasFlag(pinNumbersN,'hide');
  const pins=[];
  for(const it of items){
    const h=head(it);
    if(h==='rectangle'){ const [x0,y0]=P(kid(it,'start')),[x1,y1]=P(kid(it,'end'));
      out.push(`<rect x="${Math.min(x0,x1)}" y="${Math.min(y0,y1)}" width="${Math.abs(x1-x0)}" height="${Math.abs(y1-y0)}" ${strokeOf(it)} ${fillOf(it)} stroke-linejoin="round"/>`); ext(x0,y0); ext(x1,y1); }
    else if(h==='polyline'||h==='bezier'){ const pts=kids(kid(it,'pts'),'xy').map(P); pts.forEach(p=>ext(...p));
      if(h==='bezier'&&pts.length===4) out.push(`<path d="M${pts[0]} C${pts[1]} ${pts[2]} ${pts[3]}" ${strokeOf(it)} ${fillOf(it)}/>`);
      else out.push(`<polyline points="${pts.map(p=>p.join(',')).join(' ')}" ${strokeOf(it)} ${fillOf(it)} stroke-linejoin="round" stroke-linecap="round"/>`); }
    else if(h==='circle'){ const [cx,cy]=P(kid(it,'center')), r=num(kid(it,'radius'),1); ext(cx-r,cy-r); ext(cx+r,cy+r);
      out.push(`<circle cx="${cx}" cy="${cy}" r="${r}" ${strokeOf(it)} ${fillOf(it)}/>`); }
    else if(h==='arc' && kid(it,'mid')){ const a=P(kid(it,'start')),m=P(kid(it,'mid')),b=P(kid(it,'end'));
      const d=arcPath(a,m,b); [a,m,b].forEach(p=>ext(...p)); out.push(`<path d="${d}" ${strokeOf(it)} ${fillOf(it)}/>`); }
    else if(h==='text'){ const at=kid(it,'at'); const [x,y]=P(at); const ang=(at.c[3]?num(at,3):0)/10;
      if(!hasFlag(kid(it,'effects'),'hide')) out.push(textSvg(it.c[1].v,x,y,ang,kid(it,'effects'),COL.text,ext)); }
    else if(h==='text_box'){ const st=kid(it,'start'), en=kid(it,'end');
      if(st&&en){ const [x0,y0]=P(st),[x1,y1]=P(en); out.push(`<rect x="${Math.min(x0,x1)}" y="${Math.min(y0,y1)}" width="${Math.abs(x1-x0)}" height="${Math.abs(y1-y0)}" ${strokeOf(it)} ${fillOf(it)}/>`);
        out.push(textSvg(it.c[1].v,(x0+x1)/2,(y0+y1)/2,0,kid(it,'effects'),COL.text,ext)); } }
    else if(h==='pin') pins.push(it);
  }
  for(const p of pins) out.push(pinSvg(p,nameOffset,namesHidden,numbersHidden,ext));
  // visible fields with current (edited) values
  for(const e of s.entries){
    if(e.deleted) continue; const pn=e.ni>=0?s.propNodes[e.ni]:e.src; if(!pn) continue;
    const eff=kid(pn,'effects'); if(hasFlag(pn,'hide')||hasFlag(eff,'hide')) continue;
    const at=kid(pn,'at'); if(!at) continue; const [x,y]=P(at);
    let txt=e.value; if(e.key==='Reference') txt+='?';
    if(hasFlag(pn,'show_name')) txt=e.key+': '+txt;
    out.push(textSvg(txt,x,y,at.c[3]?num(at,3):0,eff,COL.field,ext));
  }
  if(!isFinite(bb.x0)){ bb.x0=-5;bb.y0=-5;bb.x1=5;bb.y1=5; }
  bbox=bb;
  const grid=`<defs><pattern id="gp" width="2.54" height="2.54" patternUnits="userSpaceOnUse"><circle cx="0" cy="0" r="0.09" fill="#c9c4b5"/></pattern></defs><rect x="-500" y="-500" width="1000" height="1000" fill="url(#gp)"/>`;
  const cross=`<path d="M-0.8 0H0.8M0 -0.8V0.8" stroke="#b5ae9c" stroke-width="0.08"/>`;
  svg.innerHTML=grid+cross+out.join('');
}

function arcPath(a,m,b){
  const [ax,ay]=a,[bx,by]=m,[cx,cy]=b;
  const d=2*(ax*(by-cy)+bx*(cy-ay)+cx*(ay-by));
  if(Math.abs(d)<1e-9) return `M${a}L${b}`;
  const ux=((ax*ax+ay*ay)*(by-cy)+(bx*bx+by*by)*(cy-ay)+(cx*cx+cy*cy)*(ay-by))/d;
  const uy=((ax*ax+ay*ay)*(cx-bx)+(bx*bx+by*by)*(ax-cx)+(cx*cx+cy*cy)*(bx-ax))/d;
  const r=Math.hypot(ax-ux,ay-uy);
  const ang=(x,y)=>Math.atan2(y-uy,x-ux); const norm=v=>{ v%=2*Math.PI; return v<0?v+2*Math.PI:v; };
  const a0=ang(ax,ay), am=ang(bx,by), a1=ang(cx,cy);
  const dm=norm(am-a0), d1=norm(a1-a0);
  const sweep=dm<d1?1:0; const span=sweep?d1:2*Math.PI-d1;
  return `M${ax},${ay}A${r},${r} 0 ${span>Math.PI?1:0} ${sweep} ${cx},${cy}`;
}

function fontOf(eff){
  const f=eff&&kid(eff,'font'); const sz=f&&kid(f,'size')?num(kid(f,'size'),1):1.27;
  return {size:sz,bold:hasFlag(f,'bold'),italic:hasFlag(f,'italic'),color:(()=>{ const c=f&&kid(f,'color'); return c&&+c.c[4].v>0&&(+c.c[1].v+ +c.c[2].v+ +c.c[3].v)>0?`rgb(${c.c[1].v},${c.c[2].v},${c.c[3].v})`:null; })()};
}
function markup(str){
  // KiCad markup: ~{overbar}, _{sub}, ^{sup}
  let out='', i=0;
  while(i<str.length){
    const m=/^([~_^])\{/.exec(str.slice(i));
    if(m){ let depth=1,j=i+2; while(j<str.length&&depth){ if(str[j]==='{')depth++; else if(str[j]==='}')depth--; j++; }
      const inner=esc(str.slice(i+2,j-1));
      out+= m[1]==='~'?`<tspan text-decoration="overline">${inner}</tspan>`: m[1]==='_'?`<tspan baseline-shift="sub" font-size="75%">${inner}</tspan>`:`<tspan baseline-shift="super" font-size="75%">${inner}</tspan>`;
      i=j; } else { out+=esc(str[i]); i++; }
  }
  return out;
}
function textSvg(str,x,y,angDeg,eff,col,ext,opts={}){
  const f=fontOf(eff); const j=eff&&kid(eff,'justify'); const js=j?j.c.slice(1).map(a=>a.v):[];
  let anchor=opts.anchor||(js.includes('left')?'start':js.includes('right')?'end':'middle');
  let base=opts.base||(js.includes('top')?'hanging':js.includes('bottom')?'text-after-edge':'central');
  let a=((angDeg%360)+360)%360;
  // KiCad keeps text readable: 180→0, 270→90 with flipped justification
  if(a>90&&a<=270){ a=(a+180)%360; anchor=anchor==='start'?'end':anchor==='end'?'start':anchor;
    base=base==='hanging'?'text-after-edge':base==='text-after-edge'?'hanging':base; }
  const fs=f.size*FONT_K; const w=str.length*f.size*0.85;
  // extend bbox approx
  const dx=anchor==='start'?[0,w]:anchor==='end'?[-w,0]:[-w/2,w/2];
  if(Math.abs(a-90)<1){ ext(x-f.size,y-dx[1]); ext(x+f.size,y-dx[0]); } else { ext(x+dx[0],y-f.size); ext(x+dx[1],y+f.size); }
  const rot=a?` transform="rotate(${-a} ${x} ${y})"`:'';
  return `<text x="${x}" y="${y}" font-size="${fs}" fill="${opts.color||f.color||col}" text-anchor="${anchor}" dominant-baseline="${base}"${f.bold?' font-weight="bold"':''}${f.italic?' font-style="italic"':''}${rot}${opts.op?` opacity="${opts.op}"`:''}>${markup(str)}</text>`;
}

function pinSvg(p,nameOffset,namesHidden,numbersHidden,ext){
  const at=kid(p,'at'); const x=num(at,1), y=-num(at,2), ang=at.c[3]?num(at,3):0;
  const L=kid(p,'length')?num(kid(p,'length'),1):2.54;
  const hidden=hasFlag(p,'hide');
  const rad=ang*Math.PI/180, dx=Math.round(Math.cos(rad)*1e6)/1e6, dy=-Math.round(Math.sin(rad)*1e6)/1e6;
  const ex=x+dx*L, ey=y+dy*L;
  ext(x,y); ext(ex,ey);
  const col=hidden?COL.hidden:COL.pin, op=hidden?0.6:1;
  const style=p.c[2]?p.c[2].v:'line';
  let o=`<g opacity="${op}">`;
  const R=0.635;
  let lx=x, ly=y;
  if(style.includes('inverted')){ const cx=ex-dx*R, cy=ey-dy*R; o+=`<circle cx="${cx}" cy="${cy}" r="${R}" fill="none" stroke="${col}" stroke-width="${DEF_W}"/>`; o+=`<line x1="${x}" y1="${y}" x2="${ex-dx*2*R}" y2="${ey-dy*2*R}" stroke="${col}" stroke-width="${DEF_W}"/>`; }
  else if(L>0) o+=`<line x1="${x}" y1="${y}" x2="${ex}" y2="${ey}" stroke="${col}" stroke-width="${DEF_W}"/>`;
  if(style.includes('clock')){ const px=-dy, py=dx, c=R; // triangle inside body
    o+=`<polyline points="${ex+px*c},${ey+py*c} ${ex+dx*c},${ey+dy*c} ${ex-px*c},${ey-py*c}" fill="none" stroke="${col}" stroke-width="${DEF_W}"/>`; }
  if(style==='input_low'||style==='clock_low'||style==='output_low'){ const px=-dy,py=dx;
    o+=`<polyline points="${ex},${ey} ${ex-dx*R*2},${ey-dy*R*2+(dx?-R*2:0)} ${ex-dx*R*2},${ey-dy*R*2}" fill="none" stroke="${col}" stroke-width="${DEF_W}"/>`; }
  o+=`<circle cx="${x}" cy="${y}" r="0.25" fill="none" stroke="${col}" stroke-width="0.05"/>`;
  const nameN=kid(p,'name'), numN=kid(p,'number');
  const name=nameN?nameN.c[1].v:'', number=numN?numN.c[1].v:'';
  const vertical=Math.abs(dx)<0.5;
  const gap=0.25;
  const showName=!namesHidden && name && name!=='~' && !hasFlag(kid(nameN,'effects'),'hide');
  const showNum=!numbersHidden && number && !hasFlag(kid(numN,'effects'),'hide');
  const mx=(x+ex)/2, my=(y+ey)/2;
  const T=(s,px,py,eff,c,anchor,base)=>textSvg(s,px,py,vertical?90:0,eff,c,ext,{anchor,base,op:1});
  if(nameOffset>0){
    if(showName){ const nx=ex+dx*nameOffset, ny=ey+dy*nameOffset;
      // direction along pin away from connection point
      const anc=vertical?(dy<0?'start':'end'):(dx>0?'start':'end');
      o+=T(name,nx,ny,kid(nameN,'effects'),COL.pinName,anc,'central'); }
    if(showNum){ o+=T(number,vertical?mx-gap:mx,vertical?my:my-gap,kid(numN,'effects'),COL.pinNum,'middle','text-after-edge'); }
  } else {
    if(showName) o+=T(name,vertical?mx-gap:mx,vertical?my:my-gap,kid(nameN,'effects'),COL.pinName,'middle','text-after-edge');
    if(showNum) o+=T(number,vertical?mx+gap:mx,vertical?my:my+gap,kid(numN,'effects'),COL.pinNum,'middle','hanging');
  }
  return o+'</g>';
}

/* pan / zoom */
function applyVB(){ if(vb) svg.setAttribute('viewBox',`${vb.x} ${vb.y} ${vb.w} ${vb.h}`); }
function fitView(){
  if(!bbox) return; const r=svg.getBoundingClientRect(); const W=r.width||400,H=r.height||300;
  let w=bbox.x1-bbox.x0, h=bbox.y1-bbox.y0; const m=Math.max(2.54,0.08*Math.max(w,h)); w+=2*m; h+=2*m;
  const k=Math.max(w/W,h/H); const vw=W*k, vh=H*k;
  vb={x:(bbox.x0+bbox.x1)/2-vw/2,y:(bbox.y0+bbox.y1)/2-vh/2,w:vw,h:vh}; applyVB();
}
svg.addEventListener('wheel',e=>{
  if(!vb) return; e.preventDefault(); const r=svg.getBoundingClientRect();
  const k=e.deltaY>0?1.15:1/1.15; const px=vb.x+(e.clientX-r.left)/r.width*vb.w, py=vb.y+(e.clientY-r.top)/r.height*vb.h;
  vb={x:px-(px-vb.x)*k,y:py-(py-vb.y)*k,w:vb.w*k,h:vb.h*k}; applyVB();
},{passive:false});
svg.addEventListener('mousedown',e=>{
  if(!vb) return; e.preventDefault(); svg.classList.add('pan'); const r=svg.getBoundingClientRect(); const x0=e.clientX,y0=e.clientY,v0={...vb};
  const mm=ev=>{ vb.x=v0.x-(ev.clientX-x0)/r.width*v0.w; vb.y=v0.y-(ev.clientY-y0)/r.height*v0.h; applyVB(); };
  const mu=()=>{ svg.classList.remove('pan'); removeEventListener('mousemove',mm); removeEventListener('mouseup',mu); };
  addEventListener('mousemove',mm); addEventListener('mouseup',mu);
});
svg.addEventListener('dblclick',fitView);
new ResizeObserver(()=>{ if(bbox && vb){ fitView(); } }).observe(document.getElementById('svgWrap'));
