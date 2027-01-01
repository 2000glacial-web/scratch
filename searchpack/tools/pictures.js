// 카드 120장과 팩, 걸이 종이, 상자의 인쇄면을 만든다. 실행: node tools/pictures.js
const { chromium } = require('playwright'), path = require('path'), fs = require('fs');
const out = f => path.join(__dirname, '../art', f);
const font = fs.readFileSync(path.join(__dirname, '../fonts/Jua-Regular.ttf')).toString('base64');
const FIRST = [0, 60, 90, 110, 120], GR = ['노말', '레어', '초레어', '대박'];
const PC = ['#e5382b', '#0f8f8c', '#5a2fb8'], LN = ['5장 팩', '7장 팩', '10장 팩'], CN = [5, 7, 10];
// 꽂는 카드의 효과 (scripts/data.gd의 FX_OF와 같은 순서)
const FX = { 1: '꽝마다 배수 +0.03 더', 2: '가게 옮기기 공짜', 3: '꽝 3번 연속마다 돈', 4: '꽝마다 조금씩 돈', 61: '가게 옮겨도 배수 유지', 62: '저울 오차 절반', 63: '상자 1,500원 할인', 64: '안 뜯고 팔기 +20%', 91: '피버 4팩으로', 92: '탐지기 헛울림 없음', 93: '상자의 꽝 5개 표시', 94: '족보 상금 +10%', 111: '피버 끝나도 배수 남음', 112: '상자의 당첨 2개 표시', 113: '상자에 대박 한 장 더?', 114: '대박 배수 상금 +30%' };
const star = (c, n, px) => Array.from({ length: n }, () => `<svg viewBox="-11 -11 22 22" width="${px}"><path d="M0-10l2.9 6.6 7.1.7-5.4 4.7 1.6 7L0 5.3-6.2 9l1.6-7L-10-2.7l7.1-.7z" fill="${c}"/></svg>`).join('');
// 등급마다 테두리, 바탕, 숫자가 모두 다르다
const ST = [
  { edge: '#b9b5a6', line: '#8c897c', bg: '#f1eee4', ink: '#4d4f58', tag: '#8c897c', tt: '#fff' },
  { edge: 'linear-gradient(135deg,#0a4fc4,#58c4ff 45%,#0a4fc4)', line: '#fff', bg: 'radial-gradient(circle at 50% 46%,#d6f0ff 0,#63b4f5 42%,#1554b8 100%)', ink: '#fff', st: '#0b2f78', tag: '#0b3fa8', tt: '#fff' },
  { edge: 'linear-gradient(135deg,#7a00c9,#ff6ae6 30%,#ffd0fa 50%,#c41cff 70%,#5a00a8)', line: '#ffe3ff', bg: 'repeating-conic-gradient(from 4deg at 50% 46%,#ff9df33a 0 8deg,#fff0 8deg 16deg),radial-gradient(circle at 50% 46%,#ff7bea 0,#a31bd8 45%,#31005f 100%)', ink: '#fff', st: '#4a007e', tag: '#8a10c4', tt: '#fff' },
  { edge: 'linear-gradient(135deg,#a85f00,#ffd94a 25%,#fffbe0 50%,#ffc21f 70%,#b36a00)', line: '#3a2000', bg: 'repeating-conic-gradient(from 3deg at 50% 46%,#ffcf3aa0 0 7.5deg,#fff0 7.5deg 15deg),radial-gradient(circle at 50% 46%,#ffef9a 0,#c97a00 30%,#3a1c00 75%,#150900 100%)', ink: 'linear-gradient(#fffce0,#ffd02e 55%,#ff9a00)', st: '#2a1400', tag: '#d3281c', tt: '#ffe98a' }];
