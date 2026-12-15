/* KiCad Symbol Fields Editor – „elektrotechnické“ řazení textů s hodnotami součástek */
"use strict";

/* Values are compared by magnitude, with SI prefixes (and R) usable as the decimal point:
     4p7 < 100p < 4n7 < 100n < 1u < 4u7 < 22u        (capacitors)
     0 < 4R7 < 100 < 470 < 1k < 4k7 < 10k < 1M       (resistors)
   Package codes are plain numbers: 0402 < 0603 < 0805 < 1206.
   Text between values is compared case-insensitively; punctuation sorts before letters,
   so "C_..." comes before "CP_...". */
const SI_MULT={p:1e-12,n:1e-9,u:1e-6,'µ':1e-6,m:1e-3,R:1,r:1,k:1e3,K:1e3,M:1e6,G:1e9};
const E_TOKEN=/(\d+(?:[.,]\d+)?)(?:([pnuµmRrkKMG])(\d+)?)?/g;

const eKeyCache=new Map();
function eKey(str){
  let k=eKeyCache.get(str); if(k) return k;
  k=[]; let last=0, m;
  E_TOKEN.lastIndex=0;
  while((m=E_TOKEN.exec(str))){
    if(m.index>last) k.push(str.slice(last,m.index));
    let v=parseFloat(m[1].replace(',','.'));
    if(m[2]){
      if(m[3]) v=parseFloat(m[1]+'.'+m[3])*SI_MULT[m[2]];
      else v*=SI_MULT[m[2]];
    }
    k.push(v);
    last=m.index+m[0].length;
  }
  if(last<str.length) k.push(str.slice(last));
  if(eKeyCache.size>20000) eKeyCache.clear();
  eKeyCache.set(str,k); return k;
}
const eColl=new Intl.Collator('cs',{sensitivity:'base'});
function eCompare(a,b){
  if(a===b) return 0;
  const A=eKey(a), B=eKey(b), n=Math.min(A.length,B.length);
  for(let i=0;i<n;i++){
    const x=A[i], y=B[i];
    if(typeof x==='number' && typeof y==='number'){ if(x!==y) return x<y?-1:1; continue; }
    if(typeof x==='number') return -1;   // value before text
    if(typeof y==='number') return 1;
    const c=eColl.compare(x,y); if(c) return c;
  }
  if(A.length!==B.length) return A.length<B.length?-1:1;
  return a<b?-1:a>b?1:0;                // stable tie-break (e.g. "0603" vs "603")
}
