// Painterly post-process: a light Kuwahara filter (flattens detail into
// brush-like patches while keeping edges), a soft vignette and a warm grade.
// Cheap enough for the web build: 36 texture reads per pixel.
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float spread = 1.4;      // brush size in pixels per sample step
uniform float strength = 0.85;   // 0 = off, 1 = full painterly
uniform float vignette = 0.38;
uniform vec3 warm = vec3(1.03, 0.99, 0.95);

void fragment() {
	vec2 px = SCREEN_PIXEL_SIZE * spread;
	vec3 m0 = vec3(0.0); vec3 m1 = vec3(0.0); vec3 m2 = vec3(0.0); vec3 m3 = vec3(0.0);
	vec3 s0 = vec3(0.0); vec3 s1 = vec3(0.0); vec3 s2 = vec3(0.0); vec3 s3 = vec3(0.0);
	for (int j = 0; j <= 2; j++) {
		for (int i = 0; i <= 2; i++) {
			vec2 o = vec2(float(i), float(j)) * px;
			vec3 c;
			c = texture(screen_tex, SCREEN_UV + vec2(-o.x, -o.y)).rgb; m0 += c; s0 += c * c;
			c = texture(screen_tex, SCREEN_UV + vec2( o.x, -o.y)).rgb; m1 += c; s1 += c * c;
			c = texture(screen_tex, SCREEN_UV + vec2(-o.x,  o.y)).rgb; m2 += c; s2 += c * c;
			c = texture(screen_tex, SCREEN_UV + vec2( o.x,  o.y)).rgb; m3 += c; s3 += c * c;
		}
	}
	m0 /= 9.0; m1 /= 9.0; m2 /= 9.0; m3 /= 9.0;
	vec3 v0 = abs(s0 / 9.0 - m0 * m0);
	vec3 v1 = abs(s1 / 9.0 - m1 * m1);
	vec3 v2 = abs(s2 / 9.0 - m2 * m2);
	vec3 v3 = abs(s3 / 9.0 - m3 * m3);
	float a0 = v0.r + v0.g + v0.b;
	float a1 = v1.r + v1.g + v1.b;
	float a2 = v2.r + v2.g + v2.b;
	float a3 = v3.r + v3.g + v3.b;
	vec3 paint = m0;
	float best = a0;
	if (a1 < best) { best = a1; paint = m1; }
	if (a2 < best) { best = a2; paint = m2; }
	if (a3 < best) { best = a3; paint = m3; }
	vec3 orig = texture(screen_tex, SCREEN_UV).rgb;
	vec3 col = mix(orig, paint, strength) * warm;
	float d = distance(SCREEN_UV, vec2(0.5));
	col *= 1.0 - vignette * smoothstep(0.3, 0.85, d);
	COLOR = vec4(col, 1.0);
}
