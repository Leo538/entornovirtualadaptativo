shader_type canvas_item;

uniform bool derecha = false;
uniform bool doble = true;
uniform vec4 marfil : source_color = vec4(0.982, 0.937, 0.833, 1.0);

void fragment() {
	float x = UV.x;
	float borde_exterior = derecha ? 1.0 - x : x;
	float lomo = derecha ? x : 1.0 - x;
	float sombra_lomo = doble ? exp(-lomo * 27.0) * 0.26 : 0.0;
	float bordes = exp(-borde_exterior * 22.0) * 0.11;
	float canto_vertical = exp(-min(UV.y, 1.0 - UV.y) * 32.0) * 0.10;
	vec2 grano = floor(FRAGCOORD.xy);
	float fibra = fract(sin(dot(grano, vec2(61.37, 27.91))) * 43758.54);
	vec3 base = marfil.rgb * (1.0 - sombra_lomo - bordes - canto_vertical);
	COLOR.rgb = base + (fibra - 0.5) * 0.033;
	COLOR.a = 1.0;
}
