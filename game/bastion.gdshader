shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

// Metre-scaled, packed cast formwork, runoff and aggregate samples.
// All lit surfaces, planar glazing and their distant silhouettes render in one pass.
uniform sampler2D cast : repeat_enable, filter_linear_mipmap;
uniform vec3 sun;
uniform vec3 mist;
uniform vec3 flag;
uniform float angle;
uniform float seed;
uniform float finish;
uniform float exposure;
uniform int axiom;
varying vec3 world;
varying vec3 pigment;
varying vec3 face;

float band(float x, float r, float fade) {
	return 1.0 - smoothstep(r, r + fade, abs(x));
}

float hash(vec2 p) {
	vec3 v = fract(vec3(p.xyx)*vec3(.1231,.11369,.13787));
	v += dot(v,v.yzx + 19.19);
	return fract((v.x+v.z)*v.y);
}

void vertex(){
	face = NORMAL;
	pigment = COLOR.rgb;
	// Banners pivot from their suspension rails. Dust and fragments drift
	// at several different rates when the chamber's local time slows.
	float t = TIME*(axiom == 6 ? 0.25 : 1.);
	if (UV2.x>2.5 && UV2.x<3.5) {
		VERTEX.z+=.13*UV2.y*sin(t*.71+UV.x*2.7+UV.y*.54)+.028*sin(21.*UV.x-.45*t);
	}
	if (UV2.x>6.5 && UV2.x<7.5) {
		VERTEX.y+=sin(.33*t+UV2.y)*.45;
	}
	if (UV2.x>7.5 && UV2.x<8.5) {
		VERTEX+=.67*sin(t*vec3(.68,.92,.44)+UV2.y);
	}
	if (UV2.y>250.) {
		// Hoist motors brake at each end of the run.
		VERTEX.y+=10.5*sin(t*.17+UV2.y-300.);
	} else if (UV2.y>180.) {
		// Turbine blades rotate around their respective intake axes.
		float r=t*.41;
		mat2 spin=mat2(vec2(cos(r),-sin(r)),vec2(sin(r),cos(r)));
		vec2 pivot=vec2(0.,UV2.y-200.);
		VERTEX.xz=pivot+spin*(VERTEX.xz-pivot);
		face.xz=spin*face.xz;
	}
	world=VERTEX;
}

