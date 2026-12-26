// node teste.js : confere os dados e gira 10 milhões de vezes
const { RAR, WPN, POOL, odds, roll } = require('./data.js'), a = require('assert');
a.equal(WPN.length, 76); a.equal(new Set(WPN.map(w => w.id)).size, 76);
a.deepEqual(POOL.map(p => p.length), [15, 14, 12, 10, 8, 6, 4, 3, 1, 1, 1]);
const K = 'strike dash aoe at proj wave beam hook goto tp zone leap buff counter rewind rebirth'.split(' ');
WPN.forEach(w => w.ab.forEach(b => { a(b.desc, w.name); b.steps.forEach(s => { a(K.includes(s.k), w.name + s.k); Object.entries(s).forEach(([k, v]) => k === 'k' || a(!isNaN(v), w.name + k)); a(!(Math.max(s.st || 0, s.root || 0) > 1.5)); }); }));
for (const luck of [1, 2, 4]) a(Math.abs(odds(luck).reduce((x, y) => x + y) - 100) < 1e-6);
for (const luck of [1, 2]) {
  const N = 1e7, c = RAR.map(() => 0); for (let i = 0; i < N; i++) c[roll(luck).rar]++;
  odds(luck).forEach((p, i) => { const e = N * p / 100, z = (c[i] - e) / Math.sqrt(Math.max(e * (1 - p / 100), 1)); console.log(luck + 'x', RAR[i].name.padEnd(10), 'esperado', e.toFixed(2).padStart(12), 'saiu', String(c[i]).padStart(9)); a(Math.abs(z) < 5); });
}
console.log('OK');
