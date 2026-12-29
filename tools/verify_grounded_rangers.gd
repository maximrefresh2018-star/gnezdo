extends SceneTree
func _initialize():
    call_deferred("run")
func run():
    var failed := false
    for id in ["ranger_m","ranger_f"]:
        var scene := load("res://assets/"+id+".glb") as PackedScene
        if not scene:
            push_error("Could not import GLB")
            quit(1)
            return
        var model := scene.instantiate() as Node3D
        root.add_child(model)
        var animator := model.find_child("AnimationPlayer",true,false) as AnimationPlayer
        var sk := model.find_child("Skeleton3D",true,false) as Skeleton3D
        if animator==null or sk==null:
            push_error("Missing rig");quit(2);return
        for clip in ["Ready","Walk","Stride"]:
            if not animator.has_animation(clip):
                failed=true; print("Missing clip ",id," ",clip)
                continue
            var animation := animator.get_animation(clip)
            var expect:float = 1.0 if clip=="Ready" else (28.0/30.0 if clip=="Walk" else 21.0/30.0)
            if absf(animation.length-expect)>.001: failed=true
            animator.play(clip)
            var samples:Array=[]
            for t in range(int(round(animation.length*30))+1):
                animator.seek(float(t)/30.0,true)
                sk.force_update_all_bone_transforms()
                var foot:=sk.global_transform*sk.get_bone_global_pose(sk.find_bone("LeftFoot")).origin
                samples.append(foot)
            if samples[0].distance_to(samples[-1])>.005:failed=true
            var dy:=float(samples[1].y-samples[0].y)
            var dz:=float(samples[1].z-samples[0].z)
            print("GODOT_RIG ",id," ",clip," length=",animation.length," joints=",sk.get_bone_count()," start=",samples[0]," contact_step_z=",dz," contact_step_y=",dy," closure=",samples[0].distance_to(samples[-1]))
            if clip!="Ready":
                var nominal:=2.8 if clip=="Stride" else 1.4
                if absf(absf(dz)-nominal/30.0)>.004:failed=true
        model.queue_free()
    print("GODOT_GAIT ", "FAIL" if failed else "PASS")
    quit(1 if failed else 0)
