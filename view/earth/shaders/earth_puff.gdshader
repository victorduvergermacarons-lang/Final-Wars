// A billow of dust, one art pixel per pixel (EarthAtlas), as the earth bench's
// drawPuff: three shades (a light top left, a mid tone, a shaded underside), the
// soft outer edge half see-through. Per vertex: UV = the pixel's offset from the
// puff's centre (art px); COLOR = (opacity, radius / 32, -, -).
shader_type canvas_item;
render_mode blend_disabled;

const vec3 DC0 = vec3(216.0, 203.0, 176.0) / 255.0;
const vec3 DC1 = vec3(182.0, 167.0, 140.0) / 255.0;
const vec3 DC2 = vec3(146.0, 132.0, 109.0) / 255.0;

varying vec4 info;

void vertex() {
	info = COLOR;
}

void fragment() {
	float al = info.r;
	float r = info.g * 32.0;
	float ry = r * 0.8;
	// The bench steps whole pixels round the centre: i, j are the pixel's offsets.
	vec2 ij = floor(UV + 0.5);
	float nx = ij.x / r, ny = ij.y / ry;
	float nd = length(vec2(nx, ny));
	if (nd > 1.0 || al <= 0.0) discard;
	float lt = (-nx - ny) * 0.7;
	vec3 c = lt > 0.3 ? DC0 : ((ny > 0.2 && lt < -0.05) ? DC2 : DC1);
	COLOR = vec4(c, (nd > 0.82 ? 0.55 : 1.0) * al);
}
