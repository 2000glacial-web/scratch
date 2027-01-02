// 카드 31장과 팩의 인쇄면을 만든다. 실행: node tools/pictures.js
const { chromium } = require('playwright'), path = require('path'), fs = require('fs');
const out = f => path.join(__dirname, '../art', f);
const font = fs.readFileSync(path.join(__dirname, '../fonts/Jua-Regular.ttf')).toString('base64');
const FIRST = [0, 12, 20, 26, 30, 31], GR = ['일반', '고급', '반짝', '대박', '엔딩'];
const rep = (n, f) => Array.from({ length: n }, (_, i) => f(i)).join('');
const rnd = (i, k) => { const x = Math.sin(i * 127.1 + k * 311.7) * 43758.5453; return x - Math.floor(x) };
const stars = (n, k, c = '#fff', r = 1) => rep(n, i => `<circle cx="${rnd(i, k) * 200 - 100}" cy="${rnd(i, k + 1) * 200 - 100}" r="${(.4 + rnd(i, k + 2) * 1.3) * r}" fill="${c}" opacity="${.35 + rnd(i, k + 3) * .65}"/>`);
const spark = (x, y, r, c = '#fff') => `<path transform="translate(${x} ${y})" d="M0-${r}Q${r * .1}-${r * .1} ${r} 0Q${r * .1} ${r * .1} 0 ${r}Q-${r * .1} ${r * .1}-${r} 0Q-${r * .1}-${r * .1} 0-${r}z" fill="${c}"/>`;
const cloud = (x, y, s, c, d = '#0000') => `<g transform="translate(${x} ${y}) scale(${s})"><path d="M-46 18a20 20 0 0 1 4-39a29 29 0 0 1 54-8a22 22 0 0 1 30 20a14 14 0 0 1 2 27z" fill="${c}"/><path d="M-46 18a20 20 0 0 1-15-13q50 9 117-4a14 14 0 0 1-12 17z" fill="${d}"/></g>`;
const rays = (n, r0, r1, c, w = .5) => rep(n, i => { const a = i / n * 6.2832, d = 3.1416 / n * w; return `<path d="M${r0 * Math.cos(a - d)} ${r0 * Math.sin(a - d)}L${r1 * Math.cos(a)} ${r1 * Math.sin(a)}L${r0 * Math.cos(a + d)} ${r0 * Math.sin(a + d)}z" fill="${c}"/>` });
const moon = (c, d) => `<circle r="52" fill="${c}"/><circle cx="-16" cy="-14" r="10" fill="${d}"/><circle cx="18" cy="12" r="14" fill="${d}"/><circle cx="-14" cy="26" r="7" fill="${d}"/><circle cx="22" cy="-24" r="6" fill="${d}"/>`;
// 카드 값은 설정.txt를 따르므로 그림에 적지 않고 게임이 그 위에 적는다
// [이름, 위쪽 하늘색, 아래쪽 하늘색, 그림]  그림의 칸은 가운데가 0인 200x200
const C = [
  ['조각구름', '#7cc4ee', '#d9f0fb', cloud(4, 6, 1.15, '#fff', '#c4dcea')],
  ['빗방울', '#5f7f9f', '#a9c0d2', rep(7, i => `<path transform="translate(${-66 + i * 22} ${[-30, 24, -52, 12, -22, 42, -44][i]}) scale(${[.9, 1.1, .8, 1.5, .8, 1, .9][i]})" d="M0-18Q14 4 0 14Q-14 4 0-18z" fill="#dff2ff" stroke="#3d6c97" stroke-width="2"/>`)],
  ['눈송이', '#8fb6d6', '#e4f1fa', rep(6, i => `<g transform="rotate(${i * 60})" stroke="#fff" stroke-width="7" stroke-linecap="round" fill="none"><path d="M0 0V-62M0-36l-15-13M0-36l15-13M0-20l-10-8M0-20l10-8"/></g>`)],
  ['아침 안개', '#c9d3d6', '#eef0ea', `<circle cy="-18" r="26" fill="#fff6d0"/>` + rep(5, i => `<rect x="${-80 + i * 9}" y="${-16 + i * 17}" width="${130 - i * 6}" height="9" rx="4.5" fill="#fff" opacity=".85"/>`)],
  ['산들바람', '#8fd0c0', '#e0f4e8', `<g fill="none" stroke="#fff" stroke-width="9" stroke-linecap="round"><path d="M-74-18H20a20 20 0 1 0-18-28"/><path d="M-60 8H52a18 18 0 1 1-15 28"/><path d="M-74 34H-4a14 14 0 1 1-12 22"/></g>`],
  ['먹구름', '#4f5a6c', '#8c96a5', cloud(-14, -18, .9, '#5b6476', '#454d5e') + cloud(10, 12, 1.15, '#2f3747', '#232a38')],
  ['우박', '#6c8a9f', '#bccdd6', rep(9, i => `<circle cx="${rnd(i, 3) * 130 - 65}" cy="${rnd(i, 7) * 120 - 60}" r="${9 + rnd(i, 9) * 11}" fill="#f4fbff" stroke="#8fb2c6" stroke-width="3"/>`)],
  ['이슬', '#9ccf8a', '#e3f3cf', `<path d="M-70 52Q-20-70 74-44Q40 46-70 52z" fill="#4f9a4a"/><path d="M-70 52Q0-10 74-44" stroke="#3a7a38" stroke-width="4" fill="none"/><circle cx="6" cy="2" r="19" fill="#dff6ff" stroke="#8cc4dd" stroke-width="3"/><circle cx="-1" cy="-5" r="5" fill="#fff"/>`],
  ['서리', '#a7bfd8', '#eff6fc', rep(5, i => `<path d="M${-72 + i * 36} 66V${-20 + (i % 2) * 34}M${-72 + i * 36} 30l-15-16m15 16l15-16M${-72 + i * 36} 52l-13-13m13 13l13-13" stroke="#fff" stroke-width="6" stroke-linecap="round"/>`)],
  ['소나기', '#566b8c', '#9fb1c6', cloud(0, -28, 1.05, '#e6ebf2', '#b8c3d2') + rep(6, i => `<path d="M${-46 + i * 19} ${8 + (i % 2) * 12}l-10 34" stroke="#d3ecff" stroke-width="6" stroke-linecap="round"/>`)],
  ['저녁 하늘', '#4b4f9a', '#ff9f6b', rep(4, i => `<rect x="-90" y="${10 + i * 17}" width="180" height="9" rx="4" fill="#ffd9a0" opacity="${.85 - i * .16}"/>`) + `<path d="M-46 4a46 46 0 0 1 92 0z" fill="#ffe08a"/>`],
  ['작은 별', '#26356b', '#5b6fb4', stars(22, 5) + spark(0, 0, 46, '#fff4c0')],
  ['초승달', '#14295f', '#3d63ad', stars(26, 11) + `<path d="M18-58a60 60 0 1 0 38 88a50 50 0 1 1-38-88z" fill="#ffe9a0"/>`],
  ['보름달', '#101f4c', '#35509a', stars(26, 13) + `<circle r="64" fill="#fff6cf" opacity=".22"/>` + moon('#fff0b8', '#e6cf8c')],
  ['번개', '#2c2450', '#6a5fa8', cloud(0, -36, 1.05, '#8f87c8', '#6e66a6') + `<path d="M8-22L-26 28H-4L-16 76L32 12H8L24-22z" fill="#ffdf3d" stroke="#fff8c8" stroke-width="3"/>`],
  ['무지개', '#6cc6f0', '#e2f6ff', ['#f2564b', '#ff9f3a', '#ffe04a', '#5ccc6a', '#4a9bf0', '#8a62d8'].map((c, i) => `<path d="M${-76 + i * 9} 44a${76 - i * 9} ${76 - i * 9} 0 0 1 ${152 - i * 18} 0" fill="none" stroke="${c}" stroke-width="9.5"/>`).join('') + cloud(-54, 46, .55, '#fff', '#d4e6f0') + cloud(54, 46, .55, '#fff', '#d4e6f0')],
  ['북두칠성', '#0e1b46', '#2e4690', stars(20, 17) + (p => `<path d="M${p.join('L')}" fill="none" stroke="#9fc0ff" stroke-width="2.5"/>` + p.map(q => spark(...q.split(' '), 15, '#fff6cf')).join(''))(['-74 -34', '-44 -42', '-20 -24', '4 -6', '10 30', '56 38', '62 0'])],
  ['회오리', '#3a6a72', '#a9c9bd', rep(8, i => `<ellipse cx="${Math.sin(i * 1.1) * 9}" cy="${-58 + i * 17}" rx="${64 - i * 7.6}" ry="9" fill="none" stroke="#eefaf4" stroke-width="7"/>`)],
  ['달무리', '#122048', '#3c4d86', `<circle r="70" fill="none" stroke="#cfe0ff" stroke-width="7" opacity=".7"/><circle r="56" fill="none" stroke="#ffd9f0" stroke-width="3" opacity=".7"/><g transform="scale(.6)">${moon('#fdf7df', '#dfd6b4')}</g>`],
  ['새벽별', '#1f3a78', '#ffa98a', stars(14, 19) + rays(8, 8, 66, '#ffffffa0', .8) + spark(0, 0, 70, '#fff')],
  ['별똥별', '#170f45', '#5b2f9a', stars(34, 23) + `<path d="M74-70L-34 50A15 15 0 0 1-54 30z" fill="url(#tail)"/>` + spark(-42, 40, 38, '#fff6b0')],
  ['고리 행성', '#1b0f42', '#6a2f8f', stars(34, 29) + `<g transform="rotate(-20)"><ellipse rx="86" ry="24" fill="none" stroke="#ffd58a" stroke-width="9"/><circle r="45" fill="#ff8f7a"/><path d="M-43-12Q0 4 43-12M-44 6Q0 22 44 6" stroke="#ffc9a0" stroke-width="8" fill="none"/><path d="M-86 0a86 24 0 0 0 172 0" fill="none" stroke="#fff0c0" stroke-width="9"/></g>`],
  ['오로라', '#07142f', '#0f3a4a', stars(30, 31) + rep(3, i => `<path d="M${-96 + i * 34} 60Q${-70 + i * 40}-10 ${-54 + i * 36}-70Q${-20 + i * 36}-76 ${-4 + i * 36}-60Q${-40 + i * 44} 0 ${-50 + i * 44} 64z" fill="${['#48ffb0', '#5ad8ff', '#c77bff'][i]}" opacity=".62"/>`) + `<path d="M-100 70L-50 40L-14 64L34 34L100 72V100H-100z" fill="#050b18"/>`],
  ['은하수', '#0a0a2c', '#2a1a5c', `<g transform="rotate(-38)"><ellipse rx="130" ry="30" fill="#8f7bff" opacity=".45"/><ellipse rx="130" ry="16" fill="#ffc6f0" opacity=".5"/>${rep(90, i => `<circle cx="${rnd(i, 41) * 240 - 120}" cy="${(rnd(i, 42) + rnd(i, 43) - 1) * 32}" r="${.8 + rnd(i, 44) * 2}" fill="#fff"/>`)}</g>` + stars(30, 47)],
  ['꼬리별', '#0b1238', '#1f4f8a', stars(34, 53) + `<path d="M-46-34Q40-40 96-84Q50 0 90 60Q20 10-46-4z" fill="#7fe0ff" opacity=".55"/><path d="M-46-30Q30-26 92-50Q40 0-46-8z" fill="#e8fbff" opacity=".8"/><circle cx="-46" cy="-19" r="20" fill="#fff"/>`],
  ['달빛 바다', '#111a4c', '#3a4ea8', stars(22, 59) + `<circle cy="-34" r="32" fill="#fff6cf"/><rect x="-100" y="16" width="200" height="90" fill="#0c1a4a"/>` + rep(6, i => `<rect x="${-34 + i * 4}" y="${22 + i * 12}" width="${68 - i * 8}" height="6" rx="3" fill="#ffeeb0" opacity="${1 - i * .12}"/>`)],
  ['태양', '#c2410c', '#ffb31a', rays(16, 44, 98, '#ffe66a', .9) + `<circle r="50" fill="#fff3a0"/><circle r="42" fill="#ffc21a"/><path d="M-30-6Q-10-22 8-10T34-14M-28 16Q-6 4 12 14T32 12" stroke="#ff8a00" stroke-width="5" fill="none" stroke-linecap="round"/>`],
  ['개기일식', '#1a0508', '#5a1408', rays(28, 46, 96, '#ff9a3a', .9) + rays(20, 46, 78, '#fff0b0', .9) + `<circle r="52" fill="#fff6d0"/><circle r="47" fill="#08030a"/>` + spark(35, -33, 26)],
  ['초신성', '#200636', '#7a0f5c', stars(40, 61) + rays(24, 10, 100, '#ff6ac0', .7) + rays(12, 10, 84, '#ffe08a', .6) + `<circle r="30" fill="#fff" opacity=".85"/>` + spark(0, 0, 96)],
  ['소용돌이 은하', '#050418', '#1f1050', stars(44, 67) + `<g transform="rotate(-24) scale(1 .62)">${rep(2, k => rep(70, i => { const a = i * .085 + k * 3.1416, r = 12 + i * 1.22; return `<circle cx="${r * Math.cos(a)}" cy="${r * Math.sin(a)}" r="${13 - i * .13}" fill="${i < 24 ? '#fff0b0' : i < 48 ? '#ff9ad8' : '#8f9bff'}" opacity=".5"/>` }))}<circle r="22" fill="#fffbe0"/></g>`],
  ['마지막 별', '#000', '#0b0b1e', stars(60, 71, '#bcd0ff', .8) + `<circle r="74" fill="none" stroke="#fff" stroke-width="1" opacity=".5"/><circle r="58" fill="#fff" opacity=".1"/><circle r="36" fill="#fff" opacity=".22"/>` + rays(12, 6, 92, '#ffffff70', .5) + spark(0, 0, 88)]];
