// 웹판 써치팩(index.html)의 카드와 팩 그림으로 인쇄면을 만든다. 실행: node tools/pictures.js <index.html>
const { chromium } = require('playwright'), path = require('path'), fs = require('fs');
const out = f => path.join(__dirname, '../art', f);
const src = fs.readFileSync(process.argv[2], 'utf8');
const cut = (a, b) => src.slice(src.indexOf(a), src.indexOf(b));
const code = cut('const eye=', 'const sp=');
const ART = new Function(code + ';return ART')();
const font = fs.readFileSync(path.join(__dirname, '../fonts/Jua-Regular.ttf')).toString('base64');
const SC = ['#f7b267', '#9fb6c9', '#f3a6c4', '#7fd6d8'], PC = ['#e5382b', '#0f8f8c', '#7a3db8'], LN = '가나다';
const GR = ['일반', '고급', '반짝', '대박'], SU = ['종이', '양철', '털실', '유리'];
const NAMES = ['딱지벌레', '종이배오리', '가오리연', '천장학', '병뚜껑게', '태엽쥐', '깡통로봇', '태엽고래', '단추무당', '실뭉치냥이', '누비부엉이', '봉제사자', '구슬달팽이', '병속개구리', '스노볼곰', '만화경나비'];
const FR = ['#f4f1e6', '#5fa4f5', 'linear-gradient(115deg,#fff 0 18%,#8fe9da 34%,#f7a3d8 50%,#fff08a 66%,#fff 86%)', 'linear-gradient(120deg,#ffb000,#fff0a0 35%,#ff9400 60%,#ffe680)'];
const svg = (c, a = '') => `<svg viewBox="0 0 100 100" ${a}>${ART[c]}</svg>`;
const card = c => { const s = c >> 2, g = c & 3; return `<div style="width:400px;height:560px;box-sizing:border-box;padding:20px;background:${FR[g]};display:flex;flex-direction:column;gap:12px">
<div style="height:390px;border-radius:14px;border:5px solid #15204a;background:radial-gradient(circle,#ffffffb0,#fff0 62%),repeating-conic-gradient(#ffffff38 0 12deg,#fff0 12deg 24deg),${SC[s]};display:grid;place-items:center">${svg(c, 'width=345')}</div>
<div style="flex:1;border-radius:12px;background:#fffdf4;border:5px solid #15204a;display:flex;flex-direction:column;align-items:center;justify-content:center;line-height:1.05"><b style="font-size:50px">${NAMES[c]}</b><span style="font-size:25px;color:#4b5170">${SU[s]} · ${GR[g]}</span></div></div>` };
const back = `<div style="width:400px;height:560px;box-sizing:border-box;border:20px solid #fff;background:radial-gradient(circle,#ffc928 0 76px,#fff 77px 88px,transparent 89px),repeating-conic-gradient(#1d3c9e 0 15deg,#142a73 15deg 30deg);display:grid;place-items:center"><svg viewBox="-12 -12 24 24" width="110"><path d="M0-10l2.9 6.6 7.1.7-5.4 4.7 1.6 7L0 5.3-6.2 9l1.6-7L-10-2.7l7.1-.7z" fill="#1d3c9e"/></svg></div>`;
const ridge = y => Array.from({ length: 17 }, (_, i) => `<path d="M${5 + i * 3.1} ${y}v8" stroke="#0004" stroke-width="1"/><path d="M${6.1 + i * 3.1} ${y}v8" stroke="#fff5" stroke-width=".7"/>`).join('');
// 띠의 높이와 별의 좌우 차이는 웹판과 똑같은 자리다
const pack = (l, a, b, rear) => { const by = a ? 21 : 16.5, sx = b ? 33.5 : 26.5, c = PC[l];
  return `<svg viewBox="4 2 52 80" width="624" height="960" style="display:block"><defs><linearGradient id="g" x1="0" y1="0" x2="1" y2=".25"><stop offset="0" stop-color="#fff" stop-opacity=".18"/><stop offset=".45" stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".25"/></linearGradient></defs>
<rect x="4" y="2" width="52" height="80" fill="${c}"/>${rear ? `<path d="M27 2h6v80h-6z" fill="#0003"/><rect x="10" y="50" width="40" height="14" fill="#fffdf4"/>` : `<path d="M4 14h52" stroke="#fff8" stroke-width=".8"/>
<g stroke="#fff" stroke-opacity=".16" stroke-width="2.5">${Array.from({ length: 16 }, (_, i) => `<path d="M30 47L${30 + 60 * Math.cos(i * .3927)} ${47 + 60 * Math.sin(i * .3927)}"/>`).join('')}</g>
<rect x="4" y="${by}" width="52" height="7" fill="#fffdf4"/><circle cx="30" cy="47" r="18.8" fill="#15204a"/><circle cx="30" cy="47" r="18" fill="#fffdf4"/><path transform="translate(${sx} 47) scale(1.25)" d="M0-10l2.9 6.6 7.1.7-5.4 4.7 1.6 7L0 5.3-6.2 9l1.6-7L-10-2.7l7.1-.7z" fill="${c}"/><text x="30" y="71.8" text-anchor="middle" font-size="5.6" fill="#fff" font-family="J">${LN[l]}라인 · 카드 3장</text>`}
<rect x="4" y="2" width="52" height="8" fill="#fff4"/><rect x="4" y="74" width="52" height="8" fill="#fff4"/>${ridge(2)}${ridge(74)}<rect x="4" y="2" width="52" height="80" fill="url(#g)"/></svg>` };
const box = (l, side) => side === 'front' ? `<div style="width:512px;height:384px;background:${PC[l]};position:relative;overflow:hidden;color:#fff"><div style="position:absolute;inset:0;background:repeating-conic-gradient(from 0deg at 50% 62%,#fff2 0 9deg,#fff0 9deg 18deg)"></div><div style="position:absolute;top:22px;left:0;right:0;height:74px;background:#ffc928;color:#15204a;font-size:54px;text-align:center;line-height:74px">${LN[l]}라인 20팩</div><div style="position:absolute;left:146px;top:118px;width:220px;height:220px;border-radius:50%;background:#fffdf4;border:8px solid #15204a;box-sizing:border-box;display:grid;place-items:center">${svg(3 + l * 4, 'width=165')}</div><div style="position:absolute;bottom:10px;left:16px;font-size:27px">대박 1장</div><div style="position:absolute;bottom:10px;right:16px;font-size:27px">반짝 4장</div></div>`
  : `<div style="width:512px;height:384px;background:${PC[l]};display:grid;place-items:center"><div style="width:100%;height:74px;background:#ffc928"></div></div>`;
