// The jungle light's vignette (JungleLight; the Tidereach look draft): clear in the
// middle, darkening to `tint` toward the corners. The draft's radial gradient from
// 80 to 300 px on its 480 px wide picture, centred.
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.016, 0.039, 0.024, 0.6);
// The screen's height / width.
uniform float aspect = 0.5625;
uniform float inner = 0.1667;
uniform float outer = 0.625;

void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.0, aspect);
	float k = clamp((length(d) - inner) / (outer - inner), 0.0, 1.0);
	COLOR = vec4(tint.rgb, tint.a * k);
}
