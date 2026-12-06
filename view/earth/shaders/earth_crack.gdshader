// Crack stamps (EarthCracksView), drawn straight in the iso art-pixel picture of a
// window of ground. Each art pixel of a tile's top shows one ground cell (the earth
// bench's drawGround: a cell is 2 px wide and the later, odd diagonal wins), so a
// pixel finds its cell, then tests the stamp's disc (in whole cells, as crackMask).
// Per vertex: UV = the stamp's centre cell (rounded, in the window's cells);
// COLOR = (radius / 8, -, -, -). `lip`: the light lip on the disc's left
// (ground × 1.25), drawn first; the core (ground × 0.32) is drawn over it.
shader_type canvas_item;
render_mode blend_disabled;

uniform bool lip = false;
uniform float origin_x = 768.0; // the window's cell (0, 0) is at this x

varying vec2 pix;
varying vec4 info;
varying vec2 centre;

void vertex() {
	pix = VERTEX;
	info = COLOR;
	centre = UV;
}

void fragment() {
	int X = int(floor(pix.x)) - int(origin_x);
	int Y = int(floor(pix.y));
	int s = (((X + 1048576) & 1) == 1) ? X : X - 1; // the odd diagonal's cell column
	int d = 2 * Y + 1;
	vec2 cell = vec2(float((s + d) / 2), float((d - s) / 2));
	vec2 off = cell - centre;
	float dist = length(off);
	float r = info.r * 8.0;
	if (lip) {
		if (dist <= r || dist > r + 1.0 || off.x >= 0.0) discard;
		COLOR = vec4(1.0, 1.0, 1.0, 0.13);
	} else {
		if (dist > r) discard;
		COLOR = vec4(0.0, 0.0, 0.0, 0.68);
	}
}
