// Rim glow laid over a creature (material_overlay): a faint violet shade-taint
// normally, orange when it winds up an attack, blue when staggered.
shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_back;

uniform vec3 glow_color : source_color = vec3(0.45, 0.12, 0.4);
uniform float glow_energy = 0.35;
uniform float fade = 1.0;

void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = glow_color * (rim * 1.2 + 0.12) * glow_energy * fade;
}
