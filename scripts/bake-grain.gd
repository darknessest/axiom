extends SceneTree
# Bake once in the editor toolchain. The device only loads a mipmapped texture.
func _initialize() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 4812
	noise.frequency = 0.016
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.fractal_octaves = 7
	noise.fractal_gain = 0.55
	var image := noise.get_seamless_image(2048,2048)
	var bytes := image.get_data()
	var rng := RandomNumberGenerator.new()
	rng.seed = 439
	for i in bytes.size():
		var speckle := rng.randf()
		var mineral := -65 if speckle<0.009 else (31 if speckle>0.984 else 0)
		bytes[i] = clampi(bytes[i]+rng.randi_range(-12,12)+mineral,0,255)
	image.set_data(2048,2048,false,Image.FORMAT_L8,bytes)
	quit(image.save_png("res://game/grain.png"))
