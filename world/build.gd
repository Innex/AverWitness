class_name Build
extends RefCounted
## Greybox construction helpers. Every level builds its placeholder geometry
## with these so blockout can later be swapped for real art scene-by-scene.

const LAYER_WORLD := 1
const LAYER_PLAYER := 1 << 1
const LAYER_ENEMY := 1 << 2
const LAYER_INTERACT := 1 << 3

const WATER_SHADER := """
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
uniform vec4 deep : source_color = vec4(0.04, 0.12, 0.18, 1.0);
uniform vec4 light : source_color = vec4(0.12, 0.28, 0.33, 1.0);
uniform vec2 flow = vec2(0.0, 0.0);
uniform float choppiness = 1.0;
void fragment() {
	vec3 w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 p = w.xz + flow * TIME;
	float n = sin(p.x * 0.35 + TIME * 0.9 * choppiness) * 0.5
		+ sin(p.y * 0.27 - TIME * 0.7 * choppiness) * 0.5
		+ sin((p.x + p.y) * 0.9 + TIME * 1.7 * choppiness) * 0.25;
	n = n * 0.5 + 0.5;
	ALBEDO = mix(deep.rgb, light.rgb, n * 0.6);
	ROUGHNESS = 0.15;
	SPECULAR = 0.6;
	NORMAL = normalize(NORMAL + vec3(sin(p.x * 1.3 + TIME) * 0.08 * choppiness, 0.0, cos(p.y * 1.1 + TIME) * 0.08 * choppiness));
}
"""


static func mat(color: Color, emission := 0.0, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.9
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = Color(color.r, color.g, color.b)
		m.emission_energy_multiplier = emission
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


# --- Assets (res://assets, fetched by tools/fetch_assets.py) -----------------

const ASSETS := "res://assets/"
const VFX := "res://assets/vfx/"
static var _tex_cache := {}
static var _scene_cache := {}


## PBR material from assets/textures/<name>/. World-space triplanar mapping by
## default, so boxes and cylinders of any size tile correctly. `scale` = tiles per metre.
static func tex_mat(name: String, scale := 0.5, tint := Color.WHITE, triplanar := true) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [name, scale, tint, triplanar]
	if _tex_cache.has(key):
		return _tex_cache[key]
	var dir := ASSETS + "textures/" + name + "/"
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	var a := _first(dir, ["albedo.jpg", "albedo.png"])
	if a:
		m.albedo_texture = a
	var n := _first(dir, ["normal.jpg", "normal.png"])
	if n:
		m.normal_enabled = true
		m.normal_texture = n
	var r := _first(dir, ["rough.jpg", "rough.png"])
	if r:
		m.roughness_texture = r
		m.roughness = 1.0
	else:
		m.roughness = 0.85
	if triplanar:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE * scale
	else:
		m.uv1_scale = Vector3.ONE * scale
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_tex_cache[key] = m
	return m


static func _first(dir: String, files: Array) -> Texture2D:
	for f in files:
		if ResourceLoader.exists(dir + f):
			return load(dir + f)
	return null


## Apply a material to every MeshInstance3D under `node` (e.g. a Build.box()).
static func skin(node: Node, material: Material) -> Node:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	for c in node.get_children():
		skin(c, material)
	return node


## Instance a Poly Haven model from assets/models/<name>/<name>.gltf.
## collide: "" (none), "box" (one box from the model's bounds) or "mesh" (exact, static only).
static func model(parent: Node, name: String, pos: Vector3, rot_deg := Vector3.ZERO, scale := 1.0, collide := "") -> Node3D:
	var path := ASSETS + "models/%s/%s.gltf" % [name, name]
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path) if ResourceLoader.exists(path) else null
	var ps: PackedScene = _scene_cache[path]
	var inst: Node3D
	if ps:
		inst = ps.instantiate()
	else:
		push_warning("Missing model %s - run tools/fetch_assets.py" % name)
		inst = Node3D.new()
		box(inst, Vector3.ONE, Vector3(0, 0.5, 0), Color(1, 0, 1), false)
	var root := Node3D.new()
	root.name = name
	root.add_child(inst)
	root.position = pos
	root.rotation_degrees = rot_deg
	root.scale = Vector3.ONE * scale
	parent.add_child(root)
	_shadows(inst)
	if collide == "box":
		var aabb := model_aabb(inst)
		var body := StaticBody3D.new()
		body.collision_layer = LAYER_WORLD
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = aabb.size
		cs.shape = sh
		cs.position = aabb.get_center()
		body.add_child(cs)
		root.add_child(body)
	elif collide == "mesh":
		for mi in _meshes(inst):
			mi.create_trimesh_collision()
			for c in mi.get_children():
				if c is StaticBody3D:
					c.collision_layer = LAYER_WORLD
	return root