const bill = (t, a, b) => `<div style="width:300px;height:140px;box-sizing:border-box;border:8px solid ${b};background:repeating-linear-gradient(45deg,${a} 0 6px,${b}55 6px 8px),${a};display:flex;align-items:center;justify-content:space-between;padding:0 14px;color:${b}"><svg viewBox="-12 -12 24 24" width="74"><circle r="11" fill="#fffdf4"/><path d="M0-10l2.9 6.6 7.1.7-5.4 4.7 1.6 7L0 5.3-6.2 9l1.6-7L-10-2.7l7.1-.7z" fill="${b}"/></svg><b style="font-size:58px">${t}</b></div>`;
(async () => {
  const br = await chromium.launch(), p = await br.newPage({ viewport: { width: 1000, height: 1000 } });
  const shot = async (h, f, w = 1) => {
    await p.setContent(`<style>@font-face{font-family:J;src:url(data:font/ttf;base64,${font})}body{margin:0;font-family:J;color:#15204a}b{font-weight:400}#x{display:inline-block;zoom:${w}}</style><div id="x">${h}</div>`);
    await p.evaluate(() => document.fonts.ready);
    await p.locator('#x').screenshot({ path: out(f), omitBackground: true });
  };
  for (let c = 0; c < 16; c++) {
    await shot(card(c), `card_${c}.png`);
    await shot(`<div style="width:128px;height:128px;background:${SC[c >> 2]}">${svg(c, 'width=128')}</div>`, `art_${c}.png`);
  }
  await shot(back, 'card_back.png');
  for (let l = 0; l < 3; l++) {
    for (const a of [0, 1]) for (const b of [0, 1]) await shot(pack(l, a, b), `pack_${l}${a}${b}.png`);
    await shot(pack(l, 0, 0, 1), `pack_${l}_back.png`);
    await shot(box(l, 'front'), `box_${l}.png`); await shot(box(l, 'top'), `boxtop_${l}.png`);
  }
  await shot(bill('1,000', '#a9c8f0', '#1f4f9a'), 'bill1000.png'); await shot(bill('10,000', '#b9e0a6', '#23693a'), 'bill10000.png');
  await shot(`<div style="width:128px;height:128px;background:#ffc928;border-radius:24px;overflow:hidden">${svg(3, 'width=128')}</div>`, '../icon.png');
  await br.close();
})();
