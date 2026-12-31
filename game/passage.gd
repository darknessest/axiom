extends Node3D
## A short tram run in a separate shaft hides the swap between streamed spaces.
const Batch=preload("res://game/structure.gd")
const Door=preload("res://game/threshold.gd")
const STEEL=Color("2d3942")
const FRAME=Color("191d22")
const COLD=Color("89def5")
const WARM=Color("ffc576")
const NOTES=[
	"The evacuation log lists thirty departures. Nobody reached the street.",
	"I found the first bird folded from a time card.",
	"Each desk has two shadows. One of them still moves.",
	"The steel remembers the last hand that touched it.",
	"We let the building write its own laws.",
	"It decided a person could be in two places.",
	"Someone has been working the night shift for eleven years.",
	"I copied my name into the empty column.",
	"Now I hear myself on the other side of the door.",
	"I left the windows open for them.",
	"Thirty came home. One stayed to turn out the lights."
]
var cam:=Camera3D.new()
var veil:=CanvasLayer.new()
var ink:=Control.new()
var wheels:Array[Node3D]=[]
var fill:=0.
var opacity:=0.
var line:=""
var tint:=Color("d8e6e9")
var _base:=Vector3(0,-270,0)
var _caption_font:Font

func _ready()->void:
	position=_base
	add_child(cam)
	cam.far=145
	add_child(veil)
	veil.layer=7
	veil.add_child(ink)
	ink.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink.draw.connect(_paint)
	_caption_font=ThemeDB.fallback_font
	hide()
	veil.hide()
	_build()

func _build()->void:
	var b:=Batch.new()
	# Glass service shaft with exposed rail spines and alternating light bays.
	for side in [-1,1]:
		b.block(Vector3(side*3.65,-2.62,-47),Vector3(.34,2.77,106.),FRAME,Batch.BRASS)
		b.block(Vector3(side*10,0,-47),Vector3(1.,26,106.),Color("ddc29d"),Batch.WINDOWS)
		b.block(Vector3(0,side*3.9,-47),Vector3(11.,.45,106.),STEEL,Batch.BRASS)
		b.block(Vector3(0,side*3.61,-47),Vector3(3.42,.09,106.),FRAME,Batch.BRASS)
		for j in [-1,1]:
			b.block(Vector3(1.48*side,3.54*j,-47),Vector3(.095,.06,106.),WARM,Batch.LIT)
			b.block(Vector3(3.39*side,1.26*j,-47),Vector3(.086,.042,106.),COLD,Batch.STRIP)
			b.block(Vector3(3.32*side,1.41*j,-47),Vector3(.26,.26,106.),STEEL,Batch.BRASS)
	for j in 17:
		for i in 12:
			var a:=Basis(Vector3.BACK,(i+.5)*TAU/12.)
			var p:=a.y*3.23-Vector3.BACK*(j*6.)
			b.block(p,Vector3(1.8,.51,.73),STEEL,Batch.BRASS,a)
			b.block(p+Vector3.BACK*.39,Vector3(1.69,.048,.045),WARM if i%3==0 else COLD,Batch.LIT,a)
			b.block(p-a.y*.26,Vector3(.55,.14,1.01),FRAME,Batch.BRASS,a)
			if i%2==0:
				b.block(p-a.y*.28+Vector3.BACK*.54,Vector3(.31,.09,.04),WARM,Batch.LIT,a)
	b.finish(self)
	for j in 4:
		var wheel:=Node3D.new()
		add_child(wheel)
		wheels.append(wheel)
		wheel.position.z=-14.0-j*20
		var m:=Batch.new()
		for i in 9:
			var a:=Basis(Vector3.BACK,i*TAU/9)
			m.block(a.y*2.52,Vector3(1.76,.46,.54),FRAME,Batch.BRASS,a)
			m.block(a.y*2.43+Vector3.BACK*.28,Vector3(1.48,.045,.02),WARM,Batch.LIT,a)
		m.finish(wheel)
	var end:=Door.new()
	add_child(end)
	end.position.z=-97
	end.scale=Vector3.ONE*2.1
	end.build(COLD,true)

func begin(sentence:String)->void:
	show()
	veil.show()
	cam.position=Vector3.ZERO
	line=sentence
	fill=0.
	opacity=0.
	ink.queue_redraw()

func sample(f:float)->void:
	# Two short exposures on either side of the actual perspective travel.
	var t:=clampf((f-.108)/.782,0.,1.)
	fill=maxf(1.-smoothstep(.0,.105,absf(f-.108)),1.-smoothstep(.0,.108,absf(f-.89)))
	opacity=smoothstep(.04,.165,f)*(1.-smoothstep(.84,.98,f))
	cam.position=Vector3(.26*sin(t*TAU),.17*sin(t*PI),-95.*t)
	cam.rotation.z=.049*sin(t*TAU)
	cam.fov=74.+17.*sin(PI*t)
	for i in wheels.size():
		wheels[i].rotation.z=(t*2.2+i*.45)*(-1 if i%2 else 1)
	ink.queue_redraw()

func finish()->void:
	hide()
	veil.hide()
	line=""

func _paint()->void:
	var sz:=get_viewport().get_visible_rect().size
	if fill>.001: ink.draw_rect(Rect2(Vector2.ZERO,sz),Color(tint,fill))
	if line=="" or opacity<.01: return
	var px:=clampi(roundi(minf(sz.x/49.,sz.y/23.)),16,46)
	var w:=_caption_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	if w>sz.x*.82:
		px=maxi(13,int(px*sz.x*.82/w))
		w=_caption_font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var point:=Vector2((sz.x-w)*.5,sz.y*.8)
	ink.draw_rect(Rect2(point-Vector2(px*.69,px*1.3),Vector2(w+px*1.38,px*1.84)),Color(.019,.032,.044,.79*opacity))
	ink.draw_string(_caption_font,point,line,HORIZONTAL_ALIGNMENT_LEFT,-1,px,Color(1.,.959,.86,opacity))
