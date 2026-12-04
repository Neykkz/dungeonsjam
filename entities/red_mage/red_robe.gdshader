shader_type canvas_item;

varying vec4 sprite_tint;

void vertex() {
	sprite_tint = COLOR;
}

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	if (texel.b > texel.r * 1.3 && texel.b > texel.g * 1.1) {
		texel.rgb = vec3(texel.b * 0.75, texel.g * 0.10, texel.r * 0.32);
	}
	COLOR = texel * sprite_tint;
}
