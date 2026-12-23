shader_type canvas_item;
render_mode unshaded;

uniform vec2 glance;
uniform vec2 impact;
uniform float phase;
uniform vec2 lamp;
uniform vec3 glow;
uniform vec3 shade;
uniform float smoke;
uniform float amplify;
uniform float drift;
uniform float fg;
uniform vec2 grade;
uniform vec4 window;
uniform float bounce;
uniform float recover_left;
uniform int chapter;
uniform vec2 front;
uniform bool quiet;
uniform sampler2D vapour : repeat_enable, filter_linear;

void fragment() {
	vec2 p = UV - impact;
	// The whole plate stays continuous across the lip of the path.
	float depth = smoothstep(.22, .98, p.y);
	vec2 eye = (p - 0.5) * vec2(0.968, 0.977) + 0.5;
	// The distant ridgeline moves behind a fixed combat plane. Only the
	// near lip follows the foreground, which has its own larger baseline.
	float horizon = 1.-smoothstep(.08,.37,p.y);
	eye += glance*(.98*horizon+.09)+front*depth*depth;
	float lift = mix(grade.x,grade.y,pow(abs(eye.x-.5)*2.,1.74));
	float delta = eye.y-.25;
	float ground = (delta+sqrt(delta*delta+.012))*.5;
	eye.y += lift*(eye.y-ground/.75)*4.;
	eye = window.xy + eye*window.zw;
	vec3 base = texture(TEXTURE, eye).rgb;
	float floor_mask = smoothstep(.245,.49,p.y)*(1.-smoothstep(.81,1.,p.y));
	if (bounce>.001) {
		vec2 px = TEXTURE_PIXEL_SIZE * 2.2;
		vec3 soft = texture(TEXTURE,eye+px).rgb + texture(TEXTURE,eye-px).rgb;
		soft += texture(TEXTURE,eye+px*vec2(-1.,1.)).rgb + texture(TEXTURE,eye+px*vec2(1.,-1.)).rgb;
		base = mix(base,soft*.25,bounce*.47*floor_mask);
	}
	vec2 aspect = vec2(1.56, 1.0);
	vec2 d = (eye - lamp) * aspect;
	float light = exp(-dot(d,d)*5.6);
	float rim = smoothstep(0.44,1.02,length((p-vec2(0.5,0.48))*vec2(1.55,1.19)));
	float lum = dot(base,vec3(0.28,0.61,0.11));
	vec3 c = (base - vec3(lum)) * .91 + vec3(lum);
	float foreground = smoothstep(.58,1.,eye.y);
	float t = phase*drift;
	vec2 dust_uv = p*vec2(.88,3.12) - vec2(t*.019,t*.003);
	float veil = texture(vapour,dust_uv).r;
	float distant = exp(-pow(abs(p.y-.287)*10.,2.));
	float pool = texture(vapour,eye * vec2(.8,.46) - vec2(t*.003,0)).r;
	// Broad soft pools keep the floor continuous with the key light.
	float shelter = clamp((.2+.78*rim+.35*foreground+pool*.27-light*.45)*fg,0.,.92);
	float correction = 1.-recover_left*(1.-smoothstep(.02,.41,p.x));
	shelter *= correction;
	c *= mix(vec3(1.),shade,shelter);
	c += glow * light * amplify * (.6+pool*.5) * (1.-c);
	c = mix(c,glow,smoke * (distant+.16*depth) * smoothstep(.26,.81,veil));
	if (!quiet) {
		// Ascending steam in the mill, dust at the gate, cloud on the ridge.
		vec2 drift_uv = p*vec2(1.45,2.11)-vec2(t*.034,-phase*.014);
		if(chapter==1) drift_uv = p*vec2(2.34,1.03)+vec2(-phase*.009,phase*.047);
		float curl = texture(vapour,drift_uv+veil*.047).r;
		float mist = smoothstep(.28,.91,curl*.73+veil*.43);
		vec3 scatter = mix(vec3(.69,.72,.75),glow,chapter==2 ? .37 : .83);
		c = mix(c,scatter,distant*mist*(chapter==2 ? .36 : .24));
		// Oblique window light: softer moving penumbra, sharp reflected side.
		float slope = (lamp.x-.5)*1.53;
		float u = p.x-lamp.x+(p.y-lamp.y)*slope;
		float v = u/(.75+p.y*.64);
		float bars = texture(vapour,vec2(v*.96+sin(t*.46)*.012,.24+t*.006)).r;
		float shaft = smoothstep(.49,.79,bars)*exp(-4.4*abs(u));
		float shaft_air = shaft*mix(1.0,.21,depth)*(.72+.28*curl);
		float shaft_floor = shaft*floor_mask*pow(max(lum,.0),1.63);
		c += glow*(1.-c)*(shaft_air*.18+shaft_floor*.34);
		c *= 1.-.13*floor_mask*(1.-smoothstep(.23,.61,bars));
	}
	c *= 1.-rim*.16*correction;
	// Diffuse skylight raises the floor's darkest seams without flattening
	// the silhouette of the skyline, which remains at the plate's contrast.
	vec3 reflected = mix(vec3(.41,.42,.47),glow*.72,.41);
	float dusk = (1.-smoothstep(.16,.77,lum))*.15;
	c = mix(c,reflected,(.223+dusk)*bounce*floor_mask);
	c *= 1.-floor_mask*.068*smoothstep(.44,.96,lum);
	COLOR=vec4(c,1.);
}
