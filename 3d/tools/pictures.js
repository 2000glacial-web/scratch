// 복권 그림, 룰렛 판, 슬롯 그림, 지폐를 만든다. 실행: node tools/pictures.js
const { chromium } = require('playwright'), path = require('path');
const out = f => path.join(__dirname, '../art', f);
const I = [
 // 행운
 '<path d="M32 30C20 8 4 22 16 32C4 42 20 56 32 34C44 56 60 42 48 32C60 22 44 8 32 30Z"/><path d="M33 36q2 14 10 20"/>',
 '<path d="M14 10h10v24a8 8 0 0 0 16 0V10h10v26a18 18 0 0 1-36 0z"/><path d="M19 18v2M19 30v2M45 18v2M45 30v2"/>',
 '<path d="M32 6l8 17 18 2-13 13 3 19-16-9-16 9 3-19L6 25l18-2z"/>',
 '<ellipse cx="31" cy="34" rx="20" ry="15"/><path d="M16 24l-2-11 11 6M18 47v8M42 47v8M50 30q8-2 6 6"/><circle cx="23" cy="31" r="2"/><path d="M12 32v8M28 21h10"/>',
 '<path d="M12 46q8-6 8-20a12 12 0 0 1 24 0q0 14 8 20z"/><path d="M26 52q6 8 12 0M32 8v6"/>',
 '<path d="M18 12h28l12 14-26 30L6 26z"/><path d="M6 26h52M24 26l8 28 8-28-8-14z"/>',
 '<path d="M8 48V18l14 12L32 10l10 20 14-12v30z"/><path d="M8 40h48"/>',
 '<circle cx="19" cy="44" r="10"/><circle cx="44" cy="47" r="10"/><path d="M20 34Q28 16 46 10Q46 26 45 37M46 10q-14-4-20 4"/>',
 // 주식
 '<path d="M8 10q0 14 12 14h24q12 0 12-14M18 24q-2 32 14 32t14-32M26 46h12"/><circle cx="25" cy="34" r="2"/><circle cx="39" cy="34" r="2"/>',
 '<circle cx="15" cy="17" r="7"/><circle cx="49" cy="17" r="7"/><circle cx="32" cy="34" r="21"/><ellipse cx="32" cy="42" rx="9" ry="7"/><circle cx="24" cy="30" r="2"/><circle cx="40" cy="30" r="2"/>',
 '<path d="M8 8v48h48M14 46l12-14 10 8 18-24M44 14h11v11"/>',
 '<circle cx="32" cy="32" r="23"/><path d="M20 22l5 20 7-16 7 16 5-20M18 32h28"/>',
 '<path d="M8 20h48v32H8zM22 20v-8h20v8M8 34h48M32 30v8"/>',
 '<path d="M12 56V20h18v36M30 56V8h22v48M6 56h52M18 28h6M18 38h6M37 18h8M37 28h8M37 38h8"/>',
 '<path d="M14 12h36v42H14zM10 12h44M10 54h44M14 26h36M14 40h36"/>',
 '<path d="M32 5q14 14 12 34H20Q18 19 32 5zM20 30l-9 14 9-3M44 30l9 14-9-3M27 45l5 13 5-13"/><circle cx="32" cy="24" r="5"/>',
 // 기계
 '<circle cx="32" cy="32" r="9"/><path d="M27 6h10l2 8 7 4 8-3 5 9-6 6v5l6 6-5 9-8-3-7 4-2 8H27l-2-8-7-4-8 3-5-9 6-6v-5l-6-6 5-9 8 3 7-4z"/>',
 '<path d="M44 7a14 14 0 0 0-14 18L8 47l9 9 22-22A14 14 0 0 0 57 20l-9 7-10-10z"/>',
 '<path d="M36 5L14 36h15l-4 23 25-34H34z"/>',
 '<path d="M12 8h14v26a6 6 0 0 0 12 0V8h14v26a20 20 0 0 1-40 0zM12 20h14M38 20h14"/>',
 '<path d="M14 8h36M14 56h36M18 8l28 10-28 9 28 10-28 9 28 10"/>',
 '<path d="M22 42Q12 34 12 24a20 20 0 0 1 40 0q0 10-10 18zM24 48h16M27 55h10M26 26l6 6 6-6M32 32v10"/>',
 '<path d="M10 10h32q10 2 12 12H36v6H10zM22 28h10v30H22z"/>',
 '<path d="M8 18h42v30H8zM50 27h7v12h-7M16 33h10M21 28v10M34 33h10"/>',
];
const FULL = 'xmlns="http://www.w3.org/2000/svg"';
const icons = () => `<svg ${FULL} width="512" height="192" shape-rendering="geometricPrecision">` + I.map((p, i) =>
  `<g transform="translate(${i % 8 * 64} ${Math.floor(i / 8) * 64}) translate(4 4) scale(.875)" fill="#fff" fill-opacity=".55" stroke="#17131a" stroke-width="5" stroke-linejoin="round" stroke-linecap="round">${p}</g>`).join('') + '</svg>';