void fragment() {
	float kind=UV2.x;
	vec3 d=CAMERA_POSITION_WORLD-world;
	float depth=length(d);
	vec3 viewdir=d/max(depth,0.001);
	vec2 side=abs(world.xz);
	vec3 ray=normalize(vec3(-.69,.83,-.35+angle*.57));
	float direct=max(dot(face,ray),0.);
	float aperture=world.z+angle*world.x+(.48-angle*.13)*world.y+seed;
	float slit=mod(aperture,8.75)-4.375;
	float beam=band(slit,2.1,.55)*(1.-.91*band(slit+.62,.14,.12));
	float beam2=band(slit-1.42,.022,.09);
	float cleft=smoothstep(-7.3,1.,world.z-world.x*.28);
	float wall_lux=.19+.36*beam*cleft;
	vec3 out_color=pigment;
	if(kind>5.5 && kind<6.5) {
		float dawn=clamp(.65-viewdir.y*.44-viewdir.x*.29,0.,1.);
		out_color=mix(mist*.58, sun*1.35,dawn);
	} else if (kind>4.5 && kind<5.5) {
		// Rooms behind a facade have their own blinds, light tubes, dark
		// columns and shallow parallax. Geometry supplies the main framing.
		vec2 pane=UV/vec2(1.47,3.8);
		vec2 cell=floor(pane);
		vec2 window=fract(pane);
		float light=hash(vec2(floor(cell.x/3.),cell.y));
		float slat=mix(.28,.95,hash(cell));
		float glazing=step(.025,window.x)*step(.027,window.y);
		vec2 plane=vec2(dot(viewdir,cross(face,vec3(0.,1.,0.))), viewdir.y);
		vec2 back=fract(pane-.39*plane);
		float pier=1.-.90*band(back.x-.49,.045,.02);
		float lamp=band(back.y-.75,.022,.012)*band(back.x-.52,.30,.05);
		float blinds=mix(.41+.16*cos(window.y*121.),1.,step(1.-window.y,slat));
		float lit=step(.51,light)*(.21+.46*light);
		float outage=.7+.3*smoothstep(-.4,.1,sin(TIME*1.13+light*31.));
		lit*=mix(1.,outage,step(.91,light));
		vec3 interior=sun*(.07+.33*back.y+lamp*.79)*lit*pier*blinds;
		vec3 reflected=mix(mist,sun,window.y)*(.08+.27*pow(1.-abs(dot(face,viewdir)),3.));
		out_color=(reflected+interior)*glazing+vec3(.012,.017,.021);
	} else if (kind>3.5 && kind<4.5) {
		out_color=pigment*1.26;
	} else if (kind>2.5 && kind<3.5) {
		float fold=sin(21.*UV.x+.38*UV.y)+.68*sin(12.*UV.x-.38*UV.y);
		vec2 banner=UV;
		banner.x+=fold*.012;
		vec3 thread=texture(cast,UV*.37).rgb;
		out_color*=((.64+.16*fold+.36*thread.r)*(.23+.81*smoothstep(-.4,.62,UV2.y)));
		out_color+=band(UV2.y-.94,.001,.002)*sun*.78;
	} else if (kind>7.5) {
		out_color*=.4+beam*.65;
	} else {
		bool slab=kind>1.5 && kind<2.5;
		bool cement=kind>.5 && kind<1.5 || kind>6.5;
		vec3 tex=texture(cast,UV*.215).rgb-.5;
		vec3 broad=texture(cast,UV*.055).rgb-.5;
		// The panel seam has a dark cut and a small lit reveal.
		vec2 tile=UV/(slab?vec2(1.62,2.44):vec2(2.28,1.14));
		vec2 local=abs(fract(tile)-.5);
		vec2 fw=clamp(fwidth(tile),vec2(.0001),vec2(.30));
		vec2 joint=smoothstep(vec2(.493)-fw,vec2(.5),local);
		float seam=max(joint.x,joint.y)*min(1.,.006/max(fw.x,fw.y));
		float spec=clamp(1.-abs(dot(viewdir,face)),0.,1.);
		float form=hash(floor(tile));
		if (slab) {
			float border=min(9.-side.x,13.-side.y);
			float ash=1.+0.67*tex.b+.49*broad.b+.15*broad.r+.053*(form-.5);
			float lightwell=band(world.x+2.7,.0,7.85)*(.54+.46*cleft);
			float raking=beam*(1.-beam2)*(.73+.32*tex.r);
			vec3 indirect=.19*mist+vec3(.14,.15,.17);
			out_color*=ash*(indirect+sun*exposure*lightwell*(.125+raking*.78));
			// Puddled specular response at grazing angles. Intersect the
			// reflected eye with the three exposed faces and project their
			// silhouette and light into a rough reflection.
			vec2 delta=vec2(broad.r*.65+tex.r*.34,tex.b*.31+broad.g*.63);
			vec3 reflected=vec3(0.);
			float tx=(11.+world.x*sign(d.x))/max(.001,abs(d.x));
			float rz=world.z-d.z*tx+delta.x;
			float h=d.y*tx+delta.y;
			float slot=mod(rz+3.,6.)-3.;
			float sky=band(h-8.,3.2,3.8)*(1.-.69*band(slot,.51,.52));
			reflected+=sun*sky*band(rz,.0,32.)*.42;
			float tz=(13.+world.z*sign(d.z))/max(.001,abs(d.z));
			h=d.y*tz+delta.y;
			float rx=abs(world.x-d.x*tz+delta.x);
			reflected+=sun*band(rx-5.8,.56,1.9)*band(h-6.,4.,4.)*.52;
			reflected+=flag*band(rx-3.98,.65,1.4)*band(h-5.,3.,5.)*.43;
			reflected+=vec3(.43,.72,.83)*band(rx,1.,1.4)*band(h-2.,1.55,3.3)*.51;
			float polish=clamp(.6+.67*tex.b+.93*broad.b,.03,1.);
			out_color+=(reflected+.066*mist)*spec*spec*(.28+polish);
			out_color+=.65*sun*band(slit-1.82,.08,.23)*lightwell*polish;
			out_color*=.33+.67*smoothstep(0.,1.15,border);
			float railcast=band(side.x-8.31,.026,.057);
			railcast+=band(side.x-8.61,.011,.035);
			out_color*=1.-.53*railcast;
			// Inset rainscreen drainage and brass expansion strips.
			float grating=band(side.x-8.16,.11,.015);
			float grid=step(.54,fract(UV.y*10.));
			out_color=mix(out_color,vec3(.035,.045,.054)+.076*grid,grating);
			out_color+=vec3(.29,.215,.131)*band(side.x-7.87,.01,.014);
			out_color*=1.-.52*seam;
			if (finish>.5 && finish<1.5) {
				// Replace every third panel with brushed steel and machine rivets.
				float strip=band(side.x-6.25,.285,.025)+band(side.x-3.15,.135,.022);
				float rivet=length(vec2((side.x-6.43),mod(world.z,.82)-.41));
				out_color*=vec3(.81,.87,.94)+strip*(.25+broad.g*.33)-band(rivet,.027,.02)*.39;
				out_color+=band(side.x-6.13,.027,.023)*vec3(.26,.17,.044);
			} else if(finish>1.5) {
				// Dark folded slate, paired bright edging and a shallow reflecting pool.
				out_color*=vec3(.62,.67,.68)*(1.+broad.b*.31);
				out_color+=polish*.17*reflected;
				out_color+=flag*band(side.x-6.91,.039,.037)*.65;
				out_color+=sun*band(side.x-6.72,.012,.027)*.38;
			}
		} else {
			float h=world.y;
			float base=mix(1.,.34+.66*smoothstep(0.,1.9,h),float(h>=0.));
			float arch_occlusion=1.-.44*band(h-3.75,.0,1.2)*smoothstep(8.,13.,side.x);
			float f=clamp(.5+.5*face.y,0.,1.);
			float sunlit=direct*wall_lux+(.05+direct*.29)*step(6.,h);
			vec3 bounce=mix(mist*.12,mist*.39+vec3(.11,.11,.10),f);
			bounce+=(sun*.15+flag*.19)*band(side.x-4.1,.33,1.8)*band(world.z+12.9,.2,2.4);
			out_color*=base*arch_occlusion*(bounce+sun*(.14+sunlit)*exposure);
			if (cement) {
				float tie=length((local-vec2(.36,.29))*vec2(2.,1.));
				float aa=clamp(fwidth(tie),.003,.048);
				float hole=band(tie,.014,aa)*min(1.,.02/aa);
				float surface=1.+.69*tex.r+.45*tex.g+.35*broad.g+.082*(form-.5);
				surface*=1.-.42*seam-.68*hole;
				out_color*=clamp(surface,.18,1.56);
				out_color+=sun*spec*spec*spec*.08*(1.+tex.g);
			} else {
				vec3 highlight=mix(mist,sun,abs(face.y))*.085;
				out_color*=1.+.47*tex.g+.33*broad.r;
				out_color+=highlight*spec*spec*(.6+tex.r);
			}
		}
	}
	float veil=1.-exp2(-.031*depth);
	float fall=1.-smoothstep(-15.,-1.,world.y);
	float glow=band(world.x+10.,1.2,12.)*band(world.z+6.,.2,27.)*smoothstep(.0,24.,world.y);
	float aureole=smoothstep(.70,1.,dot(-viewdir,ray));
	vec3 air=mix(mist, sun, .36*glow+.31*aureole);
	air*=.66+.11*sin(seed)+.31*smoothstep(1.,38.,world.y);
	if (kind<5.5 || kind>6.5) {
		out_color=mix(out_color,air,clamp(veil*.9+.54*fall,0.,1.));
		out_color+=sun*(.26*glow+.32*aureole)*veil;
		out_color+=sun*beam*veil*.08*cleft;
		float dustcone=band(world.x+9.,1.2,5.8)*band(slit,1.67,.66);
		out_color+=sun*dustcone*veil*.32;
		out_color+=sun*pow(1.-abs(viewdir.y),4.)*.062*veil;
	}
	// Subtle contrast curve with a cool toe.
	out_color=max(vec3(.006,.009,.014),out_color*1.11-vec3(.033,.029,.022));
    // Change the visible laws of the room without sampling a second framebuffer.
    if (axiom == 1) {
        // A metric grid continues up the walls.
        vec2 cell = abs(fract(UV) - 0.5);
        vec2 fw = clamp(fwidth(UV), vec2(0.002), vec2(0.085));
        vec2 lines = smoothstep(vec2(0.50)-fw, vec2(0.502), cell);
        float mark = max(lines.x, lines.y);
        float fade = 1.0 - smoothstep(5.5, 18.0, depth);
        out_color = out_color*vec3(0.78,1.05,1.08) + mark*fade*vec3(0.02,0.18,0.19);
    } else if (axiom == 2) {
        // A family of Cassini ovals to signal the changed circumference rule.
        vec2 plane = world.xz + vec2(0.0, world.y);
        vec2 shift = vec2(4.0, 0.0);
        float lobe = length(plane - shift) * length(plane + shift);
        float curve = sqrt(lobe);
        float dr = clamp(fwidth(curve), 0.009, 0.23);
        float isoline = band(fract(curve * 0.5 + 0.5)-0.5,0.002,dr);
        out_color = out_color*vec3(1.09,0.97,0.84) + isoline*vec3(0.098,0.059,0.16);
    } else if (axiom == 3) {
        // Doppler tint progresses from red to blue through the hall.
        float shift = 0.5 + 0.5*sin(0.39*world.z + 1.32*TIME);
        vec3 tint = mix(vec3(1.48,0.69,0.55),vec3(0.52,0.92,1.76),shift);
        float strength = smoothstep(0.04,0.82,length(out_color));
        out_color *= mix(vec3(1.0), tint, strength);
    } else if (axiom == 4) {
        // A climbing contour wraps around the shaft. Tick marks are one metre apart.
        float wall = smoothstep(0.02, 0.6, world.y);
        float tick = band(fract(world.y + 0.5)-0.5, 0.008, 0.03);
        float lift = band(fract(0.125*world.y - 0.17*TIME)-0.5, 0.01, 0.10);
        out_color *= vec3(0.87,1.05,0.94);
        out_color += wall * (0.18*tick + 0.25*lift) * vec3(0.65,1.0,0.54);
    } else if (axiom == 5) {
        // Colour leaves the architecture while the puzzle apparatus stays vivid.
        float mono = dot(out_color,vec3(0.299,0.587,0.114));
        out_color = mix(out_color,vec3(0.68,0.91,1.09)*mono,0.91);
    } else if (axiom == 6) {
        // Two afterimages follow each passing band of light.
        float phase = fract(world.z * 0.047 + TIME * 0.19);
        float echo = band(phase-0.65,0.008,0.072) + 0.52*band(phase-0.47,0.006,0.058)
                   + 0.27*band(phase-0.29,0.004,0.048);
        out_color += echo * vec3(0.22,0.13,0.04);
    }
    ALBEDO = OUTPUT_IS_SRGB ? out_color : pow(max(out_color, vec3(0.0)), vec3(2.2));
}
