shader_type canvas_item;

// Draw a thin inner edge so the prompt fits each sprite's existing canvas.
void fragment() {
    vec2 d = TEXTURE_PIXEL_SIZE * 1.5;
    float edge = min(min(UV.x / d.x, (1.0 - UV.x) / d.x),
                     min(UV.y / d.y, (1.0 - UV.y) / d.y));
    float mask = min(texture(TEXTURE, UV + vec2(d.x, 0.0)).a,
                     texture(TEXTURE, UV - vec2(d.x, 0.0)).a);
    mask = min(mask, min(texture(TEXTURE, UV + vec2(0.0, d.y)).a,
                         texture(TEXTURE, UV - vec2(0.0, d.y)).a));
    if (edge < 1.0 || mask < 0.4) {
        COLOR.rgb = mix(COLOR.rgb, vec3(1.0, 0.8, 0.4), 0.66 + 0.18*sin(TIME*3.0));
    }
}
