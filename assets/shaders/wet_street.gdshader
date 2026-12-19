shader_type canvas_item;
render_mode unshaded;

// Снимок сцены сделан перед бойцами и разметкой опасностей.
uniform sampler2D street : hint_screen_texture, repeat_disable, filter_linear;
uniform float clock = 0.0;
uniform float scroll = 0.0;
uniform float strength = 0.33;

float grain(vec2 cell) {
	return fract(sin(dot(cell, vec2(27.83, 59.17))) * 437.23);
}

void fragment() {
	vec2 st = vec2(SCREEN_UV.x * 1280.0 + scroll, UV.y * 300.0);
	float ripples = sin(st.y * 0.63 + clock * 3.6 + st.x * 0.012);
	float broken = grain(floor(st / vec2(43.0, 2.0)));
	vec2 uv = vec2(SCREEN_UV.x, (420.0 - st.y * 1.22) / 720.0);
	uv.x += (ripples * 0.012 + (broken - 0.5) * 0.053) * (UV.y + 0.23);
	uv.y += (broken - 0.5) * 0.037;
	vec3 reflected = texture(street, uv).rgb;
	float wet = smoothstep(0.0, 0.11, UV.y) * (1.0 - smoothstep(0.69, 1.0, UV.y));
	float gloss = max(max(reflected.r, reflected.g), reflected.b);
	COLOR = vec4(reflected * 1.35, wet * strength * (broken * 0.62 + 0.38) * gloss);
}
