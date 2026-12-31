extends RefCounted

# Screen-space paths in a shared 32-unit square. Every law has its own silhouette.
const COLORS = [Color("5ce4f1"), Color("ffbf65"), Color("c29bff")]
const SCOPES = ["self", "object", "world"]
const HAND = [-7,14, -14,2, -14,0, -12,-1, -6,4, -6,-10, -5,-12, -3,-12, -2,-10, -2,-3,
	-2,-14, 0,-16, 2,-14, 2,-3, 2,-12, 4,-14, 6,-12, 6,-2, 6,-8, 8,-10, 10,-9, 10,5, 6,14, -7,14]

static func _path(ink:Control, p:Vector2, s:float, c:Color, points:Array, w:float=2.3) -> void:
	var line:=PackedVector2Array()
	for i in range(0,points.size(),2):
		line.append(p+s*Vector2(points[i],points[i+1]))
	ink.draw_polyline(line,c,maxf(1.2,w*s),true)

static func draw(ink:Control, id:String, p:Vector2, color:Color, radius:float=16.0) -> void:
	var s:=radius/16.0
	var w:=maxf(1.25,2.4*s)
	match id:
		"apply":
			ink.draw_arc(p+Vector2.DOWN*s,12*s,-PI*0.32,PI*1.32,32,color,w*1.25,true)
			_path(ink,p,s,color,[0,-15,0,1],3)
		"use": _path(ink,p,s,color,HAND,1.9)
		"Lift":
			_path(ink,p,s,color,[-13,3,0,-12,13,3,0,-2,-13,3])
			_path(ink,p,s,color,[-9,9,0,5,9,9])
		"Impulse":
			for i in 6:
				var d:=Vector2.from_angle(i*PI/3.)
				ink.draw_line(p+d*4*s,p+d*15*s,color,w,true)
				ink.draw_line(p+d*15*s,p+d.rotated(.41)*10*s,color,w,true)
		"Drift":
			for j in 3:
				var at:=p+Vector2(8,j*9-9)*s
				_path(ink,at,s,color,[-20,0,-4,0])
				ink.draw_arc(at,3.2*s,0,TAU,18,color,w,true)
		"jump":
			for y in [-5,5]: _path(ink,p,s,color,[-12,y+5,0,y-5,12,y+5],3)
		"hint":
			ink.draw_arc(p+Vector2.UP*5*s,9*s,PI*0.22,PI*0.78-TAU,32,color,w,true)
			_path(ink,p,s,color,[-7,1,-4,7,4,7,7,1])
			_path(ink,p,s,color,[-4,12,4,12],3)
		"pause","Stasis":
			for side in [-5,5]: _path(ink,p,s,color,[side,-10,side,10],4.3)
			if id=="Stasis": ink.draw_arc(p,15*s,0,TAU,32,color,w,true)
		"restart":
			ink.draw_arc(p,11*s,-2.8,2.4,32,color,w,true)
			_path(ink,p,s,color,[-11,-14,-11,-4,-1,-4])
		"self":
			ink.draw_arc(p+Vector2.UP*7*s,5*s,0,TAU,20,color,w,true)
			ink.draw_arc(p+Vector2.DOWN*13*s,10*s,PI,TAU,20,color,w,true)
		"object":
			_path(ink,p,s,color,[0,14,12,7,12,-7,0,-14,-12,-7,-12,7,0,14,0,0,12,-7])
			_path(ink,p,s,color,[-12,-7,0,0])
		"world":
			ink.draw_arc(p,13*s,0,TAU,28,color,w,true)
			_path(ink,p,s,color,[-13,0,13,0])
			_path(ink,p,s,color,[0,-13,-5,-6,-5,6,0,13,5,6,5,-6,0,-13])
		"Phase":
			_path(ink,p,s,color,[0,-15,0,-5])
			_path(ink,p,s,color,[0,5,0,15])
			_path(ink,p,s,color,[-15,0,14,0,7,-7])
			_path(ink,p,s,color,[14,0,7,7])
		"Reverse g":
			_path(ink,p,s,color,[-12,-14,12,-14])
			_path(ink,p,s,color,[-9,0,0,-9,9,0])
			_path(ink,p,s,color,[0,-9,0,14])
		"Low g":
			_path(ink,p,s,color,[-14,12,-11,2,-7,-6,-2,-10,3,-11,9,-8,14,-1])
			ink.draw_circle(p+Vector2(7,-9)*s,4*s,color,true,-1,true)
			_path(ink,p,s,color,[-16,14,-6,14])
		"k = 0","k = −1":
			_path(ink,p,s,color,[-12,0,14,0,6,-8],2.7)
			_path(ink,p,s,color,[14,0,6,8],2.7)
			if id=="k = −1": _path(ink,p,s,color,[-6,-8,2,0,-6,8],2.7)
			else: _path(ink,p,s,color,[-12,-8,-12,8],2.7)
		"Buoyant":
			_path(ink,p,s,color,[-8,-5,0,-13,8,-5])
			draw(ink,"object",p+Vector2.DOWN*6*s,color,10*s)
		"Mirror":
			_path(ink,p,s,color,[0,-15,0,15])
			for k in [-1,1]: _path(ink,p,s,color,[k*5,-10,k*5,10,k*15,10,k*5,-10])
		"Max norm":
			_path(ink,p,s,color,[-13,-13,13,-13,13,13,-13,13,-13,-13])
			ink.draw_arc(p,8*s,0,TAU,24,color,w,true)
		"π → 2":
			ink.draw_arc(p,13*s,0,TAU,32,color,w,true)
			_path(ink,p,s,color,[-8,-5,8,-5])
			_path(ink,p,s,color,[-3,-5,-4,5,-6,7])
			_path(ink,p,s,color,[4,-5,4,5,7,6])
		"Slow light":
			for j in 8:
				var ray:=Vector2.from_angle(j*PI/4)*s
				ink.draw_line(p+ray*10,p+ray*15,color,w,true)
			ink.draw_arc(p,6*s,0,TAU,24,color,w,true)
			for k in [-2,2]: _path(ink,p,s,color,[k,-3,k,3],2)
		"Area lift":
			ink.draw_arc(p,14*s,-0.5,4.35,32,color,w,true)
			_path(ink,p,s,color,[-10,-7,-5,-13,-12,-16])
			_path(ink,p,s,color,[-5,0,0,-5,5,0])
			_path(ink,p,s,color,[0,-5,0,7])
		"Gain":
			_path(ink,p,s,color,[-15,-4,-8,9,4,-12,12,9,16,-1])
			_path(ink,p,s,color,[-16,13,16,13])
			ink.draw_circle(p+Vector2(4,-11)*s,4*s,color,true,-1,true)
		"Echo":
			for i in 3:
				ink.draw_arc(p+Vector2(6-7*i,0)*s,9*s,-PI*0.63 if i else 0,PI*0.63-TAU if i else TAU,28,color,w,true)
		"Time slip":
			_path(ink,p,s,color,[-10,-13,10,-13,10,-9,-10,9,-10,13,10,13,10,9,-10,-9,-10,-13])
			_path(ink,p,s,color,[-5,10,5,10])
		"ok": _path(ink,p,s,color,[-12,0,-4,8,13,-9],3)
		"blocked":
			for k in [-1,1]: _path(ink,p,s,color,[-9,9*k,9,-9*k],3)
		"return":
			_path(ink,p,s,color,[12,-11,-11,-11,-5,-5])
			_path(ink,p,s,color,[-11,-11,-5,-16])
			_path(ink,p,s,color,[-12,10,11,10,5,4])
			_path(ink,p,s,color,[11,10,5,16])
