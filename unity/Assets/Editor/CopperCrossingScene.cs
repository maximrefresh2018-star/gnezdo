using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.SceneManagement;

/// <summary>Repeatable, internal visual migration scene. Never substitutes shapes for missing assets.</summary>
public static class CopperCrossingScene
{
    const string Transfer = "Assets/Transfer/";
    const string Generated = "Assets/Generated/";
    const string ScenePath = "Assets/Scenes/SampleScene.unity";

    [Serializable] sealed class Metadata
    {
        public Box[] collision_boxes;
        public float[] sun_rotation_godot;
        public int mesh_count, triangle_count;
    }
    [Serializable] sealed class Box
    {
        public float[] center_godot, size, rotation_degrees_godot;
    }

    static Vector3 Vec(float[] a)
    {
        if (a == null || a.Length != 3) throw new InvalidDataException("Expected 3-vector");
        return new Vector3(a[0], a[1], a[2]);
    }
    static Vector3 ConvertPoint(Vector3 p) => new Vector3(-p.x,p.y,p.z);
    static Vector3 ConvertPoint(float[] p) => ConvertPoint(Vec(p));

    static T Need<T>(string path) where T : UnityEngine.Object
    {
        var value = AssetDatabase.LoadAssetAtPath<T>(path);
        if (!value) throw new InvalidDataException("Missing or failed import: " + path);
        return value;
    }
    static GameObject Model(string rel, Transform parent, string name)
    {
        var path = Transfer + rel;
        var source = Need<GameObject>(path);
        var instance = UnityEngine.Object.Instantiate(source, parent, false);
        instance.name = name;
        return instance;
    }
    static Material SaveMaterial(string filename, Material material)
    {
        string path = Generated + filename;
        var old = AssetDatabase.LoadAssetAtPath<Material>(path);
        if (old)
        {
            EditorUtility.CopySerialized(material, old);
            UnityEngine.Object.DestroyImmediate(material);
            return old;
        }
        AssetDatabase.CreateAsset(material,path);
        return material;
    }
    static Color Hex(string html)
    {
        if(!ColorUtility.TryParseHtmlString(html,out var c)) throw new ArgumentException(html);
        return c;
    }

    // Unity Build Automation pre-export entry point.
    public static void PreExport()
    {
        BuildScene();
        CopperCrossingRenderEvidence.Capture();
    }
    [MenuItem("Copper Crossing/Rebuild visual lab")]
    public static void BuildScene()
    {
        if(!Directory.Exists(Transfer)) throw new InvalidDataException("Run the verified asset transfer first.");
        Directory.CreateDirectory(Generated);
        AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
        if (!(GraphicsSettings.defaultRenderPipeline is UniversalRenderPipelineAsset))
            throw new InvalidOperationException("URP project settings missing");
        var metadata = JsonUtility.FromJson<Metadata>(File.ReadAllText(Transfer+"CopperCrossingMetadata.json"));
        if (metadata == null || metadata.collision_boxes == null || metadata.collision_boxes.Length != 124 ||
            metadata.mesh_count < 740 || metadata.triangle_count < 140000)
            throw new InvalidDataException("Transfer was incomplete");
        var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
        var root = new GameObject("Copper Crossing | Native URP visual lab");
        var world = Model("CopperCrossingWorld.gltf",root.transform,"Original generated 3D map");
        var meshes = world.GetComponentsInChildren<MeshRenderer>(true);
        if (meshes.Length < 740) throw new InvalidDataException("World GLB did not import all surfaces: "+meshes.Length);
        int tri = 0;
        foreach(var f in world.GetComponentsInChildren<MeshFilter>(true))
            if(f.sharedMesh) for(int s=0;s<f.sharedMesh.subMeshCount;s++)
                if(f.sharedMesh.GetTopology(s)==MeshTopology.Triangles) tri += (int)f.sharedMesh.GetIndexCount(s)/3;
        if(tri < 140000) throw new InvalidDataException("Missing world geometry: "+tri);
        foreach (var m in meshes)
        {
            if(m.sharedMaterials.Any(x => !x || !x.shader || x.shader.name.Contains("Error")))
                throw new InvalidDataException("Invalid material on "+m.name);
            m.gameObject.isStatic = true;
        }

        // Collision export uses world-space boxes from the actual arena.
        var collisionRoot = new GameObject("Original arena collision volumes");
        collisionRoot.transform.SetParent(root.transform,false);
        for(int i=0;i<metadata.collision_boxes.Length;i++)
        {
            var b=metadata.collision_boxes[i];
            var obj = new GameObject("Collision-"+i);
            obj.transform.SetParent(collisionRoot.transform,false);
            obj.transform.position = ConvertPoint(b.center_godot);
            var r=Vec(b.rotation_degrees_godot);
            // Reflection across X reverses the yaw and roll axes.
            obj.transform.rotation = Quaternion.Euler(r.x,-r.y,-r.z);
            var collider=obj.AddComponent<BoxCollider>(); collider.size=Vec(b.size);
            obj.isStatic=true;
        }
        Environment(root.transform,metadata);
        var positions = new[] {
            new Vector3(1.7f,.015f,4.2f),new Vector3(-4.1f,.015f,6.3f),new Vector3(-6.1f,.015f,-2.5f),
            new Vector3(-.6f,.015f,-.5f),new Vector3(4.0f,.015f,-6),new Vector3(-3.5f,.015f,-9),new Vector3(10,.015f,-8)
        };
        for(int i=0;i<positions.Length;i++) AddRanger(root.transform,positions[i],i);
        var camObj=new GameObject("Player-height camera");
        camObj.transform.SetParent(root.transform,false);
        var camera=camObj.AddComponent<Camera>();
        camObj.tag="MainCamera";
        camera.nearClipPlane=.04f;
        camera.farClipPlane=96f;
        camera.fieldOfView=60;
        camera.clearFlags=CameraClearFlags.Skybox;
        camera.allowHDR=true;
        camera.allowMSAA=true;
        camera.GetUniversalAdditionalCameraData().renderPostProcessing=true;
        CopperCrossingVisualLab.SetPlazaPose(camera.transform);
        var view = camera.gameObject.AddComponent<CopperCrossingVisualLab>();

        // Only the fictional game-art objects and the original hand mesh, never primitives.
        var foreground=new GameObject("First person visual composition");
        foreground.transform.SetParent(camera.transform,false);
        foreground.transform.localPosition = new Vector3(.43f,-.32f,.74f);
        foreground.transform.localRotation = Quaternion.Euler(0,-13,0);
        foreach(string name in new[]{"emitter_carbine_v3_ao.gltf","view_arms_v3_ao.gltf"})
        {
            var obj=Model("FictionalProps/"+name,foreground.transform,name);
            obj.transform.localPosition=new Vector3(0,0,.08f);
            obj.transform.localRotation=Quaternion.identity;
            obj.transform.localScale=Vector3.one*.84f;
            foreach(var renderer in obj.GetComponentsInChildren<Renderer>(true))
            {
                renderer.shadowCastingMode=ShadowCastingMode.Off;
                renderer.receiveShadows=false;
            }
        }
        view.foreground=foreground;
        EditorSceneManager.MarkSceneDirty(scene);
        if (!EditorSceneManager.SaveScene(scene, ScenePath))
            throw new IOException("Unable to save migration scene");
        EditorBuildSettings.scenes = new[]{new EditorBuildSettingsScene(ScenePath,true)};
        PlayerSettings.productName="Copper Crossing Visual Lab";
        PlayerSettings.companyName="Copper Crossing";
        PlayerSettings.SetApplicationIdentifier(UnityEditor.Build.NamedBuildTarget.Android,"com.coppercrossing.visuallab");
        PlayerSettings.defaultInterfaceOrientation=UIOrientation.AutoRotation;
        PlayerSettings.allowedAutorotateToPortrait=false;
        PlayerSettings.allowedAutorotateToPortraitUpsideDown=false;
        PlayerSettings.allowedAutorotateToLandscapeLeft=true;
        PlayerSettings.allowedAutorotateToLandscapeRight=true;
        AssetDatabase.SaveAssets();
        Debug.Log($"UNITY_VISUAL_SCENE_READY meshes={meshes.Length} triangles={tri} colliders={metadata.collision_boxes.Length} characters=7");
    }

    static void Environment(Transform root, Metadata data)
    {
        var shader=Shader.Find("Skybox/Panoramic");
        if(!shader) throw new InvalidOperationException("Panoramic sky shader unavailable");
        var sky = new Material(shader);
        sky.SetTexture("_MainTex",Need<Texture2D>(Transfer+"Environment/frontier_sky_baked.jpg"));
        sky.SetFloat("_Exposure",1.14f);
        RenderSettings.skybox=SaveMaterial("FrontierSky.mat",sky);
        RenderSettings.ambientMode=AmbientMode.Trilight;
        RenderSettings.ambientSkyColor=Hex("#bdcfe8");
        RenderSettings.ambientEquatorColor=Hex("#b69d86");
        RenderSettings.ambientGroundColor=Hex("#72523d");
        RenderSettings.ambientIntensity=.84f;
        RenderSettings.fog=true;
        RenderSettings.fogMode=FogMode.Exponential;
        RenderSettings.fogColor=Hex("#c3b4a1");
        RenderSettings.fogDensity=.0027f;

        var sun=new GameObject("Late afternoon");
        sun.transform.SetParent(root,false);
        Vector3 r=Vec(data.sun_rotation_godot);
        // Godot light points along local -Z; Unity along local +Z.
        var dir=Quaternion.Euler(r.x,-r.y,-r.z)*Vector3.back;
        sun.transform.rotation=Quaternion.LookRotation(dir);
        var light=sun.AddComponent<Light>();
        light.type=LightType.Directional;
        light.color=Hex("#ffe0b9");
        light.intensity=1.75f;
        light.shadows=LightShadows.Soft;
        light.shadowStrength=.94f;
        light.shadowBias=.05f;
        light.shadowNormalBias=.3f;
        RenderSettings.sun=light;
        // Actual saloon chandelier/lamp locations from the authored map model.
        // No additional shadow-casting lights; four local lights are bounded.
        var saloonBase=new Vector3(10.8f,0,-4.8f);
        var saloonTurn=Quaternion.Euler(0,-58,0);
        foreach(var local in new[]{new Vector3(0,2.45f,.75f),new Vector3(0,2.45f,-2.7f),
                                  new Vector3(-3.15f,2.35f,4.45f),new Vector3(3.15f,2.35f,4.45f)})
        {
            var glow=new GameObject("Saloon warm lantern bounce");
            glow.transform.SetParent(root,false);
            glow.transform.position=ConvertPoint(saloonBase+saloonTurn*(local*.92f));
            var lamp=glow.AddComponent<Light>();
            lamp.type=LightType.Point;
            lamp.color=Hex("#ffb75a");
            lamp.intensity=1.5f;
            lamp.range=4.2f;
            lamp.shadows=LightShadows.None;
        }
        var volume=new GameObject("Color grading: warm frontier");
        volume.transform.SetParent(root,false);
        var component=volume.AddComponent<Volume>();
        component.isGlobal=true;
        var profile=AssetDatabase.LoadAssetAtPath<VolumeProfile>(Generated+"FrontierGrade.asset");
        if(!profile)
        {
            profile=ScriptableObject.CreateInstance<VolumeProfile>();
            AssetDatabase.CreateAsset(profile,Generated+"FrontierGrade.asset");
        }
        if(!profile.TryGet(out Tonemapping tonemap))
        {
            tonemap=profile.Add<Tonemapping>(true);
            AssetDatabase.AddObjectToAsset(tonemap,profile);
        }
        tonemap.mode.Override(TonemappingMode.ACES);
        if(!profile.TryGet(out ColorAdjustments grade))
        {
            grade=profile.Add<ColorAdjustments>(true);
            AssetDatabase.AddObjectToAsset(grade,profile);
        }
        grade.postExposure.Override(.19f);
        grade.contrast.Override(17f);
        grade.saturation.Override(12f);
        if(!profile.TryGet(out Bloom bloom))
        {
            bloom=profile.Add<Bloom>(true);
            AssetDatabase.AddObjectToAsset(bloom,profile);
        }
        bloom.threshold.Override(1.22f);
        bloom.intensity.Override(.20f);
        component.sharedProfile=profile;
        EditorUtility.SetDirty(profile);
    }

    static void AddRanger(Transform root, Vector3 origin, int index)
    {
        bool male=index%2==0; bool blue=index<3;
        string variant=male?"m":"f";
        var obj=Model("Characters/ranger_"+variant+".gltf",root,$"{(blue?"Blue":"Orange")} operative {index+1}");
        obj.transform.position=ConvertPoint(origin);
        obj.transform.rotation=Quaternion.Euler(0,blue?180:0,0);
        obj.transform.localScale=Vector3.one*(male?1f:1.055f);
        var skin=Need<Texture2D>(Transfer+"Characters/ranger_"+variant+"_"+(blue?"a":"b")+".jpg");
        foreach(var renderer in obj.GetComponentsInChildren<SkinnedMeshRenderer>(true))
        {
            var mats=renderer.sharedMaterials;
            for(int i=0;i<mats.Length;i++)
            {
                var material=new Material(mats[i]);
                if(material.HasProperty("baseColorTexture")) material.SetTexture("baseColorTexture",skin);
                else if(material.HasProperty("_BaseMap")) material.SetTexture("_BaseMap",skin);
                else if(material.HasProperty("_MainTex")) material.SetTexture("_MainTex",skin);
                if(material.HasProperty("_Smoothness")) material.SetFloat("_Smoothness",.22f);
                if(material.HasProperty("roughnessFactor")) material.SetFloat("roughnessFactor",.82f);
                mats[i]=SaveMaterial($"Ranger_{variant}_{(blue?"a":"b")}_{i}.mat",material);
            }
            renderer.sharedMaterials=mats;
        }
        // GLTFast supplies animation clips; use the actual Ready pose, not a generic stand-in.
        var clips=AssetDatabase.LoadAllAssetsAtPath(Transfer+"Characters/ranger_"+variant+".gltf").OfType<AnimationClip>().ToArray();
        if(clips.Length<3) throw new InvalidDataException("Imported animation clips missing for "+variant);
        string pose=(index==0||index==1||index==3)?"Stride":"Ready";
        var clip=clips.FirstOrDefault(x=>x.name.IndexOf(pose,StringComparison.OrdinalIgnoreCase)>=0);
        if(!clip) throw new InvalidDataException("Expected pose not imported: "+pose);
        clip.SampleAnimation(obj,index % 2 == 0 ? .14f : .29f);
        var emitter=Model("FictionalProps/emitter_carbine_v3_lod.gltf",obj.transform,"Original game prop");
        emitter.transform.localPosition=new Vector3(-.10f, male?1.24f:1.18f,-.36f);
        emitter.transform.localScale=Vector3.one*.62f;
    }
}
