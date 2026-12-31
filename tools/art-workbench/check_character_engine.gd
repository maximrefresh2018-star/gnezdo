extends SceneTree
# Import the character-only interchange asset with Godot's actual glTF runtime
# loader. This is engine compatibility QA, not a Unity build or APK.
func _initialize():
    call_deferred("run")
func check_ok(condition: bool, label: String) -> bool:
    if not condition:
        push_error(label)
    return condition
func run():
    var argv := OS.get_cmdline_user_args()
    if argv.size() != 1:
        push_error("Provide one absolute GLB path after --")
        quit(2)
        return
    var doc := GLTFDocument.new()
    var state := GLTFState.new()
    var err := doc.append_from_file(argv[0], state)
    if err != OK:
        push_error("GLB import failed: %s" % err)
        quit(1)
        return
    var inst := doc.generate_scene(state)
    root.add_child(inst)
    var sk := inst.find_child("Skeleton3D", true, false) as Skeleton3D
    if sk == null or sk.get_bone_count() != 78:
        push_error("Missing or incomplete combined skeleton")
        quit(1)
        return
    var good := true
    var pairs: Array = []
    for side in ["L", "R"]:
        var prefix: String = "Left" if side == "L" else "Right"
        var fore := sk.find_bone(prefix + "ForeArm")
        var wrist := sk.find_bone(prefix + "Hand")
        var glove := sk.find_bone("Wrist_" + side)
        var glove_root := sk.find_bone("CharacterGloveRig_" + side)
        var finger := sk.find_bone("Index_Proximal_" + side)
        var tip := sk.find_bone("Index_Tip_" + side)
        if mini(mini(fore, wrist), mini(mini(glove, glove_root), mini(finger, tip))) < 0:
            push_error("Missing character joint: " + side)
            quit(1)
            return
        good = check_ok(sk.get_bone_parent(glove_root) == wrist and sk.get_bone_parent(glove) == glove_root, "Wrong glove hierarchy") and good
        var attachment := inst.find_child(prefix + "ForeArm", true, false) as BoneAttachment3D
        good = check_ok(attachment != null and attachment.bone_name == prefix + "ForeArm", "Missing cuff attachment") and good
        var cuff_mesh := inst.find_child("Tailored wrist cuff " + side, true, false) as MeshInstance3D
        good = check_ok(cuff_mesh != null and cuff_mesh.mesh != null, "Cuff mesh missing") and good
        if cuff_mesh != null and cuff_mesh.mesh != null:
            var cuff_mat := cuff_mesh.mesh.surface_get_material(0) as BaseMaterial3D
            good = check_ok(cuff_mat != null and cuff_mat.albedo_texture != null and cuff_mat.normal_texture != null and cuff_mat.roughness_texture != null, "Cuff textile maps missing") and good
        var hand_mesh := inst.find_child("mesh_Glove_" + side, true, false) as MeshInstance3D
        good = check_ok(hand_mesh != null and hand_mesh.skin != null and hand_mesh.mesh != null, "Hand skin missing") and good
        if not good:
            quit(1)
            return
        var mat := hand_mesh.mesh.surface_get_material(0) as BaseMaterial3D
        good = check_ok(mat != null and mat.albedo_texture != null and mat.normal_texture != null, "Glove textures missing") and good
        pairs.append({"fore": fore, "wrist": wrist, "glove": glove, "finger": finger, "tip": tip, "attachment": attachment, "fore_base": sk.get_bone_pose_rotation(fore), "finger_base": sk.get_bone_pose_rotation(finger), "finger_local": sk.get_bone_global_pose(glove).inverse() * sk.get_bone_global_pose(tip)})
    var max_gap: float = 0.0
    var max_cuff: float = 0.0
    var max_finger: float = 0.0
    for step in range(49):
        var a := sin(TAU * float(step) / 48.0)
        for p in pairs:
            sk.set_bone_pose_rotation(p.fore, p.fore_base * Quaternion(Vector3.RIGHT, a * .30))
            sk.set_bone_pose_rotation(p.finger, p.finger_base * Quaternion(Vector3.FORWARD, a * .22))
        sk.force_update_all_bone_transforms()
        await process_frame
        sk.force_update_all_bone_transforms()
        for p in pairs:
            var w := sk.get_bone_global_pose(p.wrist)
            var g := sk.get_bone_global_pose(p.glove)
            max_gap = maxf(max_gap, w.origin.distance_to(g.origin))
            var f := sk.get_bone_global_pose(p.fore)
            max_cuff = maxf(max_cuff, f.origin.distance_to((p.attachment as BoneAttachment3D).transform.origin))
            var finger_local := g.inverse() * sk.get_bone_global_pose(p.tip)
            max_finger = maxf(max_finger, finger_local.origin.distance_to((p.finger_local as Transform3D).origin))
    good = check_ok(max_gap < .0005, "Glove detached") and good
    good = check_ok(max_cuff < .0005, "Cuff detached") and good
    good = check_ok(max_finger > .002, "Finger articulation did not move") and good
    print("CHARACTER_ENGINE_", "PASS" if good else "FAIL", " skeleton=",sk.get_bone_count()," samples=49 wrist_gap_m=",max_gap," cuff_gap_m=",max_cuff," fingertip_motion_m=",max_finger)
    quit(0 if good else 1)
