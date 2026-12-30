// 복권 그림, 룰렛 판, 슬롯 그림, 빚쟁이, 지폐를 만든다. 실행: node tools/pictures.js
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

// 슬롯 그림 7개: 별, 7, 돼지, 클로버, 종, 체리, 만능(도깨비). 작게 그려서 도트로 키운다
const ST = 'stroke="#241a22" stroke-width="6" stroke-linejoin="round" stroke-linecap="round"';
const SY = [
  `<path d="M64 10l16 34 38 5-28 27 7 38-33-19-33 19 7-38L10 49l38-5z" fill="#ffc62e" ${ST}/><path d="M64 26l9 22 20 4" fill="none" stroke="#fff3b0" stroke-width="6"/>`,
  `<path d="M22 18h84v22Q74 66 70 112H38Q44 72 74 44H40v12H22z" fill="#d8262c" ${ST}/><path d="M30 26h66" stroke="#ff8a7a" stroke-width="6"/>`,
  `<path d="M30 34l-6-22 24 12M98 34l6-22-24 12" fill="#e8788c" ${ST}/><ellipse cx="64" cy="66" rx="48" ry="42" fill="#f79aa6" ${ST}/><ellipse cx="64" cy="78" rx="20" ry="14" fill="#ffc9cf" ${ST}/><circle cx="57" cy="78" r="4" fill="#241a22"/><circle cx="71" cy="78" r="4" fill="#241a22"/><circle cx="42" cy="56" r="6" fill="#241a22"/><circle cx="86" cy="56" r="6" fill="#241a22"/>`,
  `<path d="M66 66q4 30 22 46" fill="none" stroke="#2c6b35" stroke-width="10"/>` + [0, 90, 180, 270].map(d => `<path d="M64 62C40 44 34 18 50 14Q60 12 64 26Q68 12 78 14C94 18 88 44 64 62Z" fill="#4cb356" ${ST} transform="rotate(${d + 45} 64 62)"/>`).join('') + '<circle cx="64" cy="62" r="6" fill="#d8f5a8"/>',
  `<path d="M20 92Q36 80 36 50a28 28 0 0 1 56 0Q92 80 108 92z" fill="#f0a52c" ${ST}/><path d="M48 46q2-14 14-16" fill="none" stroke="#fff0b8" stroke-width="7"/><circle cx="64" cy="102" r="11" fill="#c9701c" ${ST}/><path d="M64 22V12" ${ST}/>`,
  `<path d="M42 82Q58 34 92 22Q92 54 88 78" fill="none" stroke="#2c6b35" stroke-width="8"/><path d="M92 20q-28-12-46 10q26 8 46-10" fill="#4aa04f" ${ST}/><circle cx="40" cy="90" r="23" fill="#d8262c" ${ST}/><circle cx="88" cy="92" r="23" fill="#d8262c" ${ST}/><path d="M30 84q2-6 8-8M78 86q2-6 8-8" fill="none" stroke="#ffb3a8" stroke-width="6"/>`,
  `<rect x="4" y="4" width="120" height="120" rx="16" fill="#e9b23c" ${ST}/><path d="M40 48Q24 34 30 6Q38 26 56 36zM88 48Q104 34 98 6Q90 26 72 36z" fill="#f3e6c4" ${ST}/><path d="M22 58L16 40 32 46zM106 58L112 40 96 46z" fill="#7a1016" ${ST}/><path d="M64 30Q100 30 102 62Q102 84 84 96L64 122L44 96Q26 84 26 62Q28 30 64 30z" fill="#d3201c" ${ST}/><path d="M30 46l28 14M98 46L70 60" stroke="#1c1519" stroke-width="9"/><path d="M34 60l24 8q-4 10-14 8t-10-16zM94 60l-24 8q4 10 14 8t10-16z" fill="#1c0a0c"/><circle cx="46" cy="69" r="4" fill="#ffb52e"/><circle cx="82" cy="69" r="4" fill="#ffb52e"/><path d="M58 82l6-12 6 12z" fill="#8c0f12"/><path d="M40 86q24 8 48 0q-2 16-24 16T40 86z" fill="#2a0508" stroke="#241a22" stroke-width="4"/><path d="M47 89h34v5H47z" fill="#fff6dc"/><path d="M43 98l3-16 6 14zM85 98l-3-16-6 14z" fill="#fff6dc"/>`,
];
const symbols = () => `<svg ${FULL} width="280" height="40">` + SY.map((g, i) => `<g transform="translate(${i * 40 + 2} 2) scale(.28)">${g}</g>`).join('') + '</svg>';