const bar = (n, c) => Array.from({ length: n }, (_, i) => { const h = 22, y = 64 - (n * 27 - 5) / 2 + i * 27; return `<rect x="16" y="${y}" width="96" height="${h}" rx="3" fill="${c}" stroke="#1a1416" stroke-width="4"/><text x="64" y="${y + 17}" font-size="18" font-weight="900" font-family="Arial" text-anchor="middle" fill="#fff6dc">BAR</text>`; }).join('');
const cherry = '<path d="M42 82Q58 34 92 22Q92 54 88 78" fill="none" stroke="#2c6b35" stroke-width="7"/><path d="M92 22q-26-12-44 8q24 8 44-8" fill="#4aa04f" stroke="#1a1416" stroke-width="4"/><circle cx="42" cy="90" r="21" fill="#d8262c" stroke="#1a1416" stroke-width="4"/><circle cx="87" cy="92" r="21" fill="#d8262c" stroke="#1a1416" stroke-width="4"/><circle cx="35" cy="83" r="5" fill="#ffb3a8"/><circle cx="80" cy="85" r="5" fill="#ffb3a8"/>';
const SY = {
  J: '<path d="M64 8l16 34 38 5-28 27 7 38-33-19-33 19 7-38L10 47l38-5z" fill="#ffc62e" stroke="#1a1416" stroke-width="5"/><circle cx="64" cy="64" r="16" fill="#d8262c" stroke="#1a1416" stroke-width="4"/>',
  7: '<path d="M22 20h84v20Q74 66 70 110H40Q44 70 76 44H40v10H22z" fill="#d8262c" stroke="#1a1416" stroke-width="6" stroke-linejoin="round"/>',
  3: bar(3, '#7b2f8f'), 2: bar(2, '#1f6e9c'), 1: bar(1, '#b3521f'), C: cherry, _: '' };
const STRIP = ['J', '_', '1', '_', '7', '_', '2', '_', 'C', '_', '1', '_', '3', '_', '2', '_', '1', '_', '7', '_', '3', '_']; // data.gd의 STRIP과 같은 차례
const strip = () => `<svg ${FULL} width="128" height="${128 * 22}"><rect width="128" height="100%" fill="#efe6cf"/>` + STRIP.map((k, i) => `<g transform="translate(0 ${i * 128})">${SY[k]}</g>`).join('') + '</svg>';
// 릴 위아래 유리에 붙는 배당 그림판
const pays = l => `<svg ${FULL} width="1024" height="128"><rect width="1024" height="128" fill="#2a0b0b"/><rect x="4" y="4" width="1016" height="120" fill="none" stroke="#e0a63a" stroke-width="5"/>` + l.map(([k, v], i) => `<g transform="translate(${14 + i * 336} 0)">${[0, 1, 2].map(n => `<g transform="translate(${n * 56} 34) scale(.46)"><rect x="4" y="0" width="118" height="128" rx="8" fill="#efe6cf"/>${SY[k]}</g>`).join('')}<text x="246" y="80" font-family="Arial" font-weight="900" font-size="48" text-anchor="middle" fill="#ffd75a">${v}</text></g>`).join('') + '</svg>';

