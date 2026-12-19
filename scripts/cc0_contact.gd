extends Node3D
## Folha de contato dos assets CC0 (ferramenta de desenvolvimento):
## instancia os modelos em grade para conferir orientacao/cor/escala.

const MODELS := [
	"kaykit-furniture/armchair_pillows.gltf",
	"kaykit-furniture/rug_rectangle_stripes_A.gltf",
	"kaykit-furniture/shelf_B_large_decorated.gltf",
	"kaykit-furniture/pictureframe_large_A.gltf",
	"kaykit-furniture/cactus_medium_A.gltf",
	"kaykit-furniture/book_set.gltf",
	"kaykit-furniture/lamp_standing.gltf",
	"kaykit-furniture/table_low.gltf",
	"kaykit-restaurant/fridge_A_decorated.gltf",
	"kaykit-restaurant/crate_carrots.gltf",
	"kenney-furniture/lampRoundFloor.glb",
	"kenney-furniture/pottedPlant.glb",
	"kenney-furniture/bear.glb",
	"kenney-furniture/radio.glb",
	"kenney-furniture/loungeChair.glb",
	"kenney-furniture/sideTable.glb",
	"kenney-furniture/stairsOpen.glb",
	"kenney-nature/tree_oak.glb",
	"kenney-nature/plant_bushDetailed.glb",
	"kenney-nature/flower_redA.glb",
	"kenney-suburban/fence.glb",
	"kenney-suburban/building-type-a.glb",
	"kenney-suburban/planter.glb",
	"kenney-pets/animal-dog.glb",
	"kenney-pets/animal-parrot.glb",
	"kenney-food/fish-bones.glb",
	"kenney-food/cake.glb",
	"kenney-food/bowl-cereal.glb",
]

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.92, 0.90, 0.86)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(1, 0.96, 0.9)
	e.ambient_light_energy = 0.75
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	add_child(sun)
	sun.position = Vector3(6, 10, 8)
	sun.look_at(Vector3.ZERO, Vector3.UP)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 30)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.85, 0.82, 0.76)
	ground.material_override = gm
	ground.position = Vector3(0, -0.01, 0)
	add_child(ground)

	var cols := 7
	for i in range(MODELS.size()):
		var path: String = MODELS[i]
		var scene: PackedScene = load("res://assets/cc0/" + path)
		if scene == null:
			print("FALHOU ", path)
			continue
		var wrapper := Node3D.new()
		var col := i % cols
		var row := i / cols
		add_child(wrapper)
		var inst := scene.instantiate()
		wrapper.add_child(inst)
		# Normaliza para caber em ~1.7m e assentar no chao
		var aabb := _aabb(inst)
		var max_dim := maxf(aabb.size.x, maxf(aabb.size.y, aabb.size.z))
		var s := 1.7 / maxf(max_dim, 0.001)
		inst.scale = Vector3.ONE * s
		inst.position = Vector3(-aabb.get_center().x * s, -aabb.position.y * s,
				-aabb.get_center().z * s)
		wrapper.position = Vector3((col - 3) * 2.3, 0, (row - 1.5) * 2.6)
		print(path, " aabb=", aabb.size)
		var label := Label3D.new()
		label.text = path.get_file().get_basename()
		label.font_size = 64
		label.pixel_size = 0.0035
		label.modulate = Color(0.15, 0.13, 0.12)
		label.position = wrapper.position + Vector3(0, 0.12, 1.05)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		add_child(label)

	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.position = Vector3(0, 9.5, 13.5)
	cam.look_at(Vector3(0, 0.4, -0.5), Vector3.UP)
	await get_tree().create_timer(1.5).timeout
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--shot="):
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(
					arg.trim_prefix("--shot="))
			print("CONTACT OK")
	get_tree().quit()

func _aabb(root: Node) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		for child in node.get_children():
			stack.append(child)
		if node is MeshInstance3D:
			var mi := node as MeshInstance3D
			var box: AABB = mi.global_transform * mi.get_aabb()
			if first:
				result = box
				first = false
			else:
				result = result.merge(box)
	return result
