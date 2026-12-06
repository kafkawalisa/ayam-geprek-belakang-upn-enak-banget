shader_type canvas_item;

uniform sampler2D mask : filter_linear;
uniform bool erase_mode = false;
uniform vec4 ink : source_color = vec4(0.08, 0.08, 0.12, 1.0);

void fragment() {
    vec4 c = texture(TEXTURE, UV);
    float m = texture(mask, UV).a;
    if (erase_mode) {
        c.a *= 1.0 - m;
    } else {
        c.rgb = mix(c.rgb, ink.rgb, m);
    }
    COLOR = c;
}