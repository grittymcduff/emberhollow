// "HD-2D" presentation: the 3D world is rendered small (about 640x360) and
// shown here as crisp pixels, with a tilt-shift blur at the top and bottom
// of the frame, a soft bloom lift, a warm grade and a vignette - the
// diorama look of pixel-art-in-3D games.
//
// TEXTURE is the low-resolution world. The node uses linear filtering and
// this shader does "smooth nearest" sampling: pixels stay square and hard,
// but their edges are anti-aliased by one screen pixel, so non-integer
// window sizes and a moving camera don't shimmer.
shader_type canvas_item;

uniform float focus_center = 0.56;   // screen height (0 top, 1 bottom) that is sharpest
uniform float focus_width = 0.13;    // half-height of the sharp band
uniform float blur_texels = 3.4;     // blur radius at the frame edges, in world pixels
uniform float bloom = 0.22;
uniform float vignette = 0.42;
uniform vec3 grade = vec3(1.16, 1.10, 1.02);
uniform float saturation = 1.15;

vec3 crisp(sampler2D tex, vec2 uv, vec2 size) {
	vec2 p = uv * size;
	vec2 seam = floor(p + 0.5);
	vec2 w = max(fwidth(p), vec2(1e-4));
	p = seam + clamp((p - seam) / w, -0.5, 0.5);
	return texture(tex, p / size).rgb;
}

void fragment() {
	vec2 size = 1.0 / TEXTURE_PIXEL_SIZE;
	vec3 sharp = crisp(TEXTURE, UV, size);

	// Tilt-shift: blur grows with distance from the focus band.
	float d = max(abs(UV.y - focus_center) - focus_width, 0.0);
	float amount = smoothstep(0.0, 0.22, d);
	vec3 col = sharp;
	vec3 soft = vec3(0.0);
	if (amount > 0.01) {
		float r = blur_texels * amount;
		float total = 0.0;
		// 12-tap golden-angle disc, linear filtered for extra softness.
		for (int i = 0; i < 12; i++) {
			float fi = float(i) + 0.5;
			float rad = sqrt(fi / 12.0) * r;
			float ang = fi * 2.39996;
			vec2 o = vec2(cos(ang), sin(ang)) * rad * TEXTURE_PIXEL_SIZE;
			soft += texture(TEXTURE, UV + o).rgb;
			total += 1.0;
		}
		soft /= total;
		col = mix(sharp, soft, amount);
	}

	// Cheap bloom: lift bright areas with a wide, faint halo.
	vec3 halo = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		float ang = float(i) * 0.7854;
		halo += texture(TEXTURE, UV + vec2(cos(ang), sin(ang)) * 4.0 * TEXTURE_PIXEL_SIZE).rgb;
	}
	halo /= 8.0;
	col += max(halo - 0.6, vec3(0.0)) * bloom * 2.0;

	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(vec3(lum), col, saturation) * grade;
	vec2 c = UV - 0.5;
	col *= 1.0 - vignette * smoothstep(0.25, 0.85, dot(c, c) * 2.2);
	COLOR = vec4(col, 1.0);
}
