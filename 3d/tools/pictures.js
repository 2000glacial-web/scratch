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
 // 슬롯
 '<path d="M8 14h40v38H8zM8 24h40M8 42h40M21 24v18M35 24v18M48 34h8V16"/><circle cx="56" cy="13" r="5"/>',
 '<path d="M14 10h38v10Q36 36 34 56H18Q20 38 36 22H14z"/>',
 '<path d="M20 40Q28 16 48 8Q46 26 44 38"/><circle cx="19" cy="46" r="11"/><circle cx="44" cy="46" r="11"/>',
 '<path d="M10 46q8-6 8-20a14 14 0 0 1 28 0q0 14 8 20z"/><circle cx="32" cy="52" r="5"/><path d="M32 12V6"/>',
 '<path d="M6 16h16v32H6zM24 16h16v32H24zM42 16h16v32H42zM2 32h60"/>',
 '<path d="M22 54V26M42 54V26M14 54h36M22 26L32 8l10 18z"/><circle cx="32" cy="36" r="6"/>',
 '<path d="M16 22Q8 12 14 4q4 10 12 12M48 22Q56 12 50 4q-4 10-12 12M14 26q18-14 36 0q2 18-18 32Q12 44 14 26zM22 30l7 4M42 30l-7 4M24 44h16"/>',
 '<path d="M32 4l7 17 19-3-12 15 12 15-19-3-7 17-7-17-19 3 12-15L6 18l19 3z"/>',
 // 푸셔
 '<path d="M12 44v8q20 10 40 0v-8M12 34v10q20 10 40 0V34M12 24v10q20 10 40 0V24"/><ellipse cx="32" cy="22" rx="20" ry="8"/>',
 '<path d="M6 40h52v16H6zM12 40V26h40v14M20 26V12M44 26V12M14 12h36"/>',
 '<path d="M20 8h24l12 14-24 34L8 22zM8 22h48M22 22l10 34 10-34"/>',
 '<circle cx="32" cy="32" r="24"/><path d="M8 32h48M26 32a6 6 0 0 0 12 0"/>',
 '<circle cx="32" cy="16" r="11"/><path d="M32 32v18M24 43l8 9 8-9M10 58h44"/>',
 '<path d="M10 8v26l10 12v12h24V46l10-12V8M10 22h44"/>',
 '<ellipse cx="18" cy="48" rx="12" ry="7"/><ellipse cx="46" cy="48" rx="12" ry="7"/><ellipse cx="32" cy="32" rx="12" ry="7"/><ellipse cx="32" cy="14" rx="12" ry="7"/>',
 '<path d="M24 14h16l-4 8q18 10 16 26-2 10-20 10t-20-10Q10 32 28 22zM32 32v16M26 36h10M26 44h12"/>',
 // 주식 (여섯 개, 두 칸은 비움)
 '<path d="M8 8v48h48M14 44l12-12 10 8 18-24M54 28V16H42"/>',
 '<path d="M12 18h40v34H12zM24 18v-8h16v8M12 34h40M28 30h8v8h-8z"/>',
 '<path d="M10 56V34h10v22zM27 56V22h10v34zM44 56V10h10v46z"/>',
 '<path d="M16 54V20l16-12 16 12v34zM26 54V40h12v14M24 26h4M36 26h4"/>',
 '<path d="M10 12h44v30H10zM26 42l-4 12h20l-4-12M18 32l8-8 6 5 12-11"/>',
 '<path d="M20 8h24v14H20zM32 22v34M22 32h20M14 56h36"/>',
 '', '',
 // 룰렛 (여섯 개, 두 칸은 비움)
 '<circle cx="32" cy="32" r="25"/><circle cx="32" cy="32" r="10"/><path d="M32 7v15M32 42v15M7 32h15M42 32h15"/>',
 '<circle cx="32" cy="32" r="17"/><path d="M22 26q4-8 12-8"/>',
 '<path d="M32 6l22 26-22 26L10 32z"/>',
 '<path d="M32 56Q4 34 10 20q8-12 22 2 14-14 22-2 6 14-22 36z"/>',
 '<path d="M32 8Q10 28 10 38q2 12 18 6l-4 12h16l-4-12q16 6 18-6Q54 28 32 8z"/>',
 '<path d="M12 12h40v40H12zM22 22v2M42 22v2M32 32v1M22 42v2M42 42v2"/>',
 '', '',
 // 구슬 (여섯 개, 두 칸은 비움)
 '<circle cx="32" cy="32" r="22"/><path d="M20 26q4-10 14-10M32 32v1"/>',
 '<path d="M32 10v2M20 26v2M44 26v2M10 44v2M32 44v2M54 44v2"/>',
 '<path d="M8 20h12v36H8zM26 20h12v36H26zM44 20h12v36H44z"/>',
 '<path d="M10 10h44L38 32v22H26V32z"/>',
 '<circle cx="22" cy="22" r="12"/><circle cx="42" cy="42" r="12"/><path d="M44 12l-6 8M20 52l6-8"/>',
 '<path d="M32 6v38M18 32l14 16 14-16M8 58h48"/>',
 '', '',
];
const FULL = 'xmlns="http://www.w3.org/2000/svg"';
const icons = () => `<svg ${FULL} width="512" height="384" shape-rendering="geometricPrecision">` + I.map((p, i) =>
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
  count: ['#bfe0a0', '#5fa35a', '#1f4a2a', `<g fill="#fff" opacity=".22">${[[60, 20], [150, 60], [250, 18], [330, 66], [210, 100]].map(([x, y]) => `<path d="M0-14l4 9 10 1-7 7 2 10-9-5-9 5 2-10-7-7 10-1z" transform="translate(${x} ${y})"/>`).join('')}</g><g stroke="#1f3a20" stroke-width="4" stroke-linejoin="round" fill="#ffd23f">${[[412, 40, 1.9], [468, 58, 1.5], [424, 92, 1.25]].map(([x, y, k]) => `<path d="M0-14l4 9 10 1-7 7 2 10-9-5-9 5 2-10-7-7 10-1z" transform="translate(${x} ${y}) scale(${k})" stroke-width="${3 / k}"/>`).join('')}</g>`],
  lucky: ['#a9cdf0', '#4a78c0', '#15284f', `<g fill="#fff" opacity=".14">${[0, 1, 2, 3, 4, 5].map(i => `<circle cx="${40 + i * 64}" cy="${i % 2 ? 84 : 34}" r="26"/>`).join('')}</g><g stroke="#15284f" stroke-width="4" font-family="Arial" font-weight="900" text-anchor="middle">${[[414, 44, 30, '#ffd23f', 7], [466, 76, 28, '#f26d5b', 21], [420, 96, 20, '#fff6dc', 3]].map(([x, y, q, f, n]) => `<circle cx="${x}" cy="${y}" r="${q}" fill="${f}"/><text x="${x}" y="${y + q * .33}" font-size="${q * .95}" fill="#15284f" stroke="none">${n}</text>`).join('')}</g>`],
  dodge: ['#f0c0a8', '#c8503c', '#4a120e', `<path d="M0 118L70 0H110L40 118zM140 118L210 0H250L180 118zM280 118L350 0H390L320 118z" fill="#fff" opacity=".12"/><g stroke="#3a0d0a" stroke-width="4"><rect x="380" y="14" width="50" height="44" rx="6" fill="#cfe8b8"/><rect x="438" y="14" width="50" height="44" rx="6" fill="#cfe8b8"/><rect x="380" y="66" width="50" height="44" rx="6" fill="#cfe8b8"/><rect x="438" y="66" width="50" height="44" rx="6" fill="#e8695a"/></g><g fill="none" stroke-width="6" stroke-linecap="round"><g stroke="#2f7a3a"><circle cx="405" cy="36" r="12"/><circle cx="463" cy="36" r="12"/><circle cx="405" cy="88" r="12"/></g><path d="M452 77l22 22M474 77l-22 22" stroke="#3a0d0a"/></g>`],
  jack: ['#d9b8f0', '#6a3fa0', '#24104a', `<g fill="#fff" opacity=".14">${[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11].map(i => `<path d="M434 64L1200 6V116z" transform="rotate(${i * 30} 434 64)"/>`).join('')}</g><g transform="translate(434 64)" stroke="#24104a" stroke-width="4" stroke-linejoin="round"><path d="M-50-14L-26-44H26L50-14L0 48z" fill="#8fe0ff"/><path d="M-50-14H50M-26-44L-16-14L0 48L16-14L26-44M-16-14L0-44L16-14" fill="none"/></g>`],
  slot: ['#f0b05a', '#c03a2c', '#5a1420', `<g fill="#fff" opacity=".13">${[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11].map(i => `<path d="M430 70L1200 0V110z" transform="rotate(${i * 30} 430 70)"/>`).join('')}</g><g transform="translate(376 6) scale(1.72)" stroke="#2a0c12" stroke-width="2.6" stroke-linejoin="round"><path d="M52 40h7V18" fill="none"/><circle cx="59" cy="14" r="5" fill="#ffd23f"/><path d="M6 10q22-14 44 0v50H6z" fill="#b8202a"/><rect x="11" y="20" width="34" height="22" fill="#fff6dc"/><path d="M22 20v22M34 20v22" /><g fill="#d8262c" stroke-width="1.6"><path d="M13.500 26h6v3l-3 8h-2l2-8h-3zM25 26h6v3l-3 8h-2l2-8h-3zM36.500 26h6v3l-3 8h-2l2-8h-3z"/></g><rect x="14" y="48" width="28" height="7" fill="#5a1420"/><circle cx="28" cy="51" r="2.500" fill="#ffd23f"/></g>`],
  push: ['#a9cfd8', '#4a7fa0', '#12344a', `<g fill="#fff" opacity=".16"><path d="M0 60H512V74H0zM0 92H512V100H0z"/></g><g transform="translate(372 6) scale(1.72)" stroke="#0e2430" stroke-width="2.6" stroke-linejoin="round"><path d="M8 34h54v10H8z" fill="#8a949c"/><path d="M4 44h62v16H4z" fill="#2c4a5c"/><g fill="#ffc23a"><ellipse cx="20" cy="31" rx="9" ry="4.500"/><ellipse cx="38" cy="31" rx="9" ry="4.500"/><ellipse cx="29" cy="25" rx="9" ry="4.500"/><ellipse cx="54" cy="31" rx="7" ry="4"/><circle cx="46" cy="10" r="7.500"/><ellipse cx="14" cy="53" rx="8" ry="4"/><ellipse cx="50" cy="54" rx="9" ry="4"/></g><path d="M46 6v8" stroke-width="2"/></g>`],
  wheel: ['#ecc48a', '#a8552a', '#4a1a10', `<g fill="#fff" opacity=".12">${[0, 1, 2, 3, 4, 5, 6, 7, 8].map(i => `<path d="M430 66L1200 0V130z" transform="rotate(${i * 40} 430 66)"/>`).join('')}</g><g transform="translate(438 64)" stroke="#2a0f0a" stroke-width="3">${[0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11].map(i => `<path d="M0 0L-13.500 -50A52 52 0 0 1 13.500 -50Z" transform="rotate(${i * 30})" fill="${i == 0 ? '#1f8a4a' : i % 2 ? '#c3262b' : '#19161a'}"/>`).join('')}<circle r="24" fill="#d9b765"/><circle r="10" fill="#7a4622"/><circle cx="26" cy="-28" r="7" fill="#fff6dc"/></g>`],
  plinko: ['#c4b5dc', '#6a55a0', '#241848', `<g fill="#fff" opacity=".18">${Array.from({ length: 40 }, (_, i) => `<circle cx="${20 + i % 10 * 36 + (Math.floor(i / 10) % 2) * 18}" cy="${16 + Math.floor(i / 10) * 30}" r="5"/>`).join('')}</g><g transform="translate(372 6) scale(1.72)" stroke="#170e30" stroke-width="2.6" stroke-linejoin="round"><path d="M6 6h60v52H6z" fill="#3a2c66"/><g fill="#e8e2f4" stroke-width="1.4">${[[36, 18], [26, 28], [46, 28], [17, 38], [36, 38], [55, 38]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="3"/>`).join('')}</g><path d="M6 46h15v12H6zM51 46h15v12H51z" fill="#ff8a3a"/><path d="M21 46h30v12H21z" fill="#5a86c0"/><circle cx="29" cy="14" r="6.500" fill="#ffd23f"/></g>`] };
const bg = k => { const [a, b, c, art] = bgs[k]; return `<svg ${FULL} width="512" height="320"><defs><linearGradient id="g" x2="0" y2="1"><stop stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient></defs><rect width="512" height="320" fill="url(#g)"/>${art}<rect x="3" y="3" width="506" height="314" fill="none" stroke="${c}" stroke-width="6"/><rect x="10" y="124" width="388" height="188" rx="8" fill="#fffaf0" stroke="${c}" stroke-width="3"/><rect x="406" y="124" width="96" height="188" rx="8" fill="#fffaf0" stroke="${c}" stroke-width="3"/>` + '</svg>'; };
// 은박: 종류마다 칸이 보이게. 자리는 scripts/cards.gd와 같다
const foil = k => { let p = ''; for (let i = -6; i < 30; i++) p += `<path d="M-10 ${i * 11}` + Array.from({ length: 9 }, (_, k) => `q25 ${(k % 2 ? 1 : -1) * (9 + (i * 5 + k * 3) % 8)} 50 ${(i + k) % 3 - 1}`).join('') + '"/>';
  const q = (x, y, t, n, c = '#5d6874') => `<text x="${x}" y="${y}" font-family="G" font-size="${n}" text-anchor="middle" fill="${c}">${t}</text>`, L = d => `<path d="${d}" stroke="#7c8792" stroke-width="2" fill="none"/>`, X3 = [0, 126, 254, 380];
  const over = { cash: () => '', count: () => L('M95 0V180M190 0V180M285 0V180M0 60H380M0 120H380') + Array.from({ length: 12 }, (_, i) => q(47 + i % 4 * 95, 40 + Math.floor(i / 4) * 60, '?', 30)).join(''),
    lucky: () => `<rect width="380" height="60" fill="#d8b04a"/>` + q(95, 40, '행운 숫자', 26, '#6b4a0c') + q(285, 40, '행운 숫자', 26, '#6b4a0c') + L('M190 0V60M0 60H380M126 60V180M254 60V180M0 120H380') + [0, 1, 2, 3, 4, 5].map(i => q((X3[i % 3] + X3[i % 3 + 1]) / 2, 100 + Math.floor(i / 3) * 60, '내 숫자', 20)).join(''),
    dodge: () => Array.from({ length: 9 }, (_, i) => { const x = [6, 132, 260][i % 3], y = 6 + Math.floor(i / 3) * 60; return `<rect x="${x + 2}" y="${y + 2}" width="110" height="44" rx="5" fill="#c3cad2" stroke="#66717d" stroke-width="3"/>` + q(x + 57, y + 34, '?', 28); }).join(''),
    jack: () => L('M126 0V180M254 0V180') + [63, 190, 317].map(x => q(x, 122, '?', 90)).join('') }[k]();
  return `<svg ${FULL} width="484" height="180"><rect width="380" height="180" fill="#a9b0b8"/><svg width="380" height="180"><g fill="none" stroke="#7f8a96" stroke-width="3">${k == 'cash' ? p : `<g opacity=".35">${p}</g>`}</g></svg>${over}<rect x="380" width="104" height="180" fill="#c99a3a"/><path d="M396 0l88 88M396 44l88 88M396 88l88 88M396 132l48 48M440 0l44 44" stroke="#dcb35a" stroke-width="9"/><path d="M440 28l30 36h-17v34h-26V64h-17z" fill="#7a4a12"/><text x="440" y="146" font-family="G" font-size="32" text-anchor="middle" fill="#5a3208">강화</text></svg>`; };
