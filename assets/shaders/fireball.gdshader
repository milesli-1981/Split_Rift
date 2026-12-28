shader_type canvas_item;

uniform vec4 base_color : source_color = vec4(1.0, 0.4, 0.1, 1.0);
uniform vec4 inner_color : source_color = vec4(1.0, 0.9, 0.2, 1.0);
uniform float speed = 1.0;
uniform float frequency = 8.0;
uniform float amplitude = 0.05;

float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(a, b, u.x) + (c - a) * u.y * (1.0 - u.x) + (d - b) * u.x * u.y;
}

void fragment() {
    vec2 uv = UV;
    vec2 centered_uv = uv - 0.5;
    float dist = length(centered_uv);

    // Flame distortion
    float n = noise(uv * frequency + vec2(0.0, -TIME * speed * 2.0));
    float distortion = (n - 0.5) * amplitude;

    // Base circle mask with distortion
    float mask_dist = dist + distortion;
    float alpha = smoothstep(0.45, 0.2, mask_dist);

    // Core glow
    float core_dist = dist + distortion * 0.5;
    float core_mask = smoothstep(0.2, 0.0, core_dist);

    vec4 color = mix(base_color, inner_color, core_mask);

    // Trail effect (tapering alpha at the top of the UV, assuming moving DOWN)
    // Actually, fireballs rotate to face direction, so UV.y is the back?
    // Let's assume UV.y=1 is the tail.
    float trail = smoothstep(1.0, 0.2, uv.y);

    COLOR = vec4(color.rgb, alpha * trail * base_color.a);
}