const ST = [
  { edge: '#c4c0b2', bg: '#f6f3e8', ink: '#4a4c55', tag: '#8c897c', tt: '#fff' },
  { edge: 'linear-gradient(135deg,#0a7a5c,#6fe6b6 45%,#0a7a5c)', bg: '#eafff5', ink: '#0a4f3c', tag: '#0a7a5c', tt: '#fff' },
  { edge: 'linear-gradient(135deg,#7a2be0,#ff8cf0 28%,#e9f4ff 50%,#6ad0ff 72%,#5a2bd0)', bg: '#2a1260', ink: '#fff', tag: '#8a3be8', tt: '#fff' },
  { edge: 'linear-gradient(135deg,#a85f00,#ffd94a 25%,#fffbe0 50%,#ffc21f 70%,#b36a00)', bg: '#3a0d04', ink: '#ffe48a', tag: '#d3281c', tt: '#fff3b0' },
  { edge: 'linear-gradient(135deg,#fff,#9fb4ff 30%,#fff 50%,#ffd6f6 70%,#fff)', bg: '#04040c', ink: '#fff', tag: '#fff', tt: '#04040c' }];
const sky = ([, a, b, art], w, h, id) => `<svg viewBox="-100 -100 200 200" preserveAspectRatio="xMidYMid slice" width="${w}" height="${h}" style="display:block"><defs><linearGradient id="${id}" x2="0" y2="1"><stop stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient><linearGradient id="tail" x1="1" y1="0" x2="0" y2="1"><stop stop-color="#fff" stop-opacity="0"/><stop offset="1" stop-color="#ffe98a"/></linearGradient></defs><rect x="-120" y="-120" width="240" height="240" fill="url(#${id})"/>${art}</svg>`;
const card = c => { const g = FIRST.findLastIndex(f => c >= f), s = ST[g], n = C[c];
  return `<div style="width:500px;height:700px;box-sizing:border-box;padding:${g > 1 ? 26 : 20}px;background:${s.edge}"><div style="height:100%;border-radius:14px;background:${s.bg};overflow:hidden;position:relative;color:${s.ink}">
<div style="height:74px;background:${s.tag};color:${s.tt};font-size:44px;line-height:76px;text-align:center">${GR[g]}</div>${sky(n, '100%', 420, 'k')}
<div style="text-align:center;font-size:${n[0].length > 6 ? 54 : 62}px;line-height:80px">${n[0]}</div></div></div>` };
const back = `<div style="width:500px;height:700px;box-sizing:border-box;border:22px solid #fffaf0;background:radial-gradient(circle,#fff3c8 0 92px,#fffaf0 93px 104px,transparent 105px),repeating-conic-gradient(#1e6f9c 0 12deg,#175a86 12deg 24deg);display:grid;place-items:center">${'<svg viewBox="-50 -50 100 100" width="170">' + planet() + '</svg>'}</div>`;
function planet() { return `<g transform="rotate(-20)"><ellipse rx="44" ry="12" fill="none" stroke="#12385a" stroke-width="6"/><circle r="24" fill="#f0623a"/><path d="M-23-6Q0 3 23-6M-23 5Q0 14 23 5" stroke="#ffc08a" stroke-width="4" fill="none"/><path d="M-44 0a44 12 0 0 0 88 0" fill="none" stroke="#12385a" stroke-width="6"/></g>` }
// 팩: 로고와 봉합선은 게임이 그 위에 따로 얹는다 (겉모습 차이). 봉합선 자리는 회색 주름만
const ridge = y => rep(33, i => `<rect x="${i * 16}" y="${y}" width="8" height="80" fill="#cfcfcf"/>`);
const pack = rear => `<svg viewBox="0 0 520 800" width="520" height="800" style="display:block"><defs><radialGradient id="d" cx=".5" cy=".42" r=".8"><stop stop-color="#58c8e6"/><stop offset=".55" stop-color="#1f83b8"/><stop offset="1" stop-color="#14527f"/></radialGradient></defs><rect width="520" height="800" fill="url(#d)"/>
${rear ? `<rect x="244" y="80" width="32" height="640" fill="#0e3f66" opacity=".55"/><rect x="60" y="500" width="400" height="160" rx="12" fill="#fffaf0"/><text x="260" y="568" text-anchor="middle" font-size="50" fill="#12385a">카드 5장</text><text x="260" y="628" text-anchor="middle" font-size="38" fill="#12385a">무엇이 나올까요</text>`
    : `<g fill="#fff" opacity=".13">${rep(16, i => { const a = i * .3927; return `<path d="M260 330L${260 + 900 * Math.cos(a)} ${330 + 900 * Math.sin(a)}L${260 + 900 * Math.cos(a + .19)} ${330 + 900 * Math.sin(a + .19)}z"/>` })}</g><rect x="0" y="560" width="520" height="118" fill="#12385a"/><text x="260" y="648" text-anchor="middle" font-size="92" fill="#fff6d8">하늘 카드</text>`}
<rect width="520" height="80" fill="#f2f2f2"/><rect y="720" width="520" height="80" fill="#f2f2f2"/>${ridge(0)}${ridge(720)}</svg>`;
const logo = `<svg viewBox="-50 -50 100 100" width="384" height="384" style="display:block"><circle r="47" fill="#12385a"/><circle r="43" fill="#fff6d8"/>${planet().replace('rotate(-20)', 'rotate(-20) scale(.84)')}</svg>`;
(async () => {
  const br = await chromium.launch(), p = await br.newPage({ viewport: { width: 1000, height: 1000 } });
  await p.setContent(`<style>@font-face{font-family:J;src:url(data:font/ttf;base64,${font})}body,text{margin:0;font-family:J}html,body{background:transparent}#x{display:inline-block}</style><div id="x">가1</div>`);
  const shot = async (h, f) => { await p.evaluate(async h => { document.getElementById('x').innerHTML = h; await document.fonts.ready }, h); await p.locator('#x').screenshot({ path: out(f), omitBackground: true }) };
  for (let c = 0; c < C.length; c++) await shot(card(c), `card_${c}.png`);
  await shot(back, 'card_back.png'); await shot(pack(0), 'pack.png'); await shot(pack(1), 'pack_back.png'); await shot(logo, 'logo.png');
  await shot(`<div style="width:256px;height:256px;border-radius:40px;background:#04040c;overflow:hidden">${sky(C[30], 256, 256, 'k')}</div>`, '../icon.png');
  if (process.argv[2]) await p.setViewportSize({ width: 1700, height: 1300 }), await shot(`<div style="width:1680px;display:flex;flex-wrap:wrap;zoom:.38">${rep(31, i => card(i).replace(/url\(#k\)/g, `url(#k${i})`).replace('id="k"', `id="k${i}"`))}</div>`, process.argv[2]);
  await br.close();
})();
