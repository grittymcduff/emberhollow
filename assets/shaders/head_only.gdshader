// Shows only the head and neck of a skinned base body, so outfits built for a
// slimmer body don't have the base body poking through them.
// Bone 5 = neck_01, bone 6 = Head in the Quaternius universal rig.
shader_type spatial;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float roughness = 0.7;

varying float head_weight;

void vertex() {
	float w = 0.0;
	for (int i = 0; i < 4; i++) {
		if (BONE_INDICES[i] == 5u || BONE_INDICES[i] == 6u) {
			w += BONE_WEIGHTS[i];
		}
	}
	head_weight = w;
}

void fragment() {
	if (head_weight < 0.5) {
		discard;
	}
	ALBEDO = texture(albedo_tex, UV).rgb * tint.rgb;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	ROUGHNESS = roughness;
}
