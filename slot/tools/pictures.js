// 릴 그림 여섯 개와 아이콘: node slot/tools/pictures.js <art 폴더> <icon.png>
const { chromium } = require('playwright');
const g = {
  cherry: `<path d="M118 118C124 74 150 46 196 40M170 128C168 92 176 62 196 40" fill="none" stroke="#3d7a2a" stroke-width="11" stroke-linecap="round"/><path d="M196 40q-52-26-82 8q46 22 82-8z" fill="#59a83a"/><circle cx="92" cy="164" r="48" fill="#a90f22"/><circle cx="88" cy="159" r="42" fill="#e0233a"/><circle cx="174" cy="176" r="48" fill="#a90f22"/><circle cx="170" cy="171" r="42" fill="#e0233a"/><ellipse cx="74" cy="142" rx="13" ry="9" fill="#ffb3b8" transform="rotate(-35 74 142)"/><ellipse cx="156" cy="154" rx="13" ry="9" fill="#ffb3b8" transform="rotate(-35 156 154)"/>`,
  lemon: `<g transform="rotate(-28 128 132)"><path d="M26 132q16-10 24-26c22-44 132-46 156 0q8 16 24 26q-16 10-24 26c-24 46-134 44-156 0q-8-16-24-26z" fill="#d99a06"/><path d="M34 128q14-8 22-24c22-38 122-40 144 0q8 16 22 24q-14 8-22 20c-24 38-120 38-144 0q-8-12-22-20z" fill="#ffd32b"/><path d="M74 102q24-18 60-18" stroke="#fff3a8" stroke-width="13" fill="none" stroke-linecap="round"/></g><path d="M188 62q10-36 46-34q-4 34-46 34z" fill="#59a83a"/>`,
  bell: `<circle cx="128" cy="206" r="21" fill="#8a4b08"/><path d="M128 34c56 0 62 50 64 92c2 34 14 44 28 60q4 14-10 14H46q-14 0-10-14c14-16 26-26 28-60c2-42 8-92 64-92z" fill="#c97a0a"/><path d="M124 42c46 0 54 42 56 86c2 30 10 42 18 52H50c12-14 20-24 22-52c2-46 12-86 52-86z" fill="#ffb81f"/><path d="M92 120c0-32 8-54 28-60" stroke="#ffe9a6" stroke-width="13" fill="none" stroke-linecap="round"/><rect x="36" y="178" width="184" height="18" rx="9" fill="#a85e08"/><circle cx="128" cy="32" r="13" fill="#c97a0a"/>`,
  gem: `<path d="M70 50H186L236 108L128 222L20 108z" fill="#0d5fb5"/><path d="M76 58H180L224 108H32z" fill="#6fd0ff"/><path d="M32 108H92L128 208z" fill="#2c95e8"/><path d="M92 108H164L128 208z" fill="#55b9fb"/><path d="M164 108H224L128 208z" fill="#1877cf"/><path d="M76 58L92 108L128 58L164 108L180 58z" fill="#c9f0ff"/>`,
  seven: `<path d="M44 40H216V92C176 126 152 166 146 222H82C88 166 110 128 146 98H92V120H44z" fill="#7e0a12"/><path d="M52 48H208V88C166 124 146 162 139 214H91C98 162 120 124 160 90H84V112H52z" fill="#f02a2a"/><path d="M62 58H198V66H62z" fill="#ffb9a8"/>`,
  vacuum: `<path d="M160 92C206 24 244 70 214 128" fill="none" stroke="#2a2530" stroke-width="15" stroke-linecap="round"/><path d="M214 124L194 196" stroke="#8c8796" stroke-width="13" stroke-linecap="round"/><path d="M150 226q0-32 34-32h22q32 0 32 32z" fill="#2a2530"/><path d="M22 176c0-66 44-96 92-96c40 0 62 30 62 70v34q0 12-12 12H34q-12 0-12-20z" fill="#3a1f5c"/><path d="M34 166c4-52 40-76 80-76c32 0 50 24 50 58v20z" fill="#7c3fc4"/><circle cx="66" cy="194" r="30" fill="#2a2530"/><circle cx="66" cy="194" r="13" fill="#b9b3c4"/><circle cx="142" cy="204" r="18" fill="#2a2530"/><path d="M76 132l26 10M150 126l-22 14" stroke="#fff" stroke-width="10" stroke-linecap="round"/><circle cx="92" cy="152" r="9" fill="#fff"/><circle cx="136" cy="150" r="9" fill="#fff"/>`,
};
(async () => {
  const b = await chromium.launch(), p = await b.newPage({ viewport: { width: 1536, height: 256 } });
  const k = Object.keys(g);
  await p.setContent(`<body style="margin:0"><svg width="1536" height="256">${k.map((n, i) => `<svg x="${i * 256}" width="256" height="256">${g[n]}</svg>`).join('')}</svg>`);
  await p.screenshot({ path: process.argv[2] + '/symbols.png', omitBackground: true });
  await p.setViewportSize({ width: 256, height: 256 });
  await p.setContent(`<body style="margin:0"><svg width="256" height="256"><rect x="6" y="6" width="244" height="244" rx="50" fill="#b3131f"/><rect x="26" y="26" width="204" height="204" rx="34" fill="#fff3d9"/><g transform="translate(32 30) scale(.75)">${g.seven}</g></svg>`);
  await p.screenshot({ path: process.argv[3], omitBackground: true });
  await b.close();
})();