## Local-space bounds of everything visual under `node`.
static func model_aabb(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	var inv := node.global_transform.affine_inverse() if node.is_inside_tree() else Transform3D.IDENTITY
	for mi in _meshes(node):
		var xf: Transform3D = (inv * mi.global_transform) if node.is_inside_tree() else mi.transform
		var b: AABB = xf * mi.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


static func _meshes(node: Node) -> Array[MeshInstance3D]:
	var arr: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		arr.append(node)
	for c in node.get_children():
		arr.append_array(_meshes(c))
	return arr


static func _shadows(node: Node) -> void:
	for mi in _meshes(node):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Replace an environment's procedural sky with an HDRI panorama from assets/hdri/.
static func hdri_sky(env_refs: Dictionary, name: String, energy := 1.0, rotation_deg := 0.0) -> void:
	var path := ASSETS + "hdri/%s.hdr" % name
	if not ResourceLoader.exists(path):
		push_warning("Missing HDRI %s" % name)
		return
	var pano := PanoramaSkyMaterial.new()
	pano.panorama = load(path)
	pano.energy_multiplier = energy
	var env: Environment = env_refs["env"]
	env.sky.sky_material = pano
	env.sky_rotation = Vector3(0, deg_to_rad(rotation_deg), 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env_refs["pano"] = pano


static func _body(parent: Node, shape: Shape3D, mesh: Mesh, pos: Vector3, color: Color, solid: bool, rot_deg: Vector3) -> Node3D:
	var root: Node3D
	if solid:
		var body := StaticBody3D.new()
		body.collision_layer = LAYER_WORLD
		var cs := CollisionShape3D.new()
		cs.shape = shape
		body.add_child(cs)
		root = body
	else:
		root = Node3D.new()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(color)
	root.add_child(mi)
	root.position = pos
	root.rotation_degrees = rot_deg
	parent.add_child(root)
	return root


static func box(parent: Node, size: Vector3, pos: Vector3, color: Color, solid := true, rot_deg := Vector3.ZERO) -> Node3D:
	var sh := BoxShape3D.new()
	sh.size = size
	var m := BoxMesh.new()
	m.size = size
	return _body(parent, sh, m, pos, color, solid, rot_deg)


static func cylinder(parent: Node, radius: float, height: float, pos: Vector3, color: Color, solid := true, top_radius := -1.0, rot_deg := Vector3.ZERO, sides := 16) -> Node3D:
	var sh := CylinderShape3D.new()
	sh.radius = radius
	sh.height = height
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top_radius < 0.0 else top_radius
	m.height = height
	m.radial_segments = sides
	return _body(parent, sh, m, pos, color, solid, rot_deg)


static func sphere(parent: Node, radius: float, pos: Vector3, color: Color, solid := true, scale := Vector3.ONE) -> Node3D:
	var sh := SphereShape3D.new()
	sh.radius = radius * maxf(scale.x, maxf(scale.y, scale.z))
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 12
	m.rings = 6
	var n := _body(parent, sh, m, pos, color, solid, Vector3.ZERO)
	for c in n.get_children():
		if c is MeshInstance3D:
			c.scale = scale
	return n


## Invisible collision wall.
static func wall(parent: Node, size: Vector3, pos: Vector3, rot_deg := Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	body.position = pos
	body.rotation_degrees = rot_deg
	parent.add_child(body)
	return body


static func environment(parent: Node, opts: Dictionary) -> Dictionary:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = opts.get("sky_top", Color(0.35, 0.5, 0.7))
	sky_mat.sky_horizon_color = opts.get("sky_horizon", Color(0.7, 0.72, 0.75))
	sky_mat.ground_horizon_color = opts.get("sky_horizon", Color(0.7, 0.72, 0.75))
	sky_mat.ground_bottom_color = opts.get("ground_bottom", Color(0.08, 0.1, 0.12))
	sky_mat.sun_angle_max = 30.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = opts.get("ambient", 0.8)
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = opts.get("fog_color", Color(0.6, 0.65, 0.7))
	env.fog_density = opts.get("fog_density", 0.004)
	env.fog_sky_affect = opts.get("fog_sky_affect", 0.3)
	env.glow_enabled = true
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = opts.get("sun_color", Color(1, 0.95, 0.85))
	sun.light_energy = opts.get("sun_energy", 1.0)
	sun.rotation_degrees = opts.get("sun_rot", Vector3(-45, 30, 0))
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	parent.add_child(sun)
	return {"env": env, "sun": sun, "sky": sky_mat, "world_env": we}


static func water(parent: Node, y: float, size := 1600.0, flow := Vector2.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(size, size)
	mi.mesh = pm
	var sm := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = WATER_SHADER
	sm.shader = sh
	sm.set_shader_parameter("flow", flow)
	mi.material_override = sm
	mi.position = Vector3(0, y, 0)
	parent.add_child(mi)
	return mi


static func tree(parent: Node, pos: Vector3, s := 1.0, rng: RandomNumberGenerator = null) -> void:
	var h := 3.2 * s
	cylinder(parent, 0.22 * s, h, pos + Vector3(0, h * 0.5, 0), Color(0.28, 0.2, 0.13), true, 0.16 * s, Vector3.ZERO, 8)
	var leaf := Color(0.16, 0.3, 0.14)
	if rng:
		leaf = leaf.lerp(Color(0.24, 0.36, 0.16), rng.randf())
	cylinder(parent, 1.6 * s, 3.4 * s, pos + Vector3(0, h + 1.0 * s, 0), leaf, false, 0.0, Vector3.ZERO, 8)
	cylinder(parent, 1.2 * s, 2.6 * s, pos + Vector3(0, h + 2.4 * s, 0), leaf.lightened(0.05), false, 0.0, Vector3.ZERO, 8)


static func rock(parent: Node, pos: Vector3, s := 1.0, rng: RandomNumberGenerator = null) -> void:
	var sc := Vector3(1.3, 0.7, 1.0)
	if rng:
		sc = Vector3(rng.randf_range(0.9, 1.6), rng.randf_range(0.5, 0.9), rng.randf_range(0.9, 1.4))
	sphere(parent, 0.6 * s, pos, Color(0.38, 0.37, 0.35), true, sc)


static func lantern(parent: Node, pos: Vector3, color := Color(1.0, 0.7, 0.35), energy := 1.6, rng := 7.0) -> OmniLight3D:
	box(parent, Vector3(0.12, 2.2, 0.12), pos + Vector3(0, 1.1, 0), Color(0.22, 0.16, 0.1), true)
	var bulb := sphere(parent, 0.14, pos + Vector3(0, 2.25, 0), color, false)
	(bulb.get_child(0) as MeshInstance3D).material_override = mat(color, 3.0, true)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = rng
	l.position = pos + Vector3(0, 2.25, 0)
	parent.add_child(l)
	return l


static func _particle_quad(size: float, additive := false, texture := "") -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.particles_anim_h_frames = 1
	m.particles_anim_v_frames = 1
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.disable_fog = true
	if texture != "" and ResourceLoader.exists(VFX + texture):
		m.albedo_texture = load(VFX + texture)
	else:
		# Fallback: soft round sprite.
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		m.albedo_texture = tex
	q.material = m
	return q


static func fire(parent: Node, pos: Vector3, size := 1.0, with_light := true) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 36
	p.lifetime = 1.1
	p.mesh = _particle_quad(0.9 * size, true, "flame.png")
	p.angle_min = -15.0
	p.angle_max = 15.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.5 * size
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 1.5 * size, 0)
	p.initial_velocity_min = 0.6 * size
	p.initial_velocity_max = 1.6 * size
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.85, 0.4, 0.9))
	g.set_color(1, Color(0.3, 0.05, 0.0, 0.0))
	g.add_point(0.4, Color(1.0, 0.45, 0.1, 0.8))
	p.color_ramp = g
	p.position = pos
	parent.add_child(p)
	var e := CPUParticles3D.new()
	e.amount = 14
	e.lifetime = 1.8
	e.mesh = _particle_quad(0.08 * size, true, "ember.png")
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	e.emission_sphere_radius = 0.4 * size
	e.direction = Vector3.UP
	e.spread = 35.0
	e.gravity = Vector3(0.4, 1.0, 0)
	e.initial_velocity_min = 1.0 * size
	e.initial_velocity_max = 2.5 * size
	e.color = Color(1.0, 0.6, 0.2)
	e.position = pos
	parent.add_child(e)
	if with_light:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.55, 0.2)
		l.light_energy = 2.0
		l.omni_range = 6.0 * size
		l.position = pos + Vector3(0, 0.5 * size, 0)
		parent.add_child(l)
	return p


