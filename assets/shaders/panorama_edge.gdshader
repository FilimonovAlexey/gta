shader_type canvas_item;

void fragment() {
	COLOR.a *= smoothstep(0.0, 0.085, UV.x);
}
