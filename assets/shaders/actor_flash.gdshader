// Общий шейдер бойцов (спрайт и плейсхолдер-прямоугольник; узел Visual, дети берут его через
// use_parent_material). Вспышка — подмешивание flash_color с силой flash_amount:
// белая при попадании, синяя при блоке щитом, жёлтая в замахе врага.
// alpha — мигание неуязвимости и смерти (0 — боец не виден).
shader_type canvas_item;

uniform int suit = 0;
uniform vec4 insignia : source_color = vec4(0.0);

uniform vec4 flash_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float flash_amount : hint_range(0.0, 1.0) = 0.0;
uniform float alpha : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	// COLOR на входе — цвет текстуры, умноженный на цвет вершины (у ColorRect — его color).
	vec4 c = COLOR;
	// У формы насыщенный оранжевый пигмент. Сохраняем кожу, контур, складки и блики.
	if (suit > 0) {
		float chroma = (c.r - c.b) / max(0.001, c.r);
		float cloth = smoothstep(0.68, 0.84, chroma) * (1.0 - smoothstep(0.45, 0.57, c.g / max(0.01, c.r)));
		float value = dot(c.rgb, vec3(0.55, 0.38, 0.07)) * 1.38;
		vec3 base = vec3(0.08, 0.93, 0.84);
		vec3 trim = vec3(0.96, 1.0, 0.88);
		float stripe = abs(UV.y - 0.477);
		if (suit == 2) {
			base = mix(vec3(1.0, 0.08, 0.46), vec3(0.23, 0.13, 0.46), smoothstep(0.54, 0.56, UV.y));
			trim = vec3(0.25, 0.97, 1.0);
			stripe = abs(UV.y + 0.31 * (UV.x - 0.5) - 0.433);
		} else if (suit == 3) {
			base = mix(vec3(1.0, 0.97, 0.87), vec3(0.14, 0.16, 0.22), smoothstep(0.54, 0.56, UV.y));
			trim = vec3(1.0, 0.76, 0.12);
			stripe = abs(abs(UV.x - 0.5) - 0.044);
		}
		float band = 1.0 - smoothstep(0.005, 0.008, abs(stripe - 0.013));
		c.rgb = mix(c.rgb, mix(base, trim, band) * value, cloth);
	}
	if (insignia.a > 0.0) {
		float lightness = dot(c.rgb, vec3(0.25, 0.6, 0.15));
		float uniform_mask = 1.0 - smoothstep(0.12, 0.25, c.r - c.b);
		vec3 material = mix(insignia.rgb * lightness * 1.6, vec3(1.0), smoothstep(0.67, 1.0, lightness) * 0.36);
		c.rgb = mix(c.rgb, material, uniform_mask * 0.74);
	}
	c.rgb = mix(c.rgb, flash_color.rgb, flash_amount);
	c.a *= alpha;
	COLOR = c;
}
