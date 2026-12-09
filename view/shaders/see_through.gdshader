// See-through round the local hero (playtest 2026-12-08, item 43), the world view's
// material. Things drawn in front of the hero that may fade (WorldView marks them
// by drawing with a negative alpha) lose opacity inside a circle round the hero;
// everything else draws as usual.
shader_type canvas_item;

// The circle's centre in the view's own coordinates (world pixels).
uniform vec2 centre = vec2(0.0);
uniform float radius = 112.0;
// Share cut away at 0, 0.3, 0.6 and 0.85 of the radius (nothing at the radius).
uniform vec4 cut = vec4(0.95, 0.85, 0.45, 0.12);
// 0 = no fade at all, 1 = the full fade (it eases in and out).
uniform float strength = 0.0;

varying float fades;
varying vec2 world;

void vertex() {
	fades = 0.0;
	if (COLOR.a < -1.5) {
		fades = 1.0;
		COLOR.a = -COLOR.a - 2.0;
	}
	world = VERTEX;
}

void fragment() {
	if (fades > 0.5) {
		float t = distance(world, centre) / max(radius, 0.001);
		float c = 0.0;
		if (t < 0.3) {
			c = mix(cut.x, cut.y, t / 0.3);
		} else if (t < 0.6) {
			c = mix(cut.y, cut.z, (t - 0.3) / 0.3);
		} else if (t < 0.85) {
			c = mix(cut.z, cut.w, (t - 0.6) / 0.25);
		} else if (t < 1.0) {
			c = mix(cut.w, 0.0, (t - 0.85) / 0.15);
		}
		COLOR.a *= 1.0 - c * strength;
	}
}
