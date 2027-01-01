shader_type canvas_item;
// v2.3 寫實火候：把生成的焦脆／焦黑紋理只疊在食物範圍（遮罩）內
uniform sampler2D mask_tex : filter_linear;
uniform float amount = 0.0;
uniform float darken = 0.0;     // 隨加熱逐步變深
uniform vec4 dark_col = vec4(0.32, 0.15, 0.04, 1.0);

void fragment() {
	float m = texture(mask_tex, UV).r;
	vec4 t = texture(TEXTURE, UV);
	vec3 c = mix(t.rgb, dark_col.rgb, darken * 0.35);
	COLOR = vec4(c, t.a * m * amount) * COLOR;
}
