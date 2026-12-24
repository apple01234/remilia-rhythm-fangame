shader_type canvas_item;
// 테마 색보정 + 비네트 + 공유 4-tap 블룸/할레이션 + 조건부 색수차(미스 피격 시만) 통합 1패스 셰이더

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float bloom = 0.0;
uniform float bloom_threshold = 0.84;
uniform float halation = 0.0;
uniform float aberration = 0.0;
uniform float grain = 0.0;
uniform float vignette = 0.0;
uniform float exposure = 1.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform vec3 tint = vec3(1.0, 1.0, 1.0);

float peak(vec3 c) {
	return max(c.r, max(c.g, c.b));
}

vec3 keep_bright(vec3 c, float threshold) {
	return c * smoothstep(threshold - 0.12, threshold + 0.12, peak(c));
}

// 공유 4-tap 블룸 (기존 16샘플 → 최대 5~7샘플로 절반 이하 절감)
vec3 glow4(vec2 uv, vec2 radius, float lod, float threshold) {
	return (keep_bright(textureLod(screen, uv + radius * vec2(0.92, 0.38), lod).rgb, threshold)
			+ keep_bright(textureLod(screen, uv + radius * vec2(-0.38, 0.92), lod).rgb, threshold)
			+ keep_bright(textureLod(screen, uv + radius * vec2(-0.92, -0.38), lod).rgb, threshold)
			+ keep_bright(textureLod(screen, uv + radius * vec2(0.38, -0.92), lod).rgb, threshold)) * 0.25;
}

float noise(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 color = textureLod(screen, uv, 0.0).rgb;
	if (aberration > 0.001) {
		// 좌우로만 어긋나게 해 판정선 수직 타이밍을 흐리지 않는다
		vec2 shift = vec2((uv.x - 0.5) * aberration * 0.022, 0.0);
		color.r = textureLod(screen, uv + shift, 0.0).r;
		color.b = textureLod(screen, uv - shift, 0.0).b;
	}
	vec2 unit = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0) / 720.0;
	if (bloom > 0.001) {
		float dark = 1.0 - peak(keep_bright(textureLod(screen, uv, 6.0).rgb, bloom_threshold - 0.12));
		dark *= dark;
		vec3 light = glow4(uv, unit * 20.0, 3.5, bloom_threshold - 0.06);
		vec3 add_light = max(light - keep_bright(color, bloom_threshold) * 0.85, 0.0);
		color += add_light / (add_light + 0.3) * bloom * 1.65 * dark * (1.0 - color);
		if (halation > 0.001) {
			color += vec3(1.0, 0.28, 0.30) * peak(light) * halation * 1.2 * dark * (1.0 - color);
		}
	}
	// 테마 색보정 (노출 → 대비 → 채도 → 틴트)
	color *= exposure;
	color = (color - 0.5) * contrast + 0.5;
	float lum = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = mix(vec3(lum), color, saturation) * tint;
	if (vignette > 0.001) {
		vec2 d = (uv - 0.5) * vec2(1.18, 1.0);
		color *= 1.0 - clamp(dot(d, d) * 1.6, 0.0, 1.0) * vignette;
	}
	if (grain > 0.001) {
		vec2 cell = floor(uv / unit / 2.0);
		color += (noise(cell + floor(TIME * 12.0) * 0.37) - 0.5) * grain * 0.5;
	}
	COLOR = vec4(clamp(color, 0.0, 1.0), 1.0);
}
