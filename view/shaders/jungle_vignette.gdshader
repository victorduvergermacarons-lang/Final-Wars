// The jungle light's grade and vignette in one pass (JungleLight; the Tidereach look
// draft): the picture is multiplied by `grade`, then darkened toward the corners as
// the draft's radial gradient from 80 to 300 px on its 480 px wide picture lays its
// near-black `tint` over it (multiplying by 1 - alpha: the tint is all but black).
shader_type canvas_item;
render_mode blend_mul;

uniform vec4 grade : source_color = vec4(0.769, 0.831, 0.737, 1.0);
uniform vec4 tint : source_color = vec4(0.016, 0.039, 0.024, 0.6);
// The screen's height / width.
uniform float aspect = 0.5625;
uniform float inner = 0.1667;
uniform float outer = 0.625;

void fragment() {
	vec2 d = (UV - vec2(0.5)) * vec2(1.0, aspect);
	float k = clamp((length(d) - inner) / (outer - inner), 0.0, 1.0) * tint.a;
	COLOR = vec4(grade.rgb * (1.0 - k) + tint.rgb * k, 1.0);
}
