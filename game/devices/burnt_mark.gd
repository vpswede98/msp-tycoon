class_name BurntMark
extends Node3D
## Soot round a socket that lightning came in by: most of it over the opening, where the heat went up. It lies on the thing itself, so it is still there when the cable has been pulled out.

const FACE := Vector2(0.034, 0.030)
const ON_TOP := Vector3(0.050, 0.030, 0.044)  ## how far it reaches over the case
const PIXELS := 64

static var _soot: StandardMaterial3D
static var _cloud: ImageTexture


## `mouth` is the opening of the socket in the world, with z out of it.
func lie_round(mouth: Transform3D) -> void:
	global_transform = Transform3D(mouth.basis.orthonormalized(), mouth.origin)
	# The tab of a plug can be up or down. Heat only goes up.
	if global_basis.y.y < 0.0:
		global_basis = global_basis * Basis(Vector3(0, 0, 1), PI)
	_quad(FACE, Transform3D(Basis.IDENTITY, Vector3(0, 0.004, 0.0012)))
	# And over the edge, on whatever is above the socket.
	var top := Decal.new()
	top.size = ON_TOP
	top.texture_albedo = _cloud
	top.upper_fade = 0.2
	top.lower_fade = 0.2
	top.normal_fade = 0.5
	add_child(top)
	top.position = Vector3(0, 0.018, -0.006)


func _quad(size: Vector2, at: Transform3D) -> void:
	var quad := QuadMesh.new()
	quad.size = size
	quad.material = _material()
	var part := MeshInstance3D.new()
	part.mesh = quad
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	part.transform = at


static func _material() -> StandardMaterial3D:
	if _soot != null:
		return _soot
	var grain := FastNoiseLite.new()
	grain.seed = 11
	grain.frequency = 0.07
	var image := Image.create(PIXELS, PIXELS, false, Image.FORMAT_RGBA8)
	for y: int in PIXELS:
		for x: int in PIXELS:
			var at := Vector2(float(x) / float(PIXELS - 1) * 2.0 - 1.0, float(y) / float(PIXELS - 1) * 2.0 - 1.0)
			# Uneven tongues, longer over the opening than under it.
			var tongue: float = grain.get_noise_2d(atan2(at.y, at.x) * 60.0, 3.0) * 0.30 + grain.get_noise_2d(float(x) * 3.0, float(y) * 3.0) * 0.18
			var far: float = Vector2(at.x * 1.15, (at.y + 0.12) * (0.92 if at.y < 0.0 else 1.5)).length() + tongue
			image.set_pixel(x, y, Color(0.022, 0.018, 0.015, smoothstep(0.98, 0.38, far) * 0.94))
	image.generate_mipmaps()
	_soot = StandardMaterial3D.new()
	_cloud = ImageTexture.create_from_image(image)
	_soot.albedo_texture = _cloud
	_soot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_soot.roughness = 1.0
	_soot.metallic_specular = 0.1
	_soot.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _soot
