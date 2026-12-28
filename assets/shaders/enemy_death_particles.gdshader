shader_type particles;

uniform sampler2D sprite_texture;
uniform float emission_box_extents = 40.0;
uniform float velocity_multiplier = 1.0;

float rand_from_seed(inout uint seed) {
	int k;
	int s = int(seed);
	if (s == 0) s = 305420679;
	k = s / 127773;
	s = 16807 * (s - k * 127773) - k * 2836;
	if (s < 0) s += 2147483647;
	seed = uint(s);
	return float(seed) / 2147483647.0;
}

uint hash(uint x) {
	x = ((x >> 16u) ^ x) * uint(0x45d9f3b);
	x = ((x >> 16u) ^ x) * uint(0x45d9f3b);
	x = (x >> 16u) ^ x;
	return x;
}

void start() {
	uint seed = hash(NUMBER + uint(INDEX) + uint(TIME * 100.0));

	// Random position within the box
	float rx = (rand_from_seed(seed) - 0.5) * 2.0;
	float ry = (rand_from_seed(seed) - 0.5) * 2.0;
	TRANSFORM[3].xyz = vec3(rx * emission_box_extents, ry * emission_box_extents, 0.0);

	// Sample color from texture at this position
	vec2 uv = vec2(rx, ry) * 0.5 + 0.5;
	vec4 col = texture(sprite_texture, uv);

	// If the pixel is transparent, hide the particle
	if (col.a < 0.1) {
		ACTIVE = false;
	}

	COLOR = col;

	// Random velocity away from center + some upward burst
	vec2 dir = normalize(vec2(rx, ry));
	float speed = (rand_from_seed(seed) * 300.0 + 200.0) * velocity_multiplier;
	VELOCITY.xyz = vec3(dir * speed, 0.0);
	VELOCITY.y -= 100.0; // Initial upward pop

	TRANSFORM[0].x = rand_from_seed(seed) * 2.0 + 1.0; // Random size
	TRANSFORM[1].y = TRANSFORM[0].x;
}

void process() {
	// Air resistance and gravity
	VELOCITY.xyz *= 0.98;
	VELOCITY.y += 400.0 * DELTA;

	// Rotate particles
	float angle = TIME * 5.0;
	TRANSFORM[0].xy = vec2(cos(angle), -sin(angle)) * TRANSFORM[0].x;
	TRANSFORM[1].xy = vec2(sin(angle), cos(angle)) * TRANSFORM[1].y;

	COLOR.a -= DELTA * 0.8;
	if (COLOR.a <= 0.0) {
		ACTIVE = false;
	}
}