// 상점 과자 8칸(48x64씩), 벽 광고. 모두 지어낸 물건이다
const PK = [['뻥튀기', '#e6cf96', '#b03a2a'], ['감자칩', '#e0ae2a', '#7a2d12'], ['새우맛', '#d9534a', '#fff3d0'], ['매운맛', '#a8231c', '#ffd75e'], ['쫀드기', '#e5823a', '#fff6dc'], ['사탕', '#d978a6', '#fff6dc'], ['김과자', '#2a6b48', '#f4e3a4'], ['초코', '#5b3320', '#f7d9a8']];
const snacks = () => `<svg ${FULL} width="384" height="64">` + PK.map(([n, a, b], i) => `<g transform="translate(${i * 48} 0)"><rect width="48" height="64" fill="${a}"/><path d="M0 0H48V5H0zM0 59H48V64H0z" fill="#fff" opacity=".35"/><path d="M0 34Q24 22 48 34V59H0z" fill="${b}" opacity=".28"/><text x="24" y="24" font-family="G" font-size="${n.length > 2 ? 15 : 20}" text-anchor="middle" fill="${b}">${n}</text>${i % 2 ? `<ellipse cx="17" cy="46" rx="9" ry="6" fill="${b}"/><ellipse cx="31" cy="44" rx="9" ry="6" fill="${b}" opacity=".75"/>` : `<circle cx="24" cy="45" r="10" fill="${b}"/><circle cx="24" cy="45" r="4" fill="${a}"/>`}</g>`).join('') + '</svg>';
const ad = () => `<svg ${FULL} width="128" height="176"><rect width="128" height="176" fill="#c9b98e"/><rect x="5" y="5" width="118" height="166" fill="#a8493a"/><circle cx="64" cy="88" r="46" fill="#d9b06a"/><g transform="rotate(-28 64 88)"><rect x="60" y="112" width="8" height="38" fill="#e6d3a4"/><rect x="46" y="44" width="36" height="76" rx="18" fill="#8c3d1c"/><path d="M50 58q14 10 28-2M50 74q14 10 28-2M50 90q14 10 28-2M50 106q14 8 28-2" fill="none" stroke="#f0c93a" stroke-width="5"/></g><text x="64" y="30" font-family="G" font-size="24" text-anchor="middle" fill="#fff0c8">뜨끈한 핫바</text><text x="64" y="164" font-family="G" font-size="16" text-anchor="middle" fill="#fff0c8">어제 데웠어요</text><path d="M96 5l27 30V5zM5 150l18 21H5z" fill="#5a5040" opacity=".6"/></svg>`;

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

