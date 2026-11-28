shader_type canvas_item;
// Near-solid glass (tint alpha 0.85 or more): the blur behind would add at
// most 15% of a blurred backdrop, too little to see, so this skips the 49
// screen samples and lets normal alpha blending do the mix. Same rounded
// corners and top rim as glass.gdshader. Looks the same, costs far less.

uniform vec4 tint : source_color = vec4(0.035, 0.133, 0.145, 0.9);
uniform vec2 rect_size = vec2(358.0, 64.0);
uniform float radius = 32.0;
uniform float blur = 0.0;   // unused; kept so GlassPanel sets the same parameters
uniform float rim = 0.18;

float rounded_box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + vec2(r);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 px = UV * rect_size;
	float d = rounded_box(px - rect_size * 0.5, rect_size * 0.5, radius);
	float inside = clamp(0.5 - d, 0.0, 1.0);
	float edge = 1.0 - smoothstep(0.0, 1.6, abs(d + 0.8));
	float top = 1.0 - smoothstep(0.0, min(rect_size.y * 0.6, 40.0), px.y);
	// mix(back, tint, a) + rim == alpha-blend of (tint + rim / a) at alpha a.
	vec3 col = tint.rgb + vec3(rim) * edge * (0.25 + 0.75 * top) / max(tint.a, 0.01);
	COLOR = vec4(col, tint.a * inside);
}
