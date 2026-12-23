shader_type canvas_item;
render_mode unshaded;

// Evaluate the attack in floor pixels. A volley is a discrete set of
// projectiles, so the open lanes between them are safe, even at full draw.
uniform int shape;
uniform vec2 box;
uniform vec2 origin;
uniform vec2 pivot;
uniform vec2 axis;
uniform float reach;
uniform float span;
uniform float sweep;
uniform float count;
uniform float progress;
uniform float clock;
uniform sampler2D grain : repeat_enable, filter_linear;
uniform sampler2D plate : filter_linear;
uniform vec4 window;
uniform vec2 grade;
uniform bool calm;
uniform int climate;

float falloff(float x, float w) {
	float u = x / w;
	return 1.0 / (1.0 + u*u);
}

float grit(vec2 p) {
	return texture(grain,p).r-.50;
}

vec2 floor_uv(vec2 p) {
	vec2 eye = (p - .5) * vec2(.968,.977) + .5;
	float lift = mix(grade.x,grade.y,pow(abs(eye.x-.5)*2.,1.74));
	float off = eye.y-.25;
	eye.y += lift*(eye.y-(off+sqrt(off*off+.012))/.75*.5)*4.;
	return window.xy+eye*window.zw;
}

// Cross-currents carry long, thin shreds of cloud. The shearing eddies
// turn up at the leeward bank; no persistent ring or arrow stamp.
vec4 gust(vec2 m, float edge, float t, float lump) {
	float velocity = 128.;
	float x = m.x-t*velocity;
	float whirl = 16.*sin(.017*m.x-.93*t+m.y*.019);
	float roll = grit(vec2((m.x-t*56.)/1460.,m.y/780.));
	float y = m.y+whirl+roll*19.-.00064*m.x*m.x;
	float sheet = grit(vec2(x/1720.,y/156.));
	float fray = grit(vec2(x/1570.,(y+sheet*6.)/53.));
	float jet = grit(vec2(x/1820.,(y+sheet*4.)/46.));
	float thread = smoothstep(.087,.31,jet+fray*.50+sheet*.26);
	float fog = smoothstep(-.06,.32,sheet+fray*.19);
	float rake = smoothstep(-.01,.25,roll+sheet*.43);
	float veil = falloff(edge-19.+lump*24.,26.)*rake;
	float opacity = (.23*thread+.13*fog+.31*veil)*smoothstep(-2.,28.,edge);
	float bank = falloff(edge-5.+lump*13.,6.);
	opacity += bank*rake*.26;
	vec3 color = mix(vec3(.31,.66,.71),vec3(.95,1.,.94),clamp(thread+fog*.39+veil*.67,0.,1.));
	return vec4(color,opacity);
}

