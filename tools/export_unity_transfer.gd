extends "res://game/arena.gd"

func vec(v:Vector3)->Array:
	return [v.x,v.y,v.z]

func _ready()->void:
	art=preload("res://game/frontier.gd").new(self)
	create_world()
	# Static scene flattened in world coordinates, shader-only overlays omitted.
	# Preserve stage layout and original PBR assets; no gameplay code or fake render.
	var out_dir:=OS.get_environment("ARENA_TRANSFER_OUT")
	if out_dir.is_empty():
		push_error("ARENA_TRANSFER_OUT missing")
		get_tree().quit(1)
		return
	var export_root:=Node3D.new()
	export_root.name="CopperCrossingWorld"
	add_child(export_root)
	var mesh_count:=0
	var shader_skips:=0
	var triangles:=0
	var ground:=StandardMaterial3D.new()
	ground.resource_name="CopperCrossingGround"
	ground.albedo_texture=load("res://assets/frontier_ground_color.jpg")
	ground.roughness=.94
	var labels:Array=[]
	var collider_boxes:Array=[]
	for n in find_children("*","MeshInstance3D",true,false):
		if not n.is_visible_in_tree() or n.mesh==null: continue
		var m:=MeshInstance3D.new()
		m.name="Surface_%04d" % mesh_count
		m.mesh=n.mesh
		m.cast_shadow=n.cast_shadow
		var material_variant:Material=n.material_override
		if material_variant is ShaderMaterial:
			if material_variant==art.ground_material:
				material_variant=ground
				m.name="Ground"
			else:
				m.free()
				shader_skips+=1
				continue
		m.material_override=material_variant
		for i in range(n.mesh.get_surface_count()):
			if n.get_surface_override_material(i)!=null:
				m.set_surface_override_material(i,n.get_surface_override_material(i))
			var arrays:Array=n.mesh.surface_get_arrays(i)
			var ids=arrays[Mesh.ARRAY_INDEX]
			triangles+=int(ids.size()/3) if ids!=null and ids.size()>0 else int(arrays[Mesh.ARRAY_VERTEX].size()/3)
		export_root.add_child(m)
		m.global_transform=n.global_transform
		mesh_count+=1
	for n in find_children("*","Label3D",true,false):
		labels.append({"text":n.text,"position_godot":vec(n.global_position),"rotation_degrees_godot":vec(n.global_rotation_degrees),"pixel_size":n.pixel_size,"font_size":n.font_size,"color":n.modulate.to_html()})
	for n in find_children("*","CollisionShape3D",true,false):
		if n.shape is BoxShape3D:
			collider_boxes.append({"center_godot":vec(n.global_position),"size":vec(n.shape.size),"rotation_degrees_godot":vec(n.global_rotation_degrees)})
	var coords:Array=[]
	for p in art.navigation_nodes: coords.append(vec(p))
	var edges:Array=[]
	for edge in art.navigation_edges:edges.append([edge.x,edge.y])
	var covers_:Array=[]
	for p in art.cover_anchors():covers_.append(vec(p))
	var data={"schema":"arena-static-transfer-v1","coordinate_system":"Godot right-handed Y-up; Unity left-handed Y-up; use glTF importer conversion and convert metadata consistently","mesh_count":mesh_count,"triangle_count":triangles,"shader_overlays_omitted":shader_skips,"collision_boxes":collider_boxes,"navigation_nodes":coords,"navigation_edges":edges,"cover_anchors":covers_,"labels":labels,"map_size":[52,64],"sun_rotation_godot":vec(sun_light.rotation_degrees),"spawn_blue":SPOTS_A.map(func(p):return vec(p)),"spawn_orange":SPOTS_B.map(func(p):return vec(p))}
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	var err:=doc.append_from_scene(export_root,state)
	if err==OK:err=doc.write_to_filesystem(state,out_dir.path_join("CopperCrossingWorld.glb"))
	if err!=OK:
		push_error("GLTF export error %s"%err)
		get_tree().quit(2)
		return
	var file:=FileAccess.open(out_dir.path_join("CopperCrossingMetadata.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(data,"  "))
	file.close()
	print("ARENA_TRANSFER_OK meshes=",mesh_count," triangles=",triangles," boxes=",collider_boxes.size()," nav=",coords.size()," labels=",labels.size()," shader_overlays_omitted=",shader_skips)
	get_tree().quit()
