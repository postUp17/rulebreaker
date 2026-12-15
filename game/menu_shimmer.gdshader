shader_type canvas_item;

uniform float clock = 0.0;
uniform float shimmer = 1.0;

varying vec4 tint;

void vertex() {
	tint = COLOR;
}

void fragment() {
	vec4 source = texture(TEXTURE, UV) * tint;
	float luminance = dot(source.rgb, vec3(0.2126, 0.7152, 0.0722));
	source.rgb = pow(max(source.rgb, vec3(0.0)), vec3(0.82)) * vec3(1.11, 1.10, 1.04);
	source.rgb += vec3(0.12, 0.10, 0.065) * smoothstep(0.34, 0.9, luminance);
	float sweep = fract(clock * 0.08) * 1.65 - 0.34;
	float gleam = exp(-pow((UV.x + UV.y * 0.14 - sweep) * 21.0, 2.0));
	source.rgb += vec3(0.26, 0.22, 0.15) * gleam * shimmer * smoothstep(0.18, 0.68, luminance);
	COLOR = source;
}
