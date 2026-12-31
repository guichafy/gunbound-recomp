shader_type canvas_item;

// The four 28×28 frames include opaque orange corners around the button.
void fragment() {
	vec2 point = vec2(fract(UV.x * 4.0), UV.y);
	COLOR.a *= 1.0 - smoothstep(0.47, 0.5, distance(point, vec2(0.5)));
}
