// Shade: a dark, smoky, translucent body with a glowing rim.
// glow_color / glow_energy drive the telegraph (orange before a strike,
// blue when staggered). fade takes it out when spared or destroyed.
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_always;

uniform vec4 body_color : source_color = vec4(0.09, 0.03, 0.06, 1.0);
uniform vec4 rim_color : source_color = vec4(0.85, 0.2, 0.38, 1.0);
uniform vec4 glow_color : source_color = vec4(0.45, 0.15, 0.5, 1.0);
uniform float glow_energy = 0.4;
uniform float fade = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	float smoke = 0.5 + 0.5 * sin(TIME * 3.0 + UV.y * 25.0 + UV.x * 9.0);
	ALBEDO = body_color.rgb;
	EMISSION = rim_color.rgb * rim * (1.2 + 0.4 * smoke) + glow_color.rgb * glow_energy;
	ROUGHNESS = 0.9;
	ALPHA = clamp((0.78 + rim * 0.3) * fade, 0.0, 1.0);
}
