// 게임 규칙과 숫자는 모두 이 파일에 있습니다.
(function(root){
const R=Math.random, pick=a=>a[Math.floor(R()*a.length)];
const norm=(m,s)=>m+s*Math.sqrt(-2*Math.log(1-R()))*Math.cos(6.283185*R());
const GR=['일반','고급','반짝','대박'], SU=['종이','양철','털실','유리'];
const NAMES=[['딱지벌레','종이배오리','가오리연','천장학'],['병뚜껑게','태엽쥐','깡통로봇','태엽고래'],['단추무당','실뭉치냥이','누비부엉이','봉제사자'],['구슬달팽이','병속개구리','스노볼곰','만화경나비']];
const VAL=[50,200,1200,6000];
// 카드 번호 = 재질*4 + 등급
const suit=c=>c>>2, gr=c=>c&3, name=c=>NAMES[suit(c)][gr(c)];
const CFG={pack:1000,box:20000,boxN:20,shelfN:9,bus:300,start:20000,loan:10000,repay:13000,hot:1.5,
 w:[16.50,16.62,16.67],wsd:.08,beep:[.1,.85,.93],prior:[.75,.2,.05],loose:[.70,.25,.05],quirkHit:.8,quirkDud:.38,
 up:.2,maxMult:4,fever:3,slots:5,peek:3};
const TOOLS=[
 {id:'loupe',n:'돋보기',cost:2000,d:'인쇄가 어긋난 곳을 글자로 알려 줘요'},
 {id:'scale',n:'정밀 저울',cost:7000,d:'0.01g까지 재요. 반짝이는 카드는 조금 무거워요'},
 {id:'metal',n:'금속 탐지기',cost:12000,d:'은박에 울려요. 가끔 헛울림도 있어요'},
 {id:'light',n:'LED 손전등',cost:40000,d:'마지막 카드의 재질이 비쳐 보여요'}];
function mkPack(line,kind,quirk){
 const s=Math.floor(R()*4), cards=[Math.floor(R()*4)*4, Math.floor(R()*4)*4+(R()<.3?1:0)];
 cards.push(s*4+(kind===0?(R()<.5?0:1):kind+1));
 const good=R()<(kind?CFG.quirkHit:CFG.quirkDud), f=[R()<.5?1:0,R()<.5?1:0];
 f[quirk[line].f]=good?quirk[line].v:1-quirk[line].v;
 return {id:Math.floor(R()*1e12),line,kind,cards,f,w:+norm(CFG.w[kind],CFG.wsd).toFixed(2),b:R()<CFG.beep[kind],seen:{}};
}
const draw=p=>{let r=R(),i=0;while(i<p.length-1&&(r-=p[i])>0)i++;return i};
const shuffle=a=>{for(let i=a.length-1;i>0;i--){const j=Math.floor(R()*(i+1));[a[i],a[j]]=[a[j],a[i]]}return a};
function mkShelf(q){const l=Math.floor(R()*3);return Array.from({length:CFG.shelfN},()=>mkPack(l,draw(CFG.loose),q))}
function mkBox(q,l,up){return shuffle([2,up?2:1,1,1,1,...Array(CFG.boxN-5).fill(0)]).map(k=>mkPack(l,k,q))}
const EV=[270,1345,6145];
// 도구로 본 값. 잰 순간에 꽂혀 있던 카드의 효과가 그대로 남는다 (seen 값 2 = 태엽쥐나 깡통로봇의 도움을 받음)
const weight=p=>p.seen.scale===2?+(CFG.w[p.kind]+(p.w-CFG.w[p.kind])/2).toFixed(2):p.w;
const beeps=p=>p.seen.metal===2?p.b&&p.kind>0:p.b;
function post(p,pr=CFG.prior){let a=pr.slice();
 if(p.mark)a=a.map((x,i)=>(p.mark===1)===(i>0)?x:0);
 if(p.seen.scale){const sd=p.seen.scale===2?CFG.wsd/2:CFG.wsd,w=weight(p);a=a.map((x,i)=>x*Math.exp(-((w-CFG.w[i])**2)/(2*sd**2)))}
 if(p.seen.metal){const q=p.seen.metal===2?[0,CFG.beep[1],CFG.beep[2]]:CFG.beep,b=beeps(p);a=a.map((x,i)=>x*(b?q[i]:1-q[i]))}
 const t=a[0]+a[1]+a[2];return t>0?a.map(x=>x/t):pr}
const sealed=(p,S)=>Math.max(100,Math.round(post(p).reduce((s,x,i)=>s+x*EV[i],0)*.9*(S&&has(S,13)?1.2:1)/50)*50);
const HANDS=[
 {id:'t0',n:'일반 세쌍둥이',d:'같은 일반 카드 3장',pay:200,same:0},
 {id:'t1',n:'고급 세쌍둥이',d:'같은 고급 카드 3장',pay:700,same:1},
 {id:'t2',n:'반짝 세쌍둥이',d:'같은 반짝 카드 3장',pay:4000,same:2},
 {id:'q0',n:'일반 사총사',d:'일반 카드를 네 재질 모두',pay:250,cards:[0,4,8,12]},
 {id:'q1',n:'고급 사총사',d:'고급 카드를 네 재질 모두',pay:900,cards:[1,5,9,13]},
 {id:'q2',n:'반짝 사총사',d:'반짝 카드를 네 재질 모두',pay:5500,cards:[2,6,10,14]},
 ...[0,1,2,3].map(s=>({id:'f'+s,n:SU[s]+' 한 가족',d:SU[s]+' 카드를 일반부터 대박까지',pay:8000,cards:[0,1,2,3].map(g=>s*4+g)}))];
// spare=true면 한 장씩은 남기고 겹친 카드만으로 가능한지 본다
function handCards(h,inv,spare){const m=spare?1:0;
 if(h.cards)return h.cards.every(c=>inv[c]>m)?h.cards:null;
 let best=null;for(let s=0;s<4;s++){const c=s*4+h.same;if(inv[c]>=3+m&&(best===null||inv[c]>inv[best]))best=c}
 return best===null?null:[best,best,best]}
const mkQuirk=()=>{const o=shuffle([{f:0,v:0},{f:0,v:1},{f:1,v:0},{f:1,v:1}]);return o.slice(0,3)};
// ── 꽂는 카드 (주머니) ──
const FX=['꽝마다 오르는 배수가 0.03 더 올라요','다른 가게로 가도 배수를 잃지 않아요. 단, 피버 중에 옮기면 배수도 잃어요','피버가 3팩에서 4팩으로 늘어요','피버가 끝나도 올린 배수의 4분의 1이 남아요',
 '다른 가게 가기가 공짜예요','저울 오차가 절반으로 줄어요','탐지기가 꽝 팩에는 절대 안 울려요','새 상자를 사면 당첨 팩 2개에 표시가 있어요',
 '꽝을 3번 연속 뜯을 때마다 300원을 받아요','상자 값이 1,500원 싸져요','새 상자를 사면 꽝 팩 5개에 표시가 있어요','새 상자마다 50% 확률로 반짝 1장이 대박으로 바뀌어요. 대신 탐지기를 쓸 수 없어요',
 '꽝을 뜯을 때마다 50원을 받아요','안 뜯고 파는 값이 20% 올라요','족보 상금이 10% 올라요','대박 카드의 배수 상금이 30% 올라요'];
const has=(S,c)=>S.pin.includes(c);
const free=(S,c)=>S.inv[c]-(has(S,c)?1:0);           // 팔기, 족보, 교환에 쓸 수 있는 장수
const freeInv=S=>S.inv.map((n,c)=>free(S,c));
const canPin=(S,c)=>!S.packs.length&&S.inv[c]>0&&!has(S,c)&&S.pin.length<CFG.slots;
function pin(S,c){if(!canPin(S,c))return false;S.pin.push(c);return true}
function unpin(S,c){if(S.packs.length||!has(S,c))return false;S.pin=S.pin.filter(x=>x!==c);return true}
// ── 배수와 피버 ──
const cent=x=>Math.round(x*100)/100;
function openPack(S,p){ // 팩 하나를 뜯는다. 화면에 보여 줄 내용을 돌려준다
 S.packs=S.packs.filter(x=>x!==p);
 const c=p.cards[2],win=p.kind>0,o={c,win,isNew:!S.inv[c]&&!p.cards.slice(0,2).includes(c),base:VAL[gr(c)],m0:S.mult,inFever:S.fever>0,bonus:0,extra:[],started:false,ended:false};
 p.cards.forEach(x=>S.inv[x]++);
 if(win){o.bonus=Math.round(o.base*(S.mult-1)*(gr(c)===3&&has(S,15)?1.3:1));S.duds=0}
 else{if(has(S,12))o.extra.push([12,50]);
  if(has(S,8)&&++S.duds%3===0)o.extra.push([8,300])}
 if(o.inFever){if(--S.fever===0){o.ended=true;S.mult=has(S,3)?cent(1+(S.mult-1)/4):1}}
 else if(win){S.fever=CFG.fever+(has(S,2)?1:0);o.started=true}
 else S.mult=Math.min(CFG.maxMult,cent(S.mult+CFG.up+(has(S,0)?.03:0)));
 S.m+=o.bonus+o.extra.reduce((s,x)=>s+x[1],0);o.m1=S.mult;o.fever=S.fever;return o}
// ── 가게 ──
const busCost=S=>has(S,4)?0:CFG.bus, boxCost=S=>CFG.box-(has(S,9)?1500:0);
const moveDay=S=>{S.hot=(S.hot+1+Math.floor(R()*3))%4};
function goShop(S){if(S.m<busCost(S))return false;S.m-=busCost(S);if(!has(S,1)||S.fever)S.mult=1;S.fever=0;S.duds=0;
 S.shelf=mkShelf(S.q);S.peek=0;S.bl=Math.floor(R()*3);moveDay(S);return true}
function buyBox(S){if(S.m<boxCost(S))return false;S.m-=boxCost(S);const b=mkBox(S.q,S.bl,has(S,11)&&R()<.5);
 if(has(S,7))shuffle(b.filter(p=>p.kind)).slice(0,2).forEach(p=>p.mark=1);
 if(has(S,10))shuffle(b.filter(p=>!p.kind)).slice(0,5).forEach(p=>p.mark=2);
 S.packs.push(...b);S.duds=0;S.st.box++;S.bl=Math.floor(R()*3);moveDay(S);return true}
function buyLoose(S,p){if(S.m<CFG.pack||!S.shelf.includes(p))return false;S.m-=CFG.pack;S.shelf=S.shelf.filter(x=>x!==p);S.packs.unshift(p);return true}
// 도구로 검사. 진열대 팩은 가게마다 3개까지 ('' = 됨, 글 = 안 되는 까닭)
const looked=p=>TOOLS.some(t=>p.seen[t.id]);
function whyNot(S,p,id){if(id==='metal'&&has(S,11))return '봉제사자를 꽂은 동안에는 탐지기를 쓸 수 없어요';
 if(S.shelf.includes(p)&&!looked(p)&&S.peek>=CFG.peek)return `이 가게에서는 팩 ${CFG.peek}개까지만 검사할 수 있어요`;return ''}
function inspect(S,p,id){if(p.seen[id]||!S.tools[id]||whyNot(S,p,id))return false;
 if(S.shelf.includes(p)&&!looked(p))S.peek++;
 p.seen[id]=(id==='scale'&&has(S,5))||(id==='metal'&&has(S,6))?2:1;return true}
const handPay=(S,h)=>Math.round(h.pay*(has(S,14)?1.1:1));
const fresh=()=>{const q=mkQuirk();return{v:2,m:CFG.start,mult:1,fever:0,duds:0,pin:[],peek:0,inv:Array(16).fill(0),q,shelf:mkShelf(q),packs:[],tools:{},bl:Math.floor(R()*3),hot:Math.floor(R()*4),owe:0,note:{},st:{op:0,hit:0,box:0,best:0},won:0,snd:1}};
root.L={R,pick,GR,SU,NAMES,VAL,suit,gr,name,CFG,TOOLS,mkPack,mkShelf,mkBox,post,sealed,HANDS,handCards,mkQuirk,shuffle,EV,
 weight,beeps,looked,FX,has,free,freeInv,canPin,pin,unpin,openPack,busCost,boxCost,goShop,buyBox,buyLoose,whyNot,inspect,handPay,fresh};
})(typeof window!=='undefined'?window:globalThis);