static func smoke(parent: Node, pos: Vector3, size := 1.0) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 24
	p.lifetime = 4.0
	p.mesh = _particle_quad(2.0 * size, false, "smoke.png")
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.angular_velocity_min = -20.0
	p.angular_velocity_max = 20.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = size
	p.direction = Vector3.UP
	p.spread = 20.0
	p.gravity = Vector3(0.3 * size, 0.6 * size, 0)
	p.initial_velocity_min = 0.5 * size
	p.initial_velocity_max = 1.2 * size
	p.scale_amount_min = 0.8
	p.scale_amount_max = 2.0
	var g := Gradient.new()
	g.set_color(0, Color(0.15, 0.12, 0.12, 0.6))
	g.set_color(1, Color(0.05, 0.05, 0.05, 0.0))
	p.color_ramp = g
	p.position = pos
	parent.add_child(p)
	return p


## Rain that follows a target node (usually the player camera rig).
static func rain(parent: Node) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 700
	p.lifetime = 0.8
	var streak := BoxMesh.new()
	streak.size = Vector3(0.015, 0.7, 0.015)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.7, 0.8, 0.9, 0.45)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.material = m
	p.mesh = streak
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18, 0.5, 18)
	p.direction = Vector3(0.15, -1, 0)
	p.spread = 3.0
	p.gravity = Vector3(0, -30, 0)
	p.initial_velocity_min = 12.0
	p.initial_velocity_max = 16.0
	p.position = Vector3(0, 10, 0)
	p.local_coords = false
	parent.add_child(p)
	return p