const card = c => { const g = FIRST.findLastIndex(f => c >= f), s = ST[g], n = c + 1, fx = FX[n], px = n > 99 ? 150 : 190;
  const num = s.ink[0] === 'l' ? `<div style="position:relative;font-size:${px}px;line-height:1"><span style="-webkit-text-stroke:22px ${s.st};color:${s.st}">${n}</span><span style="position:absolute;inset:0;background:${s.ink};-webkit-background-clip:text;color:transparent">${n}</span></div>`
    : `<div style="position:relative;font-size:${px}px;line-height:1">${s.st ? `<span style="-webkit-text-stroke:18px ${s.st};color:${s.st}">${n}</span>` : ''}<span style="${s.st ? 'position:absolute;inset:0;' : ''}color:${s.ink}">${n}</span></div>`;
  return `<div style="width:320px;height:448px;box-sizing:border-box;padding:${g ? 20 : 12}px;background:${s.edge}"><div style="height:100%;box-sizing:border-box;border:${g ? 4 : 2}px solid ${s.line};border-radius:12px;background:${s.bg};display:flex;flex-direction:column;align-items:center;justify-content:space-between;overflow:hidden">
<div style="width:100%;background:${s.tag};color:${s.tt};display:flex;align-items:center;justify-content:center;gap:8px;font-size:${g ? 40 : 28}px;line-height:${g ? 56 : 40}px">${GR[g]}<span style="display:flex">${g ? star(s.tt, g, 26) : ''}</span></div>${num}
<div style="min-height:52px;width:100%;${fx ? 'background:#fffdf4;border-top:4px solid #15204a;' : ''}color:#15204a;font-size:${fx && fx.length > 11 ? 23 : 26}px;line-height:52px;text-align:center;white-space:nowrap">${fx || ''}</div></div></div>` };
// 카드첩의 작은 칸. 숫자는 게임이 그 위에 또렷하게 적는다
const tile = g => `<div style="width:128px;height:128px;box-sizing:border-box;padding:${g ? 11 : 5}px;background:${ST[g].edge}"><div style="height:100%;border-radius:8px;background:${ST[g].bg}"></div></div>`;
const back = `<div style="width:400px;height:560px;box-sizing:border-box;border:20px solid #fff;background:radial-gradient(circle,#ffc928 0 76px,#fff 77px 88px,transparent 89px),repeating-conic-gradient(#1d3c9e 0 15deg,#142a73 15deg 30deg);display:grid;place-items:center"><svg viewBox="-12 -12 24 24" width="110"><path d="M0-10l2.9 6.6 7.1.7-5.4 4.7 1.6 7L0 5.3-6.2 9l1.6-7L-10-2.7l7.1-.7z" fill="#1d3c9e"/></svg></div>`;
const ridge = y => Array.from({ length: 17 }, (_, i) => `<path d="M${5 + i * 3.1} ${y}v8" stroke="#0004" stroke-width="1"/><path d="M${6.1 + i * 3.1} ${y}v8" stroke="#fff5" stroke-width=".7"/>`).join('');
// 띠의 높이와 별의 좌우가 팩마다 조금씩 다르다 (좋은 팩의 인쇄 버릇)
const pack = (l, a, b, rear) => { const by = a ? 21 : 16.5, sx = b ? 33.5 : 26.5, c = PC[l];
  return `<svg viewBox="4 2 52 80" width="624" height="960" style="display:block"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2=".25"><stop offset="0" stop-color="#fff" stop-opacity=".18"/><stop offset=".45" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".25"/></linearGradient>
<radialGradient id="d" cx=".5" cy=".56" r=".75"><stop offset="0" stop-color="${['#ff8a4a', '#35d6b8', '#a06bff'][l]}"/><stop offset="1" stop-color="${['#b5160f', '#04504f', '#1a0a4a'][l]}"/></radialGradient></defs>
<rect x="4" y="2" width="52" height="80" fill="${rear ? c : 'url(#d)'}"/>${rear ? `<path d="M27 2h6v80h-6z" fill="#0003"/><rect x="10" y="50" width="40" height="14" fill="#fffdf4"/>` : `
<g fill="${l === 2 ? '#ffd34a' : '#fff'}" fill-opacity="${l === 2 ? .34 : .17}">${Array.from({ length: 14 }, (_, i) => { const t = i * .4488, w = .11; return `<path d="M30 47L${30 + 70 * Math.cos(t)} ${47 + 70 * Math.sin(t)}L${30 + 70 * Math.cos(t + w * 2)} ${47 + 70 * Math.sin(t + w * 2)}z"/>` }).join('')}</g>
<rect x="4" y="${by}" width="52" height="7" fill="${l === 2 ? '#ffd34a' : '#fffdf4'}"/>
<circle cx="30" cy="46" r="16.6" fill="#15204a"/><circle cx="30" cy="46" r="15.8" fill="${l === 2 ? '#1c1038' : '#fffdf4'}"/><path transform="translate(${sx} 46) scale(1.1)" d="M0-10l2.9 6.6 7.1.7-5.4 4.7 1.6 7L0 5.3-6.2 9l1.6-7L-10-2.7l7.1-.7z" fill="${l === 2 ? '#ffd34a' : c}"/>
<rect x="9" y="62.8" width="42" height="10.4" rx="2" fill="#15204a"/><text x="30" y="70.9" text-anchor="middle" font-size="8.6" fill="${l === 2 ? '#ffd34a' : '#fff'}" font-family="J">카드 ${CN[l]}장</text>`}
<rect x="4" y="2" width="52" height="8" fill="#fff4"/><rect x="4" y="74" width="52" height="8" fill="#fff4"/>${ridge(2)}${ridge(74)}<rect x="4" y="2" width="52" height="80" fill="url(#g)"/></svg>` };
const head = l => `<div style="width:520px;height:170px;background:linear-gradient(${['#ffe27a,#ffc928', '#a6ecff,#45c3f0', '#fff0a8,#f0a400'][l]});position:relative;color:#15204a"><div style="position:absolute;left:0;right:0;bottom:0;height:22px;background:${PC[l]}"></div><div style="position:absolute;left:0;right:0;bottom:20px;text-align:center;font-size:72px;line-height:72px">${LN[l]}</div></div>`;
const box = `<div style="width:500px;height:173px;background:${PC[0]};position:relative;overflow:hidden;color:#fff"><div style="position:absolute;inset:0;background:repeating-conic-gradient(from 0deg at 50% 90%,#fff2 0 9deg,#fff0 9deg 18deg)"></div><div style="position:absolute;inset:16px 0 auto;text-align:center;font-size:74px;line-height:80px">5장 팩 20개</div><div style="position:absolute;inset:auto 0 0;height:54px;background:#ffc928;color:#15204a;font-size:36px;line-height:54px;text-align:center">초레어 4장 · 대박 1장</div></div>`;
const lid = `<div style="width:500px;height:200px;background:radial-gradient(circle at 50% 60%,#ff8a4a,#b5160f);position:relative;overflow:hidden;display:grid;place-items:center"><div style="position:absolute;inset:0;background:repeating-conic-gradient(from 0deg at 50% 60%,#fff3 0 9deg,#fff0 9deg 18deg)"></div><div style="position:relative;display:flex">${star('#ffd34a', 3, 130)}</div></div>`;
const bill = (t, a, b) => `<div style="width:300px;height:140px;box-sizing:border-box;border:8px solid ${b};background:repeating-linear-gradient(45deg,${a} 0 6px,${b}55 6px 8px),${a};display:flex;align-items:center;justify-content:space-between;padding:0 14px;color:${b}"><svg viewBox="-12 -12 24 24" width="74"><circle r="11" fill="#fffdf4"/><path d="M0-10l2.9 6.6 7.1.7-5.4 4.7 1.6 7L0 5.3-6.2 9l1.6-7L-10-2.7l7.1-.7z" fill="${b}"/></svg><b style="font-size:58px">${t}</b></div>`;
(async () => {
  const br = await chromium.launch(), p = await br.newPage({ viewport: { width: 1000, height: 1000 } });
  await p.setContent(`<style>@font-face{font-family:J;src:url(data:font/ttf;base64,${font})}body{margin:0;font-family:J;color:#15204a}#x{display:inline-block}</style><div id="x">가1</div>`);
  const shot = async (h, f) => {
    await p.evaluate(async h => { document.getElementById('x').innerHTML = h; await document.fonts.ready }, h);
    await p.locator('#x').screenshot({ path: out(f) });
  };
  for (let c = 0; c < 120; c++) await shot(card(c), `card_${c}.png`);
  for (let g = 0; g < 4; g++) await shot(tile(g), `tile_${g}.png`);
  await shot(back, 'card_back.png');
  for (let l = 0; l < 3; l++) {
    for (const a of [0, 1]) for (const b of [0, 1]) await shot(pack(l, a, b), `pack_${l}${a}${b}.png`);
    await shot(pack(l, 0, 0, 1), `pack_${l}_back.png`); await shot(head(l), `head_${l}.png`);
  }
  await shot(box, 'box_front.png'); await shot(lid, 'box_lid.png');
  await shot(bill('1,000', '#a9c8f0', '#1f4f9a'), 'bill1000.png'); await shot(bill('10,000', '#b9e0a6', '#23693a'), 'bill10000.png');
  await shot(`<div style="width:128px;height:128px;overflow:hidden"><div style="zoom:.4">${card(110)}</div></div>`, '../icon.png');
  await br.close();
})();
