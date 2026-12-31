shader_type canvas_item;

// Only the normal B SIDE frame is bundled. Use the client frame order.
uniform int state;

void fragment() {
	if (state == 1) {
		COLOR.rgb = mix(COLOR.rgb, vec3(1.0), 0.24);
	} else if (state == 2) {
		COLOR.rgb *= 0.8;
	} else if (state == 3) {
		COLOR.rgb = vec3(dot(COLOR.rgb, vec3(0.299, 0.587, 0.114)));
	}
}
