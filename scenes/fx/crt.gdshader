shader_type canvas_item;
// 아케이드 CRT: 약한 화면 휘어짐, 주사선, 모서리 어둠. 글자를 읽을 수 있는 세기로 맞췄다

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 p = SCREEN_UV * 2.0 - 1.0;
	p *= 1.0 + p.yx * p.yx * vec2(0.012, 0.016);
	vec2 uv = p * 0.5 + 0.5;
	vec2 split = vec2(SCREEN_PIXEL_SIZE.x * 0.6, 0.0);
	vec3 color = vec3(
			texture(screen, uv + split).r,
			texture(screen, uv).g,
			texture(screen, uv - split).b);
	// 주사선 간격은 화면 픽셀의 정수배로 잡아야 물결무늬가 생기지 않는다
	float period = max(3.0, round(1.0 / SCREEN_PIXEL_SIZE.y / 240.0));
	float line = mod(floor(FRAGCOORD.y), period) < 1.0 ? 0.78 : 1.0;
	color *= line * 1.07;
	vec2 edge = smoothstep(vec2(0.0), vec2(0.004, 0.007), 0.5 - abs(uv - 0.5));
	color *= edge.x * edge.y;
	color *= 1.0 - 0.10 * dot(p, p);
	COLOR = vec4(color, 1.0);
}
