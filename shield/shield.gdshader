shader_type canvas_item;

const vec2 center = vec2(0.5);
uniform float radius : hint_range(0.0, 1.0, 0.1) = 0.5;
uniform float width : hint_range(0.0, 1.0, 0.1) = 0.5;
uniform vec2 highlight_center;
uniform float hightlight_alpha: hint_range(0.0, 1.0, 0.1)=0.4;

uniform vec3 main_color: source_color;
uniform vec3 highlight_color: source_color;
uniform float glow :hint_range(0.0, 1.0, 0.1)= 1;
uniform sampler2D noise : repeat_enable;

void fragment() {
	float circle_main = step(distance(UV,center),radius);
	float circle_inner = smoothstep(width *0.2,1, distance(UV, center));
	float main_shape = circle_main * circle_inner;

	float highlight_shape = pow(1. - distance(UV, highlight_center), 4.)
		* hightlight_alpha *main_shape;

	vec3 color = main_color * main_shape + highlight_color * highlight_shape;
	color *= glow*5.;
	vec2 uv = UV+ vec2(TIME*0.2, 0.);
	float text_alpha = texture(noise, uv).g * 3.;

	//color
	COLOR.a = (highlight_shape + main_shape) * text_alpha;
	//COLOR.a = text_alpha;
	COLOR.rgb =color;
}

void vertex(){
	VERTEX += normalize(VERTEX) * sin(TIME)* 30.;
}
