shader_type spatial;

uniform sampler2D finish_map : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 tool_position;

void vertex() {
	tool_position = VERTEX;
}

void fragment() {
	// Wrap the finish around the shaft in model space so it stays put during a swing.
	float angle = atan(tool_position.z + 0.016, tool_position.x + 0.00001);
	float height = clamp((tool_position.y + 0.44) / 0.80, 0.002, 0.998);
	vec4 finish = texture(finish_map, vec2(angle / TAU + 0.5, height));
	ALBEDO = finish.rgb;
	METALLIC = mix(0.25, 0.78, finish.a);
	ROUGHNESS = mix(0.68, 0.32, finish.a);
	SPECULAR = 0.60;
}