## Floating text in the world (damage numbers etc).
static func popup(parent: Node, pos: Vector3, text: String, color := Color.WHITE, size := 48) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = color
	l.font_size = size
	l.outline_size = 10
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.006
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "global_position", pos + Vector3(randf_range(-0.3, 0.3), 1.0, 0), 0.8)
	tw.tween_property(l, "modulate:a", 0.0, 0.8).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


## Translucent "witness" silhouette used by the Relic's echoes of the past.
static func figure(parent: Node, height := 1.8, color := Color(0.45, 0.9, 1.0, 0.55), crown := false, hood := false) -> Node3D:
	var root := Node3D.new()
	var m := mat(color, 1.5, true)
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28 * height / 1.8
	cap.height = height * 0.72
	body.mesh = cap
	body.material_override = m
	body.position.y = height * 0.38
	root.add_child(body)
	var head := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.19 * height / 1.8
	sm.height = sm.radius * 2.0
	head.mesh = sm
	head.material_override = m
	head.position.y = height * 0.86
	root.add_child(head)
	if crown:
		for i in 5:
			var spike := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.0
			cm.bottom_radius = 0.04
			cm.height = 0.16
			spike.mesh = cm
			spike.material_override = mat(Color(1.0, 0.9, 0.5, 0.8), 2.0, true)
			var a := TAU * i / 5.0
			spike.position = Vector3(cos(a) * 0.15, height * 0.97, sin(a) * 0.15)
			root.add_child(spike)
	if hood:
		var hm := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.02
		cone.bottom_radius = 0.26
		cone.height = 0.5
		hm.mesh = cone
		hm.material_override = mat(Color(color.r * 0.5, color.g * 0.6, color.b * 0.7, color.a), 1.0, true)
		hm.position.y = height * 0.92
		root.add_child(hm)
	parent.add_child(root)
	return root


## Tall glowing beam visible over the treeline — diegetic guidance in place of a minimap.
static func light_pillar(parent: Node, pos: Vector3, color := Color(0.45, 0.95, 1.0)) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.45
	cm.height = 40.0
	mi.mesh = cm
	mi.material_override = mat(Color(color.r, color.g, color.b, 0.25), 2.5, true)
	mi.position.y = 20.0
	root.add_child(mi)
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = 2.5
	l.omni_range = 9.0
	l.position.y = 1.5
	root.add_child(l)
	root.position = pos
	parent.add_child(root)
	return root


## Area3D that fires `callback(body)` once when the player enters.
static func trigger(parent: Node, pos: Vector3, radius: float, callback: Callable, once := true) -> Area3D:
	var a := Area3D.new()
	a.collision_layer = 0
	a.collision_mask = LAYER_PLAYER
	var cs := CollisionShape3D.new()
	var sh := SphereShape3D.new()
	sh.radius = radius
	cs.shape = sh
	a.add_child(cs)
	a.position = pos
	parent.add_child(a)
	a.body_entered.connect(func(b: Node3D) -> void:
		if not b.is_in_group("player"):
			return
		if once:
			a.set_deferred("monitoring", false)
		callback.call(b)
	)
	return a


static func interactable(parent: Node, pos: Vector3, prompt: String, callback: Callable, radius := 1.2) -> Interactable:
	var i := Interactable.new()
	i.prompt = prompt
	i.radius = radius
	i.position = pos
	parent.add_child(i)
	i.interacted.connect(func(_p: Node) -> void: callback.call())
	return i
