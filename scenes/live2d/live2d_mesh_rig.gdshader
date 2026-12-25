shader_type canvas_item;

uniform vec4 mood_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float mood_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 rim_color : source_color = vec4(0.95, 0.45, 0.68, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.24;
uniform float blush_amount : hint_range(0.0, 1.0) = 0.0;
uniform float eye_blink : hint_range(0.0, 1.0) = 0.0;
uniform float mouth_open : hint_range(0.0, 1.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 hit_color : source_color = vec4(1.0, 0.92, 0.85, 1.0);
uniform float speaking_glow : hint_range(0.0, 1.0) = 0.0;
uniform float spotlight : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;
uniform float uv_offset_x = 0.0;
// 1.0 when rendering truly separated layered parts (disables fake single-sheet blink/mouth bands & interior rim seams)
uniform float layered_mode : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 uv = UV;
	vec4 tex = texture(TEXTURE, uv);
	if (tex.a < 0.01) {
		discard;
	}

	vec3 col = tex.rgb;

	// Subtle anime mood grading
	col = mix(col, col * mood_tint.rgb * 1.06, mood_strength);

	if (layered_mode > 0.5) {
		// Clean lighting lift on separated Live2D parts (no fake flat-sheet blink bars or seam rim halos)
		col *= 1.0 + spotlight * 0.11 + speaking_glow * 0.06;
	} else {
		// Legacy single-sheet fallback effects (for 128x128 pixel sprites without part decomposition)
		float spot = 1.0 - smoothstep(0.08, 0.72, distance(uv, vec2(0.5, 0.28)));
		col *= 1.0 + spotlight * spot * 0.22 + speaking_glow * spot * 0.08;

		if (blush_amount > 0.01) {
			float cx = uv.x - uv_offset_x;
			float bl_l = exp(-pow((cx - 0.38) / 0.075, 2.0) - pow((uv.y - 0.34) / 0.042, 2.0));
			float bl_r = exp(-pow((cx - 0.62) / 0.075, 2.0) - pow((uv.y - 0.34) / 0.042, 2.0));
			float blush_mask = clamp((bl_l + bl_r) * blush_amount * 0.55, 0.0, 0.6);
			col = mix(col, vec3(1.0, 0.38, 0.48), blush_mask);
		}

		if (eye_blink > 0.02) {
			float eye_band = exp(-pow((uv.y - 0.285) / 0.026, 2.0));
			float face_x = exp(-pow((uv.x - 0.5 - uv_offset_x) / 0.17, 2.0));
			float shade = eye_band * face_x * eye_blink * 0.32;
			col *= (1.0 - shade);
		}

		if (mouth_open > 0.02) {
			float m_zone = exp(-pow((uv.x - 0.5 - uv_offset_x) / 0.055, 2.0) - pow((uv.y - 0.365) / 0.026, 2.0));
			col = mix(col, col * vec3(1.06, 0.92, 0.94), m_zone * mouth_open * 0.42);
		}

		vec2 px = TEXTURE_PIXEL_SIZE * 2.5;
		float a_l = texture(TEXTURE, uv + vec2(-px.x, 0.0)).a;
		float a_r = texture(TEXTURE, uv + vec2(px.x, 0.0)).a;
		float a_u = texture(TEXTURE, uv + vec2(0.0, -px.y)).a;
		float edge = clamp(1.0 - min(min(a_l, a_r), a_u), 0.0, 1.0);
		float pulse = 0.85 + 0.15 * sin(time_sec * 3.1);
		col += rim_color.rgb * edge * (rim_strength + speaking_glow * 0.35) * pulse;
	}

	// Hit / perfect flash
	col = mix(col, hit_color.rgb, hit_flash);

	COLOR = vec4(col, tex.a * COLOR.a);
}
