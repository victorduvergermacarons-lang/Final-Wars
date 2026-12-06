// Captures frames of the Water bench (docs/reference/water-ability-reference-code.html) for
// side-by-side comparisons with the game (tests/visual/water_bench_shots.gd).
//   node tools/bench/water_bench_capture.js <plan.json> <out dir>
// plan: [{"name", "ab", "m" (Mastery), "scheme"?, "stance"?, "aim": "d1" | [X, Y] (bench
//        ground px), "pre"?: js run in the bench's scope before the cast, "cast": true,
//        "frames": [n, ...] (frames after the cast to capture), "post"?: {frame: js}}]
// Math.random is seeded per shot, so a run repeats. The bench draws into a 304 x 214
// canvas; each frame is saved as <out>/<name>_f<n>_bench.png at that size.
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');

(async () => {
	const plan = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
	const out = process.argv[3];
	fs.mkdirSync(out, { recursive: true });
	const file = 'file://' + path.resolve(__dirname, '../../docs/reference/water-ability-reference-code.html') + '?headless';
	const browser = await chromium.launch();
	for (const shot of plan) {
		const page = await browser.newPage();
		await page.addInitScript(() => {
			let s = 12345;
			Math.random = () => { s = (s + 0x6D2B79F5) | 0; let t = Math.imul(s ^ (s >>> 15), 1 | s); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; };
		});
		page.on('pageerror', e => console.error('bench error', shot.name, e.message));
		await page.goto(file);
		await page.waitForFunction(() => window.BENCH);
		const res = await page.evaluate(async (sh) => {
			const B = window.BENCH;
			B.ev('loop=false');
			B.sel(sh.ab);
			B.setMast(sh.m || 0);
			if (sh.scheme) B.setScheme(sh.scheme);
			if (sh.stance) B.setStance(sh.stance);
			if (sh.aim === undefined || typeof sh.aim === 'string') { const q = B.UN[sh.aim || 'd1']; B.setAim(q.X, q.Y); }
			else B.setAim(sh.aim[0], sh.aim[1]);
			for (let i = 0; i < (sh.settle || 0); i++) B.step();
			if (sh.pre) B.ev(sh.pre);
			if (sh.cast !== false) B.cast();
			const frames = {};
			const want = new Set(sh.frames);
			const last = Math.max(...sh.frames);
			for (let k = 0; k <= last; k++) {
				if (sh.post && sh.post[k]) B.ev(sh.post[k]);
				if (want.has(k)) { B.render(); frames[k] = document.getElementById('cv').toDataURL('image/png'); }
				B.step();
			}
			return frames;
		}, shot);
		for (const k in res) {
			const b64 = res[k].split(',')[1];
			fs.writeFileSync(path.join(out, `${shot.name}_f${k}_bench.png`), Buffer.from(b64, 'base64'));
		}
		console.log('bench', shot.name, Object.keys(res).join(','));
		await page.close();
	}
	await browser.close();
})();
