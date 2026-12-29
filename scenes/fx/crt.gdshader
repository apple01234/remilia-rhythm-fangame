shader_type canvas_item;
// 아케이드 CRT: 원래 픽셀에 주사선과 가장자리 음영만 입혀 작은 글자와 판정선을 보존한다.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;

void fragment() {
	vec2 p = SCREEN_UV * 2.0 - 1.0;
	vec3 color = texture(screen, SCREEN_UV).rgb;
	// 주사선 간격은 화면 픽셀의 정수배로 잡아야 물결무늬가 생기지 않는다
	float period = max(3.0, round(1.0 / SCREEN_PIXEL_SIZE.y / 240.0));
	float line = mod(floor(FRAGCOORD.y), period) < 1.0 ? 0.89 : 1.0;
	color *= line * 1.035;
	vec2 edge = smoothstep(vec2(0.0), vec2(0.004, 0.007), 0.5 - abs(SCREEN_UV - 0.5));
	color *= edge.x * edge.y;
	color *= 1.0 - 0.075 * dot(p, p);
	COLOR = vec4(color, 1.0);
}