void fragment() {
	vec2 world = origin+UV*box;
	vec2 v = UV*box-pivot;
	vec2 m = vec2(dot(v,axis),dot(v,vec2(-axis.y,axis.x)));
	float d = length(m);
	float edge = reach-d;
	float lump = grit(world/vec2(428.,210.)+clock*.026);
	if(shape==3) {
		COLOR = gust(m,edge,clock,lump);
	} else {
		bool volley = shape==2;
		bool round_cut = shape==0;
		float travel = m.x;
		float end = span;
		float across = m.y;
		float seed = 0.;
		if(volley) {
			float step_radians = 2.*sweep/max(1.,count-1.);
			float a = atan(m.y,m.x+.0001);
			float slot = clamp(floor((a+sweep)/max(.001,step_radians)+.5),0.,count-1.);
			float cut = slot*step_radians-sweep;
			vec2 dir = vec2(cos(cut),sin(cut));
			travel = dot(m,dir);
			across = dot(m,vec2(-dir.y,dir.x));
			end = reach;
			seed = slot*13.3;
			edge = 10.-abs(across);
		} else if(round_cut) {
			travel = d;
			end = reach;
			across = atan(m.y,m.x+.0001)*reach;
		} else {
			edge = reach-distance(m,vec2(clamp(m.x,0.,span),0.));
		}

		vec2 uv = world/vec2(1280.,720.);
		vec3 floor_color = texture(plate,floor_uv(uv)).rgb;
		float albedo = dot(floor_color,vec3(.3,.6,.1));
		float phase = progress*.69 + progress*progress*.31;
		float last = smoothstep(.71,.99,progress);
		float blast = max(end,126.)*(phase-.09);
		float speed = phase*175.;
		float x = travel-speed+seed;
		vec2 terrain = world/vec2(156.,114.);
		float fissure = grit(terrain);
		float stones = grit(terrain*3.48);
		float swell = grit(vec2(x/618.,across/255.));
		float shred = grit(vec2(x/325.,across/49.));
		if(round_cut) {
			swell = grit(world/vec2(376.,191.)-phase*.085);
			shred = grit(world/vec2(236.,81.)-phase*.13);
		}
		float perspective = mix(.72,1.17,smoothstep(188.,644.,world.y));
		float bank = edge/perspective+lump*20.+fissure*10.+stones*4.;
		float burst = falloff(travel-blast+lump*33.,max(end*.153,45.));
		float hotter = .44+.17*phase+.40*burst+.16*last;
		float coals;
		float pressure;
		float smoke;
		float limit;
		float cavity;
		if(volley) {
			float w = across + swell*21.+shred*7.+stones*2.;
			float vein = falloff(w,1.3+2.4*burst);
			float bed = falloff(w+fissure*10.,5.9+4.*burst);
			float strip = smoothstep(-.14,.21,swell+shred*.46+fissure*.36);
			coals = vein*(.28+.78*strip)+bed*strip*.45;
			pressure = bed*(.51+.35*strip);
			smoke = falloff(w+12.*lump,18.)*(.49+shred+swell);
			cavity = falloff(w+2.,12.)*(.72-.43*strip);
			limit = smoothstep(6.,73.,travel)*(1.-smoothstep(end-53.,end+6.,travel));
		} else {
			// Compressed soil darkens just outside the pressure ridge.
			// Narrow jets of flame break from cracks in its brighter face.
			float earth = smoothstep(-.15,.23,swell+shred*.43+fissure*.62);
			float rip = falloff(bank-4.+shred*9.,2.1+1.3*burst);
			float ridge = falloff(bank-5.,10.+burst*6.);
			float crack = falloff(fissure+stones*.22+swell*.42,.024);
			float interior = smoothstep(-2.,12.,edge);
			float depth = round_cut ? smoothstep(.14,.91,travel/end) : .91;
			coals = (rip+ridge*.35)*(.17+earth)+crack*interior*depth*(.16+earth*.48);
			pressure = ridge*(.45+.53*earth)+interior*depth*earth*(.24+.32*burst);
			smoke = falloff(bank-12.,23.)*(.52+shred+swell)+interior*depth*.32;
			cavity = falloff(bank+3.,13.)*(.71-earth*.44)+interior*.24;
			limit = smoothstep(-23.,-4.,edge);
		}
		float ash = calm ? 0. : smoothstep(.25,.38,stones+fissure*.44+shred*.31);
		float blaze = (coals+pressure*ash)*hotter;
		vec3 soot = mix(vec3(.23,.046,.027),floor_color*.26,.36);
		vec3 ember = climate==0 ? vec3(.72,.19,.078) : vec3(.76,.19,.085);
		vec3 warm = mix(soot,ember,smoothstep(.17,.76,pressure*hotter+blaze*.42+smoke*.31));
		vec3 flame = mix(warm,vec3(.99,.59+.13*last,.31),smoothstep(.46,1.31,blaze));
		flame += min(.08,ash*blaze*.19);
		float weight = pressure*.63+smoke*.23+cavity*(.34+albedo*.59)+blaze*.53;
		float alpha = min(.86,weight*(.61+phase*.13))*limit;
		COLOR = vec4(flame,alpha*(round_cut ? .86 : 1.));
	}
	// Do not paint a path up the scenery or through the HUD.
	COLOR.a *= smoothstep(172.,239.,world.y)*(1.-smoothstep(643.,689.,world.y));
}