// 빚쟁이: 납작한 그림 6장 (160x200씩). 기다림, 두드림 둘, 투덜, 화남, 기쁨
// 얼굴은 중절모 그늘에 가려 안 보인다. 그래서 자세와 손짓, 담뱃불로 기분을 나타낸다
const guest = () => {
  const O = 'stroke="#08070b" stroke-width="3.5" stroke-linejoin="round" stroke-linecap="round"', SK = '#8a5f49', SU = '#1b1d29', SL = '#2a2d3d', RIM = '#6f8f8b', NO = 'fill="none" stroke-linejoin="round" stroke-linecap="round"';
  const fist = (x, y, k = 1, r = 0) => `<g transform="translate(${x} ${y}) rotate(${r}) scale(${k})"><path d="M-14 -10Q-14 -17 -7 -16Q-1 -20 5 -16Q14 -17 14 -8L13 8Q10 15 -2 14Q-14 14 -14 4Z" fill="${SK}" ${O}/><path d="M4 -14Q12 -15 12 -7L11 7Q9 12 2 12Q8 0 4 -14Z" fill="#573a33"/><path d="M-6 -15V-4M1 -17V-4M8 -15V-4M-13 2Q-4 -2 4 3" fill="none" stroke="#08070b" stroke-width="2.4"/><rect x="-6" y="-9" width="7" height="5" fill="#d9a92c"/></g>`;
  const cuff = (x, y, r) => `<rect x="${x - 10}" y="${y - 5}" width="20" height="10" fill="#8f8a7c" ${O} transform="rotate(${r} ${x} ${y})"/>`;
  const sleeve = d => `<path d="${d}" stroke="#08070b" stroke-width="33" ${NO}/><path d="${d}" stroke="${SL}" stroke-width="26" ${NO}/><path d="${d}" stroke="${SU}" stroke-width="22" ${NO} transform="translate(2 2)"/>`;
  // 긴 외투와 세운 깃
  const body = `<path d="M8 200L14 128Q20 104 54 96L106 96Q140 104 146 128L152 200Z" fill="${SU}" ${O}/><path d="M16 128Q22 108 52 100" stroke="${RIM}" stroke-width="3" ${NO}/><path d="M60 100L80 200 100 100Z" fill="#0c0b11"/><path d="M66 104L80 172 94 104Z" fill="#4d1218"/><path d="M65 104Q80 138 95 104" stroke="#8d6a1c" stroke-width="4" ${NO} stroke-dasharray="4 2"/><path d="M71 119l5 4M84 121l4-3" stroke="#f0c650" stroke-width="2.5"/><path d="M56 96L38 118 52 126 46 134 78 196 72 140ZM104 96L122 118 108 126 114 134 82 196 88 140Z" fill="${SL}" ${O}/><path d="M50 74L42 104 70 118 62 84ZM110 74L118 104 90 118 98 84Z" fill="${SL}" ${O}/><path d="M50 76L43 103" stroke="${RIM}" stroke-width="3" ${NO}/>`;
  // 모자 그늘에 묻힌 얼굴: 턱선만 희미하게
  const head = (tilt = 0, dy = 0, more = '', hat = true) => `<g transform="translate(0 ${dy}) rotate(${tilt} 80 90)"><path d="M54 44H106L105 74Q102 90 90 97H70Q58 90 55 74Z" fill="#07060a" ${O}/><path d="M58 78Q61 88 71 94" stroke="#2e2527" stroke-width="3" ${NO}/>${more}${hat ? HAT : ''}</g>`;
  const HAT = `<path d="M50 46Q50 12 62 9Q72 6 80 13Q90 5 100 10Q110 15 110 46Z" fill="#20222f" ${O}/><path d="M54 42Q54 18 63 13" stroke="${RIM}" stroke-width="3" ${NO}/><path d="M80 14Q79 24 83 30" stroke="#0b0a10" stroke-width="3" ${NO}/><path d="M50 37Q80 45 110 37V47Q80 55 50 47Z" fill="#5a141b" ${O}/><path d="M20 52Q48 40 80 47Q112 40 140 52Q124 66 80 65Q36 66 20 52Z" fill="#171924" ${O}/><path d="M24 51Q46 43 70 47" stroke="${RIM}" stroke-width="2.6" ${NO}/>`;
  const smoke = '<path d="M112 80Q120 72 113 64Q124 52 118 40" stroke="#8fa3a0" stroke-width="2.6" fill="none" opacity=".75"/>';
  const cig = (big = 0) => `<path d="M92 83l14 3" stroke="#a39c8a" stroke-width="4"/>${big ? '<circle cx="108" cy="86" r="9" fill="#a3200f"/>' : ''}<circle cx="108" cy="86" r="${big ? 5.5 : 3.4}" fill="#ff7a2a"/>${big ? '<path d="M96 76l-7-3" stroke="#7a1c10" stroke-width="3"/>' : ''}`;
  const low = sleeve('M136 134L142 182'), lowL = sleeve('M24 134L18 182');
  const money = `<g transform="translate(34 132) rotate(-8)">${[-24, -8, 8, 24].map(a => `<g transform="rotate(${a} 0 26)"><rect x="-13" y="-30" width="26" height="46" fill="#4f7d5a" ${O}/><circle cy="-10" r="7" fill="#23503a"/></g>`).join('')}</g>`;
  const fr = [
    lowL + body + low + head(0, 0, cig()) + smoke,
    body + low + sleeve('M26 134L12 160 22 114') + cuff(23, 102, 10) + head(2, 0, cig()) + fist(23, 86, 1.05, 6) + smoke,
    body + low + sleeve('M26 134L14 164 32 122') + cuff(33, 110, 14) + head(5, 3, cig()) + fist(35, 94, 1.5, 14) + '<path d="M8 76L1 68M18 66L14 54M56 72L64 66" stroke="#c9c2a4" stroke-width="4"/>',
    // 팔짱을 끼고 고개를 돌린다
    body + sleeve('M22 136L20 146 88 132') + sleeve('M138 136L138 146 66 146') + cuff(60, 146, 4) + fist(46, 145, .95, -80) + head(-11, 5, cig()) + '<path d="M126 34q8-2 8 6M130 24q14-2 14 14" stroke="#8fa3a0" stroke-width="3" fill="none"/>',
    // 앞으로 몸을 숙이고 손가락질한다. 담뱃불이 확 타오른다
    lowL + body + `<path d="M16 128Q22 108 52 100M50 76L43 103" stroke="#a3261b" stroke-width="3.4" ${NO}/>` + head(7, 9, cig(1)) + sleeve('M136 134L146 168 116 148') + cuff(104, 143, 25) + `<g transform="translate(84 136) rotate(8) scale(1.25)"><path d="M14 -13L-4 -13 -28 -9Q-34 -5 -28 -1L-8 -1 -10 13Q2 18 14 12Z" fill="${SK}" ${O}/><path d="M-8 -1H2M-9 6H2" stroke="#08070b" stroke-width="2.4"/></g>` + '<path d="M138 30l8-8M144 42l11-2M130 20l2-12" stroke="#c9382c" stroke-width="4.5"/>',
    // 모자를 살짝 들어 인사하고 돈을 부채처럼 편다. 그늘 속에서 금니만 반짝인다
    body + head(-5, 0, '<path d="M66 82Q80 90 94 79" stroke="#5b5446" stroke-width="4" fill="none"/><path d="M84 83h6v6h-6z" fill="#ffcf3a"/><path d="M91 72l2-7 2 7 7 2-7 2-2 7-2-7-7-2z" fill="#fff2b8"/>', false) + `<g transform="translate(4 -4) rotate(7 80 60)">${HAT}</g>` + sleeve('M26 134L14 176 30 164') + money + fist(34, 156, 1, 20) + sleeve('M136 134L150 112 140 74') + cuff(139, 66, -8) + fist(134, 50, .95, -30)];
  return `<svg ${FULL} width="960" height="200" shape-rendering="crispEdges"><filter id="o" x="-10%" y="-10%" width="120%" height="120%"><feMorphology in="SourceAlpha" operator="dilate" radius="1"/><feComponentTransfer result="d"><feFuncA type="discrete" tableValues="0 1"/></feComponentTransfer><feFlood flood-color="#4c625f"/><feComposite in2="d" operator="in"/><feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter>` + fr.map((f, i) => `<svg x="${i * 160}" width="160" height="200" viewBox="0 0 160 200"><g filter="url(#o)">${f}</g></svg>`).join('') + '</svg>'; };

