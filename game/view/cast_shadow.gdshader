shader_type canvas_item;
render_mode unshaded;
uniform vec4 shade;
uniform bool reflected;
varying float altitude;

void vertex() {
	altitude = max(-VERTEX.y*.5,0.);
}

void fragment() {
	// Softening grows away from the boot; wet stone carries a muted
	// reflection underneath the more opaque contact shadow.
	float h = smoothstep(0.,180.,altitude);
	vec2 step_uv = TEXTURE_PIXEL_SIZE*(.9+6.5*h);
	vec2 p = step_uv*vec2(.77,.33);
	vec2 q = step_uv*vec2(-.44,.81);
	vec4 src = COLOR*.28;
	src += .14*(texture(TEXTURE,UV+p)+texture(TEXTURE,UV-p)+texture(TEXTURE,UV+q)+texture(TEXTURE,UV-q));
	src += .04*(texture(TEXTURE,UV+p+q)+texture(TEXTURE,UV-p-q)+texture(TEXTURE,UV+p-q)+texture(TEXTURE,UV-p+q));
	vec3 tone = reflected ? mix(src.rgb,shade.rgb,.26) : shade.rgb;
	float fade = reflected ? (1.-smoothstep(0.,124.,altitude)) : (1.-h*.75);
	COLOR = vec4(tone,src.a*shade.a*fade);
}
