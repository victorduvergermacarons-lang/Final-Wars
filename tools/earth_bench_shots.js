// Screenshots of the earth bench (docs/reference/earth/earth-abilities-bench-code.html)
// at chosen frames, Earth Mastery and hold, for comparing with the game's
// (tests/visual/earth_bench.tscn). Its hero strip comes from
// tools/once/earth_bench_strip.py. Seed fixed, screen shake off.
//   node tools/earth_bench_shots.js <strip.png> <out dir> <ability> <mastery,…> <frame,…> [hold 0..1]
// Ability "crush": the physics demos' Boulder Crush, built from the bench's own
// functions (the shared systems on their own).
const fs = require('fs');
const path = require('path');
const { chromium } = require('playwright');
const [strip, outDir, ab, masts, frames, hold] = process.argv.slice(2);
const src = fs.readFileSync(path.join(__dirname, '../docs/reference/earth/earth-abilities-bench-code.html'), 'utf8');
const hook = `
PLAY.crush=function(S){const t=S.t,v=S.v;if(t===0){v.shape=rockShape(9);v.z=70;v.vz=0;v.x=HX+32;v.y=HY}
 if(!v.hit){v.vz-=0.14;v.z+=v.vz;if(v.z<=0){v.hit=1;shatter(S,v.shape,v.x,v.y,0,9,P.chunks,P.spray,0,0,1);dust(S,v.x,v.y,0,1,0,0,'impact');spawnCracks(S,v.x,v.y,{n:7,len:1.6,sp:16,stamp:2.6,w:1.5});S.crack0=t;S.shocks.push({t0:t,x:v.x,y:v.y,l0:8,l1:1,reach:3.5,spd:P.wspd})}}
 S.endT=400};
const _draw0=draw;
window.BENCH={go(a,m,h,n){ab=a;MAST=m;if(h!=null)P.hold=h;P.shake=0;SEED=7;_s=SEED;G=0;for(const S of SCN)reset(S);paused=true;while(G<n)stepAll();for(const S of SCN)_draw0(S);return SCN[0].cv.toDataURL('image/png')}};
`;
const data = 'data:image/png;base64,' + fs.readFileSync(strip).toString('base64');
const html = src.replace("loadHero('',()=>", "loadHero('" + data + "',()=>")
	.replace('// ---------- UI ----------', hook + '\n// ---------- UI ----------')
	.replace("const ABS=[", "const ABS=[['crush','test','Boulder Crush','The shared physics on their own.'],");
const dir = fs.mkdtempSync('/tmp/claude-0/s/469293520601/scratchpad/bench-');
fs.writeFileSync(path.join(dir, 'bench.html'), html);
(async () => {
	const browser = await chromium.launch();
	const page = await browser.newPage({ deviceScaleFactor: 1 });
	page.on('pageerror', e => console.error('page error:', e.message));
	await page.goto('file://' + path.join(dir, 'bench.html'));
	await page.waitForFunction(() => window.BENCH !== undefined);
	await page.waitForTimeout(300);
	fs.mkdirSync(outDir, { recursive: true });
	for (const m of masts.split(',')) {
		for (const f of frames.split(',')) {
			const url = await page.evaluate(([a, m, h, n]) => window.BENCH.go(a, m, h, n), [ab, +m, hold == null ? null : +hold, +f]);
			const name = `bench_${ab}_m${m}_f${String(f).padStart(3, '0')}.png`;
			fs.writeFileSync(path.join(outDir, name), Buffer.from(url.split(',')[1], 'base64'));
			console.log(name);
		}
	}
	await browser.close();
})();
