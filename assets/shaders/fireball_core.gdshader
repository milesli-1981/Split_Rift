shader_type canvas_item;

uniform sampler2D noise_img;
uniform vec4 base_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.9, 0.2, 1.0);
uniform float speed = 1.5;

void fragment() {
    // 使用极坐标来实现圆形的火焰向外扩散感
    vec2 centered_uv = UV - 0.5;
    float dist = length(centered_uv);
    float angle = atan(centered_uv.y, centered_uv.x);

    // 噪声采样，结合时间和角度
    float n1 = texture(noise_img, vec2(dist - TIME * speed * 0.2, angle / (2.0 * PI))).r;
    float n2 = texture(noise_img, vec2(dist * 0.5 - TIME * speed * 0.1, angle / (2.0 * PI) + 0.5)).r;
    float combined_noise = (n1 + n2) * 0.5;

    // 形状蒙版：中心实心，向外消散
    float mask = smoothstep(0.5, 0.1, dist + combined_noise * 0.2);

    // 核心光亮
    float core = smoothstep(0.2, 0.0, dist + combined_noise * 0.1);

    vec4 final_color = mix(base_color, inner_color, core);

    // 尾部消散效果（基于 UV.x，假设火球向右飞行，则 UV.x 是尾部）
    // 但在 Godot 中，AnimatedSprite2D 默认朝向可能不同。
    // 我们在脚本里通过 rotation 控制方向，所以这里 UV 是固定的。
    // 增加一点边缘发光感
    float glow = smoothstep(0.5, 0.3, dist);

    COLOR = vec4(final_color.rgb, mask * glow * base_color.a);
}
