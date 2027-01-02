// 쓸어 담는 버릇에 따라 300,000원에 닿는 비율: node slot/tools/balance.js
const S = ['scclvlclcclbvcbcldbcvlcd', 'clccvcsdlcclvlbdcblcvlcb', 'lbccvlclclcsvbldldccvcbc'], L = 24;
const PAY = { c: 1, l: 5, b: 15, d: 50, s: 300 }, STEPS = [[3, 2], [10, 3], [30, 5], [150, 10]], BETS = [100, 500, 1000, 5000, 10000];
const out = [];
for (let a = 0; a < L; a++) for (let b = 0; b < L; b++) for (let c = 0; c < L; c++) {
  const g = [a, b, c].map((p, i) => [0, 1, 2].map(r => S[i][(p + r) % L]));
  let w = 0;
  for (const r of [[0, 0, 0], [1, 1, 1], [2, 2, 2], [0, 1, 2], [2, 1, 0]]) { const x = g[0][r[0]]; if (x != 'v' && x == g[1][r[1]] && x == g[2][r[2]]) w += PAY[x]; }
  out.push([w, g.every(x => x.includes('v'))]);
}
const mult = f => STEPS.reduce((m, [a, b]) => f >= a ? b : m, 1);
function play(T, frac) { // 바닥 돈이 거는 돈의 T배가 되면 모두 쓸어 담는 사람
  let W = 10000, F = 0, n = 0;
  while (n < 5000) {
    let b = 100;
    for (const x of BETS) if (x <= (W + F) * frac) b = x;
    if (F > 0 && (F / b >= T || W < b || W + F >= 3e5)) { W += F; F = 0; }
    if (W >= 3e5) return [1, n];
    if (W < 100) return [0, n];
    while (W < b) b = BETS[BETS.indexOf(b) - 1];
    W -= b; n++;
    const o = out[Math.random() * out.length | 0], m = mult(F / b);
    if (o[1]) F = 0;
    F += o[0] * b * m;
  }
  return [0, n];
}
for (const frac of [.05, .1]) for (const T of [0, 5, 10, 20, 30, 50, 100, 1e9]) {
  let w = 0; const ns = [];
  for (let i = 0; i < 3000; i++) { const [a, n] = play(T, frac); w += a; if (a) ns.push(n); }
  ns.sort((a, b) => a - b);
  console.log(`가진 돈의 ${frac * 100}%씩 걸고 ${T == 0 ? '바로 쓸기' : T > 1e6 ? '끝까지 안 쓸기' : T + '배에 쓸기'}: 성공 ${(w / 30).toFixed(1)}%, 성공한 판 수 가운데값 ${ns[ns.length >> 1]}`);
}
