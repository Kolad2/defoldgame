#version 140

in mediump vec2 var_texcoord0;
in mediump vec4 var_color;
out vec4 out_fragColor;
uniform mediump sampler2D texture_sampler;
uniform fs_uniforms
{
    highp vec4 frame_size;
    highp vec4 frame_density;
    highp vec4 mask_uv;
    // X: encoded distance range in 256x256 source-art units, not PNG pixels.
    highp vec4 sdf_range;
    highp vec4 glow_color;
    highp vec4 glow_size;
    highp vec4 glow_plateau;
    highp vec4 glow_softness;
    highp vec4 glow_timing;
    highp vec4 glow_progress;
};

float sample_distance(vec2 source_uv)
{
    vec2 atlas_uv = mask_uv.xy + vec2(source_uv.x, 1.0 - source_uv.y) * mask_uv.zw;
    // RG16: R is the high byte, G the low byte. Linear filtering remains valid.
    vec2 packed = texture(texture_sampler, atlas_uv).rg;
    float value = dot(packed, vec2(256.0, 1.0)) / 257.0;
    return (value * 2.0 - 1.0) * sdf_range.x;
}

float opening_distance(vec2 p)
{
    float density = max(frame_density.x, 0.001);
    vec2 source_extent = frame_size.zw * density;
    vec2 from_top_left = p / source_extent;
    vec2 from_bottom_right = vec2(1.0) - (frame_size.xy - p) / source_extent;
    // Anchor each quadrant to its own corner, then intersect the four fields.
    // Never repeat an SDF: repeating it would duplicate corner shadows on edges.
    float tl = sample_distance(clamp(from_top_left, vec2(0.0), vec2(0.5)));
    float tr = sample_distance(clamp(vec2(from_bottom_right.x, from_top_left.y),
        vec2(0.5, 0.0), vec2(1.0, 0.5)));
    float bl = sample_distance(clamp(vec2(from_top_left.x, from_bottom_right.y),
        vec2(0.0, 0.5), vec2(0.5, 1.0)));
    float br = sample_distance(clamp(from_bottom_right, vec2(0.5), vec2(1.0)));
    return min(min(tl, tr), min(bl, br)) * density;
}

void main()
{
    vec2 local_uv = (var_texcoord0 - mask_uv.xy) / mask_uv.zw;
    vec2 p = vec2(local_uv.x, 1.0 - local_uv.y) * frame_size.xy;
    float distance = opening_distance(p);
    float aa = max(fwidth(distance) * 0.5, 0.001);
    // The SDF only clips the opening; it no longer defines the glow gradient.
    float surface = smoothstep(-aa, aa, distance);
    // Full ellipse width/height as fractions of the button's dimensions.
    vec2 radius = max(glow_size.xy * 0.5, vec2(0.001));
    vec2 q = (vec2(local_uv.x, 1.0 - local_uv.y) - vec2(0.5)) / radius;
    float r = length(q);
    // Flat central ellipse, followed by a Gaussian falloff with a smooth join.
    float plateau = clamp(glow_plateau.x, 0.0, 0.85);
    float falloff = max(r - plateau, 0.0) / max(glow_softness.x, 0.001);
    float light = exp(-0.5 * falloff * falloff);
    // Fade the tiny Gaussian tail to zero before the ellipse boundary.
    light *= 1.0 - smoothstep(0.9, 1.0, r);
    float strength = surface * light * clamp(glow_progress.x, 0.0, 1.0)
        * max(glow_color.a, 0.0);
    // Additive node: preserve the surface texture underneath the light.
    out_fragColor = vec4(glow_color.rgb * strength, strength) * var_color;
}
