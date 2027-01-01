// 모의 실험: node tests/sim.js [판 수]
require('../logic.js');const L=globalThis.L,{VAL,CFG}=L,N=+process.argv[2]||2000;
const P=(S,p,o)=>{ // 당첨일 확률 (o.print 인쇄 버릇을 앎, 검사한 도구는 post가 반영)
 let a=L.post(p);if(o.print){const hit=p.f[S.q[p.line].f]===S.q[p.line].v;a=a.map((x,i)=>x*(hit?(i?.8:.38):(i?.2:.62)));const t=a[0]+a[1]+a[2];a=a.map(x=>x/t)}return a};
const order=(S,o)=>{const sc=new Map(S.packs.map(p=>{const a=P(S,p,o);return[p,(a[1]+5*a[2])/(a[0]+1e-9)]}));
 if(o.sort)S.packs.sort((a,b)=>sc.get(a)-sc.get(b))};
// 다음에 뜯을 팩: 조용한 것부터. 피버가 쓸 만한 배수(1.6 이상)에서 터졌으면 당첨 같은 팩부터
const next=(S,o)=>o.sort&&S.fever&&S.mult>=1.6?S.packs[S.packs.length-1]:S.packs[0];
const scan=(S,ids)=>S.packs.forEach(p=>ids.forEach(i=>L.inspect(S,p,i)));
const MODES={무작정:{},'인쇄+순서':{print:1,sort:1},'도구+순서':{print:1,sort:1,tools:['scale','metal']}};
function boxes(o,pins=[],hop=0){const S=L.fresh();S.m=1e9;(o.tools||[]).forEach(i=>S.tools[i]=1);pins.forEach(c=>{S.inv[c]=1;S.pin.push(c)});
 const m=S.m,B=400;let cards=0;
 for(let b=0;b<B;b++){L.buyBox(S);scan(S,o.tools||[]);order(S,o);
  while(S.packs.length){const before=S.inv.slice();L.openPack(S,next(S,o));S.inv.forEach((n,c)=>cards+=(n-before[c])*VAL[L.gr(c)]);if(hop&&S.fever)L.goShop(S)}}
 return (S.m-m+cards)/B}
const avg=(f,n)=>{let s=0;for(let i=0;i<n;i++)s+=f();return s/n};
console.log('상자 1개 평균 순이익 (유행, 족보 빼고 카드를 기본값으로 셈)');
for(const k in MODES)console.log(' ',k,Math.round(avg(()=>boxes(MODES[k]),20)));
console.log('종이배오리로 피버마다 가게를 옮겨 배수를 지키면');
for(const k in MODES)console.log(' ',k,Math.round(avg(()=>boxes(MODES[k],[1],1),20)),'/ 병뚜껑게까지',Math.round(avg(()=>boxes(MODES[k],[1,4],1),20)));
// 처음부터 16종까지. best: 꽂는 순서
const best=[3,15,7,11,2,10,0,9,5,6,14,12,8,13,1,4];
function game(o){const S=L.fresh(),val=c=>Math.round(VAL[L.gr(c)]*(L.suit(c)===S.hot?CFG.hot:1)),buy=o.buy||[];let op=0,loan=0,peak=0;
 for(let step=0;step<400;step++){
  // 팩이 없을 때: 바꾸기, 도구, 꽂기, 팔기
  for(let c=0;c<16;c++)if(L.gr(c)<3)for(let g=0;g<4;g++){const z=g*4+L.gr(c);if(!o.noSwap&&!S.inv[z]&&S.inv[c]>2){S.inv[c]-=2;S.inv[z]++}}
  if(S.owe&&S.m>=S.owe+CFG.box){S.m-=S.owe;S.owe=0}
  if(S.inv.every(x=>x)&&(!S.owe||S.m>=S.owe))return{win:1,op,loan};
  if(op>600)return{win:0,op,loan};
  // 겹친 카드는 족보와 팔기로 돈이 된다
  for(const h of L.HANDS)for(let c;(c=L.handCards(h,S.inv,1))&&L.handPay(S,h)>c.reduce((s,x)=>s+val(x),0);){c.forEach(x=>S.inv[x]--);S.m+=L.handPay(S,h)}
  S.inv=S.inv.map((n,c)=>{if(n>1){S.m+=(n-1)*val(c);return 1}return n});
  for(const id of buy){const t=L.TOOLS.find(x=>x.id===id);if(!S.tools[id]&&S.m>=t.cost+CFG.box){S.m-=t.cost;S.tools[id]=1}}
  if(o.pin){S.pin=[];for(const c of best){if(c===11&&S.tools.metal)continue;L.pin(S,c)}}
  if(o.strict&&S.m<L.boxCost(S))return{win:0,op,loan};
  if(S.m<L.boxCost(S)){ // 상자를 못 사면 비싼 것부터가 아니라 싼 카드부터 판다
   for(const c of [0,4,8,12,1,5,9,13,2,6,10,14,3,7,11,15]){if(S.m>=L.boxCost(S))break;if(S.inv[c]>0&&val(c)+S.m>=0){ // 카드까지 다 팔아도 상자가 안 되면 낱팩으로
     const all=S.m+S.inv.reduce((s,n,c)=>s+n*val(c),0);if(all<CFG.box)break;L.unpin(S,c);S.m+=val(c);S.inv[c]--}}}
  if(S.m>=L.boxCost(S))L.buyBox(S);
  else{if(S.m<CFG.pack){const c=[0,4,8,12,1,5,9,13,2,6,10,14,3,7,11,15].find(c=>S.inv[c]>0);
     if(c===undefined){if(S.owe)return{win:0,op,loan};S.owe=CFG.repay;S.m+=CFG.loan;loan++;continue}L.unpin(S,c);S.m+=val(c);S.inv[c]--;continue}
   if(!S.shelf.length){if(S.m<CFG.bus+CFG.pack){const c=S.inv.findIndex(x=>x);if(c<0){if(S.owe)return{win:0,op,loan};S.owe=CFG.repay;S.m+=CFG.loan;loan++}else{L.unpin(S,c);S.m+=val(c);S.inv[c]--}continue}L.goShop(S)}
   const q=S.shelf.map(p=>[p,1-P(S,p,o)[0]]).sort((a,b)=>b[1]-a[1])[0][0];L.buyLoose(S,q)}
  scan(S,Object.keys(S.tools));order(S,o);
  while(S.packs.length){L.openPack(S,next(S,o));op++}
 }return{win:0,op,loan}}
console.log('16종 완성률 (600팩 안, '+N+'판)');
for(const [k,o] of Object.entries({무작정:{pin:1},인쇄만:{pin:1,print:1,sort:1},도구까지:{pin:1,print:1,sort:1,buy:['scale','metal']},'상자 살 돈이 없으면 끝: 무작정':{pin:1,strict:1},'상자 살 돈이 없으면 끝: 인쇄만':{pin:1,print:1,sort:1,strict:1},'상자 살 돈이 없으면 끝: 도구까지':{pin:1,print:1,sort:1,buy:['scale','metal'],strict:1},'무작정, 꽂기 없이':{},'무작정, 꽂기와 교환 없이':{noSwap:1}})){
 const r=Array.from({length:N},()=>game(o)),w=r.filter(x=>x.win).map(x=>x.op).sort((a,b)=>a-b);
 console.log(' ',k,(w.length/N*100).toFixed(0)+'%','뜯은 팩 중간',w[w.length>>1],'(',w[w.length>>2],'~',w[w.length*3>>2],') 외상',(r.filter(x=>x.loan).length/N*100).toFixed(0)+'%')}
