// One physical pixel either side of the sample, including on rotated outputs.
vec4 screen(vec2 uv) {
    vec2 px = 1.0 / (umbriel_size * umbriel_scale);
    vec2 prev = max(uv - px, 0.5 * px);
    vec2 next = min(uv + px, 1.0 - 0.5 * px);
    vec4 c = umbriel_sample(uv);
    vec3 n = umbriel_sample(vec2(uv.x, prev.y)).rgb;
    vec3 s = umbriel_sample(vec2(uv.x, next.y)).rgb;
    vec3 w = umbriel_sample(vec2(prev.x, uv.y)).rgb;
    vec3 e = umbriel_sample(vec2(next.x, uv.y)).rgb;

    // Boost luminance on edges. Leave flat glass and fine noise alone, and
    // stay inside the local colour range to avoid halos around small type.
    vec3 lo = min(c.rgb, min(min(n, s), min(w, e)));
    vec3 hi = max(c.rgb, max(max(n, s), max(w, e)));
    const vec3 luma = vec3(0.2126, 0.7152, 0.0722);
    float detail = dot(c.rgb - 0.25 * (n + s + w + e), luma);
    float gain = 0.9 * smoothstep(0.025, 0.15, dot(hi - lo, luma));
    return vec4(clamp(c.rgb + clamp(detail * gain, -0.10, 0.10), lo, hi), c.a);
}