const bill = (c, d, n) => `<svg ${FULL} width="96" height="48"><rect width="96" height="48" fill="${c}"/><rect x="3" y="3" width="90" height="42" fill="none" stroke="${d}" stroke-width="2"/><circle cx="48" cy="24" r="13" fill="${d}" opacity=".45"/><text x="48" y="31" font-family="Arial" font-weight="900" font-size="19" text-anchor="middle" fill="#fffbe8" stroke="${d}" stroke-width=".8">${n}</text></svg>`;

(async () => {
  const b = await chromium.launch(), pg = await b.newPage();
  const shot = async (svg, w, h, f) => { await pg.setViewportSize({ width: w, height: h }); await pg.setContent(`<style>*{margin:0}svg{display:block}</style>${svg}`); await pg.screenshot({ path: out(f), omitBackground: true }); };
  await shot(icons(), 512, 384, 'icons.png');
  await shot(symbols(), 280, 40, 'symbols.png');
  const G = `<style>@font-face{font-family:G;src:url(data:font/ttf;base64,${require('fs').readFileSync(path.join(__dirname, '../fonts/Galmuri11.ttf')).toString('base64')})}</style>`;
  await shot(G + snacks(), 384, 64, 'snacks.png');
  await shot(G + ad(), 128, 176, 'ad.png');
  await shot(wheel(), 1024, 1024, 'wheel.png');
  for (const k in bgs) await shot(bg(k), 512, 320, `ticket_${k}.png`);
  for (const k of ['cash', 'count', 'lucky', 'dodge', 'jack']) await shot(G + foil(k), 484, 180, `foil_${k}.png`);
  await shot(bill('#5f9c6a', '#24563a', 100), 96, 48, 'bill100.png');
  await shot(bill('#6b8fc4', '#24406d', '1천'), 96, 48, 'bill1000.png');
  await b.close();
})();
