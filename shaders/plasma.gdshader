shader_type canvas_item;

// Semi-liquid plasma / quantum foam for the Big Bang opening.
// `expand` drives hyperinflation: the plasma erupts from a central point and
// inflates outward; once settled it churns as a hot, bubbling foam.

uniform float seed = 0.0;
uniform float expand : hint_range(0.0, 1.2) = 1.2;  // hyperinflation radius (0 = singularity)
uniform float churn = 1.0;                          // animation speed
uniform float heat : hint_range(0.0, 2.0) = 1.0;    // overall brightness
uniform vec2 field = vec2(1.0, 1.0);                // rect size, to keep it circular

// Precision-robust hash (bounded via fract) so high-frequency noise survives
// mediump float precision in WebGL fragment shaders.
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		s += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

void fragment() {
	// Centered, aspect-corrected coordinates so the eruption is circular.
	vec2 uv = UV - 0.5;
	uv.x *= field.x / max(field.y, 1.0);
	float r = length(uv);
	float t = TIME * churn + seed;

	// Domain warp -> liquid, marbled flow.
	vec2 w = vec2(
		fbm(uv * 7.0 + vec2(0.0, t * 0.18)),
		fbm(uv * 7.0 + vec2(5.2, -t * 0.15)));
	float n = fbm(uv * 14.0 + w * 3.0 + vec2(t * 0.08, 0.0));

	// Higher-frequency term -> bubbling quantum foam.
	float foam = fbm(uv * 30.0 - w * 4.0 + vec2(0.0, t * 0.28));
	n = n * 0.6 + foam * 0.55;
	// Contrast so the plasma reads as filaments/cells, not a smooth wash.
	n = clamp((n - 0.5) * 1.7 + 0.5, 0.0, 1.0);

	// Hot color ramp: deep violet -> red -> orange -> white-hot.
	vec3 col = vec3(0.10, 0.0, 0.16);
	col = mix(col, vec3(0.78, 0.10, 0.16), smoothstep(0.18, 0.50, n));
	col = mix(col, vec3(1.0, 0.55, 0.13), smoothstep(0.46, 0.74, n));
	col = mix(col, vec3(1.0, 0.97, 0.90), smoothstep(0.72, 0.97, n));
	col *= heat;

	// Hyperinflation mask: an expanding disk with a soft trailing edge.
	float mask = 1.0 - smoothstep(expand - 0.16, expand + 0.02, r);

	// Bright shock rim while still inflating.
	float rim = smoothstep(0.12, 0.0, abs(r - expand)) * clamp(1.2 - expand, 0.0, 1.0);
	col += vec3(1.0, 0.92, 0.82) * rim * 1.6;

	// Soft vignette so the resting foam fades into space at the edges.
	float vig = 1.0 - smoothstep(0.52, 0.95, r);

	float alpha = clamp(mask * vig, 0.0, 1.0);
	COLOR = vec4(col, alpha);
}
