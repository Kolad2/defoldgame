#version 140

in mediump vec2 var_texcoord0;
in mediump vec4 var_color;
out vec4 out_fragColor;

uniform mediump sampler2D texture_sampler;
uniform fs_uniforms
{
    // Destination size (GUI units), source image size (pixels).
    highp vec4 frame_size;
    // Source-image insets: left, top, right, bottom.
    highp vec4 frame_borders;
    // X: GUI units per source pixel, independent of destination size.
    highp vec4 frame_density;
    // Width/height ratios read by the GUI script to animate the center size.
    highp vec4 hover_scale;
};

// Ren'Py Frame(tile=True): fixed end caps, repeating middle, clipped last tile.
float tile_axis(float p, float destination, float source, float first, float last, float density)
{
    float leading = first * density;
    float trailing = last * density;
    float pixel;
    float lo;
    float hi;
    if (p < leading) {
        pixel = p / density;
        lo = 0.5;
        hi = first - 0.5;
    } else if (p >= destination - trailing) {
        pixel = source - (destination - p) / density;
        lo = source - last + 0.5;
        hi = source - 0.5;
    } else {
        float period = max(source - first - last, 1.0);
        pixel = first + mod((p - leading) / density, period);
        lo = first + 0.5;
        hi = source - last - 0.5;
    }
    // Keep linear filtering inside this slice instead of sampling its neighbour.
    return clamp(pixel, lo, hi) / source;
}

void main()
{
    // Each tilesource contains one untrimmed, unpadded image, so UV spans 0..1.
    // Work from the top left, matching Borders(left, top, right, bottom).
    vec2 p = vec2(var_texcoord0.x, 1.0 - var_texcoord0.y) * frame_size.xy;
    float density = max(frame_density.x, 0.001);
    vec2 source_uv;
    source_uv.x = tile_axis(p.x, frame_size.x, frame_size.z,
        frame_borders.x, frame_borders.z, density);
    source_uv.y = tile_axis(p.y, frame_size.y, frame_size.w,
        frame_borders.y, frame_borders.w, density);
    out_fragColor = texture(texture_sampler, vec2(source_uv.x, 1.0 - source_uv.y)) * var_color;
}
