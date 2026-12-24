shader_type canvas_item;
// 필드와 전투 화면에 얹는 기본 화면 효과: 빛 번짐, 붉은 번짐, 색 어긋남, 필름 입자

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float bloom = 0.0;
uniform float bloom_threshold = 0.82;
uniform float halation = 0.0;
uniform float aberration = 0.0;
uniform float grain = 0.0;

float peak(vec3 c) {
	return max(c.r, max(c.g, c.b));
}

vec3 keep_bright(vec3 c, float threshold) {
	return c * smoothstep(threshold - 0.12, threshold + 0.12, peak(c));
}

// 둘레 네 곳의 밝은 부분을 모은다. 리듬게임이라 읽는 횟수를 줄이고, 대신 미리 흐려 둔 화면(lod)을 읽는다
vec3 glow(vec2 uv, vec2 radius, float lod, float threshold) {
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
		// 좌우로만 어긋나게 한다. 위아래로 밀면 노트가 판정선에 닿는 순간이 흐려진다
		vec2 shift = vec2((uv.x - 0.5) * aberration * 0.024, 0.0);
		color.r = textureLod(screen, uv + shift, 0.0).r;
		color.b = textureLod(screen, uv - shift, 0.0).b;
	}
	// 화면 크기가 달라도 번지는 폭이 같아 보이게 720 높이를 기준으로 잡는다
	vec2 unit = vec2(SCREEN_PIXEL_SIZE.x / SCREEN_PIXEL_SIZE.y, 1.0) / 720.0;
	if (bloom > 0.001) {
		// 눈밭이나 대리석처럼 넓게 밝은 곳에서는 번짐을 줄인다. 그대로 두면 레버와 나무가 뿌옇게 묻힌다
		float dark = 1.0 - peak(keep_bright(textureLod(screen, uv, 6.0).rgb, bloom_threshold - 0.12));
		dark *= dark;
		vec3 light = glow(uv, unit * 12.0, 3.0, bloom_threshold - 0.04)
				+ glow(uv, unit * 34.0, 4.0, bloom_threshold - 0.10);
		light = max(light * 0.5 - keep_bright(color, bloom_threshold) * 0.85, 0.0);
		color += light / (light + 0.3) * bloom * 1.8 * dark * (1.0 - color);
		if (halation > 0.001) {
			float amount = peak(glow(uv, unit * 60.0, 5.0, bloom_threshold - 0.14)) * halation * 1.6 * dark;
			color += vec3(1.0, 0.28, 0.3) * amount * (1.0 - color);
		}
	}
	if (grain > 0.001) {
		vec2 cell = floor(uv / unit / 2.0);
		color += (noise(cell + floor(TIME * 12.0) * 0.37) - 0.5) * grain * 0.6;
	}
	COLOR = vec4(color, 1.0);
}
