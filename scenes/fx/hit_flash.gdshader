shader_type canvas_item;
// 맞은 적을 잠깐 하얗게 물들인다. 화면을 읽지 않아 가볍다.
uniform float flash : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.96, 0.9), flash);
}