const RING = [0, 32, 15, 19, 4, 21, 2, 25, 17, 34, 6, 27, 13, 36, 11, 30, 8, 23, 10, 5, 24, 16, 33, 1, 20, 14, 31, 9, 22, 18, 29, 7, 28, 12, 35, 3, 26];
const RED = [1, 3, 5, 7, 9, 12, 14, 16, 18, 19, 21, 23, 25, 27, 30, 32, 34, 36];
// 도는 판: 바깥 숫자 고리, 안쪽 공 칸, 가운데 나무 원뿔
const wheel = () => { let s = `<svg ${FULL} width="1024" height="1024"><circle cx="512" cy="512" r="510" fill="#d9b765"/>`;
  RING.forEach((n, i) => { const a = (i - .5) / 37 * 2 * Math.PI - Math.PI / 2, b = (i + .5) / 37 * 2 * Math.PI - Math.PI / 2, P = (r, t) => `${512 + r * Math.cos(t)} ${512 + r * Math.sin(t)}`, c = n == 0 ? ['#1f8a4a', '#176a38'] : RED.includes(n) ? ['#c3262b', '#961b20'] : ['#19161a', '#0d0b0e'];
    s += `<path d="M${P(500, a)}A500 500 0 0 1 ${P(500, b)}L${P(370, b)}A370 370 0 0 0 ${P(370, a)}Z" fill="${c[0]}" stroke="#d9b765" stroke-width="4"/><path d="M${P(362, a)}A362 362 0 0 1 ${P(362, b)}L${P(236, b)}A236 236 0 0 0 ${P(236, a)}Z" fill="${c[1]}"/><g transform="rotate(${i / 37 * 360} 512 512)"><text x="512" y="100" font-family="Arial" font-weight="900" font-size="66" textLength="${n > 9 ? 66 : 36}" lengthAdjust="spacingAndGlyphs" text-anchor="middle" fill="#fff4d6">${n}</text></g>`; });
  return s + '<circle cx="512" cy="512" r="236" fill="#d9b765"/><circle cx="512" cy="512" r="228" fill="#7a4622"/><circle cx="512" cy="512" r="170" fill="#8f5529"/>' + [0, 45, 90, 135].map(d => `<path d="M512 286V738" stroke="#5f3517" stroke-width="6" transform="rotate(${d} 512 512)"/>`).join('') + '</svg>'; };

// 복권 바탕 512x320. 글자는 게임 안에서 넣는다
const bgs = {
  cash: ['#f5c7a4', '#e58f63', '#7c2f2a', `<path d="M0 40L512 0V26L0 72Z" fill="#fff" opacity=".18"/><g transform="translate(372 4) scale(1.75)" stroke="#3a1a1c" stroke-width="2.6" stroke-linejoin="round"><ellipse cx="36" cy="38" rx="27" ry="21" fill="#f79aa6"/><path d="M18 22l-4-14 15 8z" fill="#f27f90"/><path d="M52 21l5-13-14 7z" fill="#f27f90"/><ellipse cx="35" cy="42" rx="10" ry="7" fill="#ffc3c9"/><circle cx="31" cy="42" r="1.4"/><circle cx="39" cy="42" r="1.4"/><circle cx="24" cy="32" r="2"/><circle cx="46" cy="32" r="2"/><circle cx="58" cy="52" r="10" fill="#ffd23f"/><path d="M53 48l3 8 2-6 2 6 3-8" fill="none"/></g>`],
  stock: ['#bfe0ea', '#6fb0cf', '#143a56', `<path d="M0 104L70 82 120 94 190 54 250 70 330 22 400 38 512 0V320H0Z" fill="#fff" opacity=".2"/><g transform="translate(378 6) scale(1.7)" stroke="#14202e" stroke-width="2.6" stroke-linejoin="round"><path d="M4 8q0 16 14 16h28q14 0 14-16-4 9-14 9H18Q8 17 4 8z" fill="#f4ecd6"/><path d="M14 22q-2 36 18 36t18-36z" fill="#9b5a34"/><ellipse cx="32" cy="48" rx="12" ry="9" fill="#e7b68c"/><circle cx="28" cy="48" r="1.6"/><circle cx="36" cy="48" r="1.6"/><circle cx="24" cy="33" r="2.4"/><circle cx="40" cy="33" r="2.4"/></g>`],
  mach: ['#d9cdbb', '#a89a86', '#3c2b4a', `<g fill="#fff" opacity=".2"><circle cx="60" cy="40" r="50"/><circle cx="300" cy="100" r="70"/></g><g transform="translate(380 4) scale(1.7)" stroke="#1c1624" stroke-width="2.6" stroke-linejoin="round"><path d="M32 4v8" /><circle cx="32" cy="4" r="4" fill="#ff5a4a"/><rect x="10" y="12" width="44" height="30" rx="6" fill="#8d7bb3"/><rect x="17" y="19" width="30" height="15" rx="3" fill="#1d2a35"/><circle cx="26" cy="26" r="3.4" fill="#7dffb0"/><circle cx="39" cy="26" r="3.4" fill="#7dffb0"/><path d="M16 46h32v12H16z" fill="#6f5f94"/><path d="M4 20v14M60 20v14"/></g>`] };
