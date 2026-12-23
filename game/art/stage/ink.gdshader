shader_type canvas_item;
render_mode unshaded;

// shape 0 stamp, 1 charge, 2 flying darts, 3 directional wind.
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

float stripe(float d,float width) {
	return 1.0-smoothstep(width*.32,width,abs(d));
}

void fragment() {
	vec2 v = UV*box-pivot;
	vec2 m = vec2(dot(v,axis),dot(v,vec2(-axis.y,axis.x)));
	float dist = length(m);
	float a = atan(m.y,m.x+0.00001);
	float noise = texture(grain,v/vec2(93.,80.)).r-.5;
	float scratch = texture(grain,m/vec2(150.,13.)).r-.5;
	float edge = reach-dist;
	if(shape==3) {
		// Long pale gusts with a taper and a hooked leading edge. Motion
		// follows the gameplay force with no change to the disc's extent.
		float across=m.y+7.*sin(m.x*.021+clock*1.8);
		float lane=floor(across/72.+.5);
		float x=fract(m.x/302.-clock*.35+sin(lane*3.72)*.48);
		float local=across-lane*72.;
		float y=local-10.*sin(x*6.28318);
		float tip=1.-smoothstep(.82,.86,x);
		float trail=smoothstep(.07,.76,x)*tip;
		float line=stripe(y+scratch*3.,1.+x*5.)*trail;
		float cut=stripe(y-5.-noise*2.,1.+x*1.2)*trail;
		vec2 curl=vec2((x-.787)*302.,local+19.);
		float theta=atan(curl.y,curl.x+.0001);
		float whorl=stripe(length(curl)-(8.+theta*1.72),1.05+smoothstep(-3.,.65,theta)*1.28);
		float hook=stripe((x-.855)*156.+abs(y)*.69,3.)*(1.-smoothstep(4.,12.,abs(y)))*.81;
		float rim=stripe(edge-1.+noise*1.7,2.4);
		float brush = .5+.5*sin(a*4.+clock*1.4);
		float roll = stripe(edge-9.+noise*8.,4.)*smoothstep(.15,1.,brush);
		float streak=max(max(line,hook),max(cut*.87,whorl*.69))*smoothstep(5.,49.,edge);
		float shade = smoothstep(-1.,19.,edge)*(.14+scratch*.17);
		vec3 cold = mix(vec3(.11,.37,.42),vec3(.78,1.,.93),max(streak*1.8,rim));
		COLOR = vec4(cold,clamp(shade+streak*.74+rim*(.27+brush*.44)+roll*.55,0.,.96));
	} else {
		float filigree = a*4.-clock;
		float ray = 0.;
		if(shape==1){
			edge=reach-distance(m,vec2(clamp(m.x,0.,span),0.));
			float x=clamp(m.x/max(span,1.),0.,1.);
			filigree = x*9.+clock;
			float f=abs(m.y)/max(reach,1.);
			ray = stripe(m.x-progress*span+abs(m.y)*.85,3.6)*(1.-smoothstep(.2,.67,f));
			ray += stripe(m.y-3.*scratch,2.6)*(1.-smoothstep(progress-.1,progress+.06,x));
		} else if(shape==2){
			float wedge = (sweep-abs(a))*dist;
			edge=min(edge,wedge);
			float j=(a+sweep)/max(2.*sweep,.01)*(count-1.);
			float deviation=abs(fract(j+.5)-.5)*2.*sweep*dist/max(1.,count-1.);
			float extent = 1.-smoothstep(progress*reach-5.,progress*reach+45.,dist);
			ray = stripe(deviation,1.88)*(0.45+.51*extent);
		} else {
			ray=stripe((1.-progress)*reach-edge+noise*4.,3.8)*(.42+.23*sin(a*3.+clock));
			float motif = fract((a/6.283185+.5)*8.+.5)-.5;
			ray += stripe(edge-9.+abs(motif)*58.,2.6)*(1.-smoothstep(.09,.19,abs(motif)));
		}
		float pulse = smoothstep(.68,1.,progress);
		float inside = smoothstep(-.6,1.,edge);
		float scallop=.5+.5*cos(filigree+noise);
		float nib = stripe(edge-1.+noise*.75,2.5);
		float inner = stripe(edge-6.-scallop*2.+noise*4.,1.5+scallop*2.);
		float burn = exp(-abs(edge)*.070);
		float ink = stripe(edge+1.,4.2);
		float feather = clamp(.56*burn+noise*.27+scratch*.2,0.,1.);
		float gold = clamp(max(ray*inside,inner*.66)+nib*(.52+pulse*.45)+feather*.24,0.,1.);
		vec3 vermilion = mix(vec3(.57,.026,.013),vec3(1.,.18,.015),clamp(pulse+feather,0.,1.));
		vec3 pigment = mix(vermilion,vec3(.23,.046,.055),ink*.87);
		pigment = mix(pigment,vec3(1.,.81+.13*pulse,.48),gold);
		float glaze = shape==2 ? mix(.85,.68,progress) : 1.;
		float opacity = inside*(.22+progress*.14+pulse*.16+feather*.54)*glaze+gold*.76+ink*.68+burn*.15;
		COLOR=vec4(pigment,min(opacity,.98));
	}
	// The top border is never walkable. Keep lettering clear when a
	// distant fan continues past the rail and beneath the title.
	vec2 canvas = origin + UV*box;
	float title = max(smoothstep(922.,991.,canvas.x),1.-smoothstep(284.,341.,canvas.x));
	COLOR.a *= 1.-title*(1.-smoothstep(52.,99.,canvas.y))*.88;
}
