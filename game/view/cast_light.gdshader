shader_type canvas_item;
render_mode unshaded;

// Half-resolution relief. X and Y follow the atlas; B is the metal mask.
uniform sampler2D relief : filter_linear, repeat_disable;
uniform vec2 light_axis;
uniform vec3 skylight;
uniform vec3 ground_light;
uniform vec3 tint;
uniform float flip_sign;
uniform float contact;
uniform float foot_range;
uniform float exposure;
uniform float edge;
uniform float impact;
uniform float afterglow;
uniform float charge;
uniform vec2 hand;
varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX * .5;
}

void fragment() {
	vec4 ink = COLOR;
	vec3 bark = texture(relief,UV).rgb;
	vec2 grad = (2.0*bark.rg-1.0)*vec2(flip_sign,1.0);
	vec3 normal = normalize(vec3(grad,sqrt(max(.004,1.0-dot(grad,grad)))));
	vec3 sun = normalize(vec3(light_axis,.59));
	float diffuse = dot(sun,normal);
	float facing = max(0.,dot(normal,normalize(sun+vec3(0.,0.,1.))));
	float lambert = smoothstep(-.36,1.,diffuse);
	float glint = pow(facing,27.)*(.02+.295*bark.b);
	float z = max(-local_pos.y,0.);
	// Ambient fill on the shadowed side, sun on curved upward planes.
	vec3 fill = mix(vec3(.49,.57,.71),vec3(.62,.69,.81),exposure);
	vec3 lit = ink.rgb*tint*(fill+skylight*(.46+.44*exposure)*lambert);
	lit += skylight * glint * (.58+.5*exposure);
	float underside = smoothstep(-.32,.86,normal.y);
	lit += (ink.rgb*.27+vec3(.045))*ground_light*underside*(.25+.75*exp(-z/72.));
	// A soft grazed edge on the body itself. No outline outside the alpha.
	float fresnel = pow(1.-normal.z,1.7);
	float rim = smoothstep(-.12,.90,dot(normal.xy,sun.xy));
	lit += (skylight*(.13+.28*exposure)*rim+vec3(.14,.155,.184)*(1.-rim))*fresnel;
	// Directional separation is confined to the inside of the silhouette.
	if (edge > .0) {
		vec2 dx = vec2(2.4 * TEXTURE_PIXEL_SIZE.x,0.);
		vec2 dy = vec2(0.,2.4 * TEXTURE_PIXEL_SIZE.y);
		float luma = dot(lit,vec3(.28,.57,.15));
		float coverage = .25*(texture(TEXTURE,UV+dx).a + texture(TEXTURE,UV-dx).a
				+ texture(TEXTURE,UV+dy).a + texture(TEXTURE,UV-dy).a);
		float fringe = smoothstep(.04,.62,1.-coverage);
		lit = mix(lit,(lit-.24)*1.24+.24,edge);
		lit += edge*(lit-luma)*.19;
		lit += mix(vec3(.28,.39,.45),vec3(.97,.83,.57),rim)*edge*fringe*.82;
	}
	float occlusion = .35*contact*(1.-smoothstep(0.,foot_range,z));
	lit = mix(lit,lit*vec3(.26,.12,.08),occlusion);
	float near = exp(-length(local_pos-hand)/29.);
	lit += vec3(1.,.55,.20)*charge*near*(.19+max(.0,diffuse)*.27);
	lit += vec3(.23,.62,.75)*afterglow*(.03+.36*fresnel);
	lit += vec3(1.,.39,.15)*impact*(.17+.32*lambert+fresnel*.42);
	COLOR = vec4(max(vec3(0.),lit),ink.a);
}