const bg = k => { const [a, b, c, art] = bgs[k]; return `<svg ${FULL} width="512" height="320"><defs><linearGradient id="g" x2="0" y2="1"><stop stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient></defs><rect width="512" height="320" fill="url(#g)"/>${art}<rect x="3" y="3" width="506" height="314" fill="none" stroke="${c}" stroke-width="6"/><rect x="10" y="124" width="388" height="188" rx="8" fill="#fffaf0" stroke="${c}" stroke-width="3"/><path d="M204 130V306M14 187H394M14 249H394" stroke="${c}" stroke-width="1.5" stroke-dasharray="5 4" opacity=".55"/><rect x="406" y="124" width="96" height="188" rx="8" fill="#fffaf0" stroke="${c}" stroke-width="3"/>` + Array.from({ length: 22 }, (_, i) => `<rect x="${416 + i * 3.5}" y="256" width="${[1, 2.4, 1.6, 1, 2.8][i * 7 % 5]}" height="44" fill="#1a1416"/>`).join('') + '</svg>'; };
const foil = () => { let p = ''; for (let i = -6; i < 30; i++) p += `<path d="M-10 ${i * 11}` + Array.from({ length: 9 }, (_, k) => `q25 ${(k % 2 ? 1 : -1) * (9 + (i * 5 + k * 3) % 8)} 50 ${(i + k) % 3 - 1}`).join('') + '"/>'; return `<svg ${FULL} width="380" height="180"><rect width="380" height="180" fill="#a9b0b8"/><g fill="none" stroke="#7f8a96" stroke-width="3">${p}</g></svg>`; };
const bill = (c, d, n) => `<svg ${FULL} width="96" height="48"><rect width="96" height="48" fill="${c}"/><rect x="3" y="3" width="90" height="42" fill="none" stroke="${d}" stroke-width="2"/><circle cx="48" cy="24" r="13" fill="${d}" opacity=".45"/><text x="48" y="31" font-family="Arial" font-weight="900" font-size="19" text-anchor="middle" fill="#fffbe8" stroke="${d}" stroke-width=".8">${n}</text></svg>`;

(async () => {
  const b = await chromium.launch(), pg = await b.newPage();
  const shot = async (svg, w, h, f) => { await pg.setViewportSize({ width: w, height: h }); await pg.setContent(`<style>*{margin:0}svg{display:block}</style>${svg}`); await pg.screenshot({ path: out(f), omitBackground: true }); };
  await shot(icons(), 512, 192, 'icons.png');
  await shot(strip(), 128, 2816, 'strip.png');
  await shot(pays([['J', '2000'], ['7', '150'], ['3', '80']]), 1024, 128, 'pays_top.png');
  await shot(pays([['2', '40'], ['1', '30'], ['C', '20']]), 1024, 128, 'pays_low.png');
  await shot(wheel(), 1024, 1024, 'wheel.png');
  for (const k in bgs) await shot(bg(k), 512, 320, `ticket_${k}.png`);
  await shot(foil(), 380, 180, 'foil.png');
  await shot(bill('#5f9c6a', '#24563a', 10), 96, 48, 'bill10.png');
  await shot(bill('#c98d55', '#6d3f1a', 100), 96, 48, 'bill100.png');
  await shot(bill('#6b8fc4', '#24406d', '1천'), 96, 48, 'bill1000.png');
  await b.close();
})();