(async () => {
  const b = await chromium.launch(), pg = await b.newPage();
  const shot = async (svg, w, h, f) => { await pg.setViewportSize({ width: w, height: h }); await pg.setContent(`<style>*{margin:0}svg{display:block}</style>${svg}`); await pg.screenshot({ path: out(f), omitBackground: true }); };
  await shot(icons(), 512, 192, 'icons.png');
  await shot(symbols(), 280, 40, 'symbols.png');
  const G = `<style>@font-face{font-family:G;src:url(data:font/ttf;base64,${require('fs').readFileSync(path.join(__dirname, '../fonts/Galmuri11.ttf')).toString('base64')})}</style>`;
  await shot(G + snacks(), 384, 64, 'snacks.png');
  await shot(G + ad(), 128, 176, 'ad.png');
  await shot(guest(), 960, 200, 'guest.png');
  await shot(wheel(), 1024, 1024, 'wheel.png');
  for (const k in bgs) await shot(bg(k), 512, 320, `ticket_${k}.png`);
  await shot(foil(), 380, 180, 'foil.png');
  await shot(bill('#5f9c6a', '#24563a', 10), 96, 48, 'bill10.png');
  await shot(bill('#c98d55', '#6d3f1a', 100), 96, 48, 'bill100.png');
  await shot(bill('#6b8fc4', '#24406d', '1천'), 96, 48, 'bill1000.png');
  await b.close();
})();
