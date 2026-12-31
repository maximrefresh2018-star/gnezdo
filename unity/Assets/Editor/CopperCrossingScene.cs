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
    const string TestScenePath = "Assets/Generated/PlayModeArena.unity";

    [Serializable] sealed class Metadata
    {
        public Box[] collision_boxes;
        public float[] sun_rotation_godot;
        public int mesh_count, triangle_count;
    }
    [Serializable] sealed class MatchLayout
    { public Vector3[] nodes,covers,spawnBlue,spawnOrange; public int[] edges; }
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
    public static void BuildScene() => BuildSceneInternal(false);
    // Keep the Test Framework's temporary runner scene alive during IPrebuildSetup.
    public static void BuildSceneForTests()
    {
        var previous=SceneManager.GetActiveScene();
        var scene=BuildSceneInternal(true);
        if(!previous.IsValid()||!previous.isLoaded)
            throw new InvalidOperationException("The PlayMode runner scene was unexpectedly unloaded.");
        if(SceneManager.GetActiveScene()!=previous)SceneManager.SetActiveScene(previous);
        if(!EditorSceneManager.CloseScene(scene,true))
            throw new InvalidOperationException("Could not close the prepared test arena.");
        Debug.Log("COPPER_PLAYMODE_RUNNER_PRESERVED");
    }
    static Scene BuildSceneInternal(bool forTests)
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
        Scene scene;
        if(forTests)
        {
            // Use a real scene asset, not an unsaved additive scene, whose activation
            // can be refused by Unity while the Test Framework owns its startup scene.
            if(AssetDatabase.LoadAssetAtPath<SceneAsset>(TestScenePath)&&!AssetDatabase.DeleteAsset(TestScenePath))
                throw new IOException("Cannot reset generated test scene.");
            if(!AssetDatabase.CopyAsset(ScenePath,TestScenePath))
                throw new IOException("Cannot prepare the isolated scene asset.");
            AssetDatabase.Refresh(ImportAssetOptions.ForceSynchronousImport);
            scene=EditorSceneManager.OpenScene(TestScenePath,OpenSceneMode.Additive);
            if(!scene.IsValid()||!scene.isLoaded)throw new IOException("Test arena asset was not opened.");
            foreach(var item in scene.GetRootGameObjects())UnityEngine.Object.DestroyImmediate(item);
        }
        else scene=EditorSceneManager.NewScene(NewSceneSetup.EmptyScene,NewSceneMode.Single);
        if(!scene.IsValid()||!scene.isLoaded)throw new IOException("Generated scene is not loaded.");
        if(SceneManager.GetActiveScene()!=scene)SceneManager.SetActiveScene(scene);
        bool active=SceneManager.GetActiveScene()==scene;
        if(!forTests&&!active)throw new InvalidOperationException("Cannot activate production arena.");
        Debug.Log($"COPPER_ARENA_SCENE forTests={forTests} active={active} path={scene.path}");
        var root = new GameObject("Copper Crossing | Native URP offline arena");
        if(root.scene!=scene)SceneManager.MoveGameObjectToScene(root,scene);
        if(root.scene!=scene)throw new InvalidOperationException("Arena root was placed in the wrong scene.");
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
        AddAtmosphericMotes(root.transform);
        AddSaloonCurtains(root.transform,meshes);
        AddHotelBanners(root.transform);
        var positions = new[] {
            new Vector3(1.7f,.015f,4.2f),new Vector3(-4.1f,.015f,6.3f),new Vector3(-6.1f,.015f,-2.5f),
            new Vector3(-.6f,.015f,-.5f),new Vector3(4.0f,.015f,-6),new Vector3(-3.5f,.015f,-9),new Vector3(10,.015f,-8)
        };
        var actors=new CopperCrossingActor[7];
        for(int i=0;i<positions.Length;i++) actors[i]=AddRanger(root.transform,positions[i],i);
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
        camera.gameObject.AddComponent<AudioListener>();

        // Only the fictional game-art objects and the original hand mesh, never primitives.
        var foreground=new GameObject("First person visual composition");
        foreground.transform.SetParent(camera.transform,false);
        foreground.transform.localPosition = new Vector3(.39f,-.23f,.84f);
        foreground.transform.localRotation = Quaternion.Euler(0,-16,0);
        foreach(string name in new[]{"emitter_carbine_v3_ao.gltf","view_arms_v3_ao.gltf"})
        {
            var obj=Model("FictionalProps/"+name,foreground.transform,name);
            obj.transform.localPosition=new Vector3(0,0,.08f);
            obj.transform.localRotation=Quaternion.identity;
            obj.transform.localScale=Vector3.one*.88f;
            foreach(var renderer in obj.GetComponentsInChildren<Renderer>(true))
            {
                renderer.shadowCastingMode=ShadowCastingMode.Off;
                renderer.receiveShadows=false;
            }
        }
        // Confirm that Unity imported the authored garment textures on all
        // three real material surfaces, not just into the asset directory.
        var handMaterials=foreground.GetComponentsInChildren<Renderer>(true)
            .SelectMany(r=>r.sharedMaterials).Where(m=>m).Distinct().ToArray();
        var textileColor=Need<Texture2D>(Transfer+"FictionalProps/view_arms_v3_ao_textures/forearm_textile_color.png");
        var textileNormal=Need<Texture2D>(Transfer+"FictionalProps/view_arms_v3_ao_textures/forearm_textile_normal.png");
        int garmentCount=0;
        foreach(string surface in new[]{"Slate ripstop","Graphite glove","Cuff webbing"})
        {
            var material=handMaterials.FirstOrDefault(m=>m.name.IndexOf(surface,StringComparison.OrdinalIgnoreCase)>=0);
            if(!material)throw new InvalidDataException("Missing foreground textile surface "+surface);
            var maps=material.GetTexturePropertyNames().Select(p=>material.GetTexture(p)).Where(t=>t).ToArray();
            bool namedColor=maps.Any(t=>t==textileColor||t.name.IndexOf("forearm_textile_color",StringComparison.OrdinalIgnoreCase)>=0);
            bool namedNormal=maps.Any(t=>t==textileNormal||t.name.IndexOf("forearm_textile_normal",StringComparison.OrdinalIgnoreCase)>=0);
            // glTFast can assign internal names to imported copies. These
            // materials contain exactly two authored 1024px image inputs.
            bool twoMaps=maps.Where(t=>t.width==1024&&t.height==1024).Distinct().Count()>=2;
            if(!(namedColor&&namedNormal)&&!twoMaps)
                throw new InvalidDataException("Missing imported textile maps on "+surface);
            garmentCount++;
        }
        Debug.Log("UNITY_FOREARM_TEXTILE_MATERIALS_READY "+garmentCount);
        var match=root.AddComponent<CopperCrossingMatch>();
        var layout=JsonUtility.FromJson<MatchLayout>(File.ReadAllText(Transfer+"MatchLayout.json"));
        if(layout==null||layout.nodes.Length!=244||layout.edges.Length!=1756||layout.covers.Length!=133)
            throw new InvalidDataException("Invalid offline match layout");
        match.playerCamera=camera;match.foreground=foreground;match.bots=actors;
        foreach(var actor in actors)actor.GetComponent<CopperCrossingCharacterPresentation>().viewer=camera;
        match.nodes=layout.nodes;match.edges=layout.edges;match.covers=layout.covers;
        match.spawnBlue=layout.spawnBlue;match.spawnOrange=layout.spawnOrange;
        match.hudFont=Need<Font>(Transfer+"FrontierHud.ttf");
        match.pulse=Need<AudioClip>(Transfer+"SFX/pulse.wav");match.reload=Need<AudioClip>(Transfer+"SFX/reload.wav");
        match.heal=Need<AudioClip>(Transfer+"SFX/heal.wav");match.contact=Need<AudioClip>(Transfer+"SFX/contact.wav");
        var accent=foreground.GetComponentsInChildren<Renderer>(true).SelectMany(r=>r.sharedMaterials)
            .FirstOrDefault(m=>m&&m.name.IndexOf("Copper-orange",StringComparison.OrdinalIgnoreCase)>=0);
        if(!accent)throw new InvalidDataException("Original accent material missing");
        match.skins=new Material[4];match.skins[0]=accent;
        // Preserve the original material detail and UVs, but tint a neutral
        // diffuse texture for alternate fictional finishes. Multiplying the
        // old orange texture by cyan produced an unintended muddy olive.
        var neutralFinish=Need<Texture2D>(Transfer+"FictionalProps/field_finish_color.jpg");
        var colors=new[]{"#e5e5e5","#58c7da","#8daa67","#c48ce7"};
        for(int i=1;i<4;i++){var skin=new Material(accent);skin.name="Original field style "+i;
            if(skin.HasProperty("baseColorTexture"))skin.SetTexture("baseColorTexture",neutralFinish);
            if(skin.HasProperty("_BaseMap"))skin.SetTexture("_BaseMap",neutralFinish);
            if(skin.HasProperty("baseColorFactor"))skin.SetColor("baseColorFactor",Hex(colors[i]));
            if(skin.HasProperty("_BaseColor"))skin.SetColor("_BaseColor",Hex(colors[i]));
            match.skins[i]=SaveMaterial("FieldStyle_"+i+".mat",skin);}
        Debug.Log("UNITY_FIELD_FINISH_MATERIALS_READY 4");
        var goal=new GameObject("Control point A ring");goal.transform.SetParent(root.transform,false);
        var filter=goal.AddComponent<MeshFilter>();var ringMesh=new Mesh{name="Original capture ring"};
        var vertices=new Vector3[128];var triangles=new int[64*6];for(int i=0;i<64;i++){float angle=2*Mathf.PI*i/64;var d=new Vector3(Mathf.Cos(angle),0,Mathf.Sin(angle));vertices[i*2]=d*3.92f+Vector3.up*.034f;vertices[i*2+1]=d*4.05f+Vector3.up*.034f;int n=((i+1)%64)*2;int j=i*6;triangles[j]=i*2;triangles[j+1]=n;triangles[j+2]=i*2+1;triangles[j+3]=i*2+1;triangles[j+4]=n;triangles[j+5]=n+1;}
        ringMesh.vertices=vertices;ringMesh.triangles=triangles;ringMesh.RecalculateNormals();ringMesh.RecalculateBounds();
        var oldRing=AssetDatabase.LoadAssetAtPath<Mesh>(Generated+"CaptureRing.asset");if(oldRing){EditorUtility.CopySerialized(ringMesh,oldRing);UnityEngine.Object.DestroyImmediate(ringMesh);ringMesh=oldRing;}else AssetDatabase.CreateAsset(ringMesh,Generated+"CaptureRing.asset");filter.sharedMesh=ringMesh;
        var ringShader=Shader.Find("Universal Render Pipeline/Unlit");if(!ringShader)throw new InvalidDataException("URP unlit missing");var ring=new Material(ringShader);ring.SetColor("_BaseColor",Hex("#50caff"));ring.SetFloat("_Cull",0);goal.AddComponent<MeshRenderer>().sharedMaterial=SaveMaterial("CaptureRing.mat",ring);
        match.objectiveRing=goal.GetComponent<MeshRenderer>();
        if(CopperCrossingMatch.OwnerFor(1,1)!=-1||CopperCrossingMatch.OwnerFor(1,0)!=0||CopperCrossingMatch.OwnerFor(0,1)!=1||!CopperCrossingActorValidation(match))throw new InvalidDataException("Offline match guard failed");
        CopperCrossingEditorChecks.Validate(match);
        Debug.Log("UNITY_OFFLINE_MATCH_SCENE_READY roster=8 nodes=244 edges=878");
        EditorSceneManager.MarkSceneDirty(scene);
        if (!EditorSceneManager.SaveScene(scene, forTests?TestScenePath:ScenePath))
            throw new IOException("Unable to save migration scene");
        if(!forTests){
        EditorBuildSettings.scenes = new[]{new EditorBuildSettingsScene(ScenePath,true)};
        PlayerSettings.productName="Copper Crossing";
        PlayerSettings.companyName="Copper Crossing";
        PlayerSettings.SetApplicationIdentifier(UnityEditor.Build.NamedBuildTarget.Android,"com.coppercrossing.arena");
        PlayerSettings.defaultInterfaceOrientation=UIOrientation.AutoRotation;
        PlayerSettings.allowedAutorotateToPortrait=false;
        PlayerSettings.allowedAutorotateToPortraitUpsideDown=false;
        PlayerSettings.allowedAutorotateToLandscapeLeft=true;
        PlayerSettings.allowedAutorotateToLandscapeRight=true;
        }
        AssetDatabase.SaveAssets();
        Debug.Log($"UNITY_VISUAL_SCENE_READY meshes={meshes.Length} triangles={tri} colliders={metadata.collision_boxes.Length} characters=7");
        return scene;
    }

    // Original soft drapery gives the walkable saloon entry an architectural
    // frame without altering its walls, doorway collision or navigation.
    // One static mesh and one shared material (no animated cloth simulation).
    static void AddSaloonCurtains(Transform root,MeshRenderer[] worldMeshes)
    {
        var original=worldMeshes.SelectMany(r=>r.sharedMaterials).FirstOrDefault(m=>m&&m.name.Equals("cloth",StringComparison.OrdinalIgnoreCase));
        var shader=Shader.Find("Universal Render Pipeline/Lit");
        if(!shader)throw new InvalidDataException("Missing scenery fabric shader");
        var textile=new Material(shader);textile.name="Weathered burgundy portico drapery";
        textile.SetColor("_BaseColor",Hex("#923f36"));textile.SetFloat("_Smoothness",.22f);textile.SetFloat("_Cull",0);
        if(original){
            Texture t=null;
            if(original.HasProperty("baseColorTexture"))t=original.GetTexture("baseColorTexture");
            if(!t&&original.HasProperty("_BaseMap"))t=original.GetTexture("_BaseMap");
            if(t)textile.SetTexture("_BaseMap",t);
        }
        var vertices=new System.Collections.Generic.List<Vector3>();
        var uv=new System.Collections.Generic.List<Vector2>();
        var indices=new System.Collections.Generic.List<int>();
        var origin=new Vector3(10.8f,0,-4.8f);var rotation=Quaternion.Euler(0,-58,0);
        void Grid(int nx,int ny,Func<float,float,Vector3> point)
        {
            int start=vertices.Count;
            for(int y=0;y<=ny;y++)for(int x=0;x<=nx;x++){
                float u=(float)x/nx,v=(float)y/ny;
                vertices.Add(ConvertPoint(origin+rotation*(point(u,v)*.92f)));uv.Add(new Vector2(u,v));
            }
            for(int y=0;y<ny;y++)for(int x=0;x<nx;x++){
                int a=start+y*(nx+1)+x,b=a+1,c=a+nx+1,d=c+1;
                indices.AddRange(new[]{a,c,b,b,c,d});
            }
        }
        // Hanging folds turn in toward the post, never into the walk lane.
        foreach(int side in new[]{-1,1})Grid(16,12,(u,v)=>{
            float tie=Mathf.Exp(-Mathf.Pow((v-.46f)/.22f,2));
            float width=Mathf.Lerp(.54f,.29f,tie);
            float x=side*(1.38f+(u-.18f)*width+tie*.12f);
            float y=2.68f-v*1.67f+.06f*Mathf.Sin(u*Mathf.PI*2)*v*v;
            float z=2.91f+.08f*Mathf.Sin(u*Mathf.PI*7)*(1-.40f*tie)+.055f*Mathf.Sin(v*3.1f);
            return new Vector3(x,y,z);
        });
        // Narrow curved header folds above the head-clearance line.
        Grid(24,5,(u,v)=>new Vector3(Mathf.Lerp(-1.65f,1.65f,u),2.82f-v*(.12f+.10f*Mathf.Sin(Mathf.PI*u)),2.94f+.055f*Mathf.Sin(u*19f)*v));
        var mesh=new Mesh{name="Copper Saloon folded textile"};mesh.SetVertices(vertices);mesh.SetUVs(0,uv);mesh.SetTriangles(indices,0);mesh.RecalculateNormals();mesh.RecalculateBounds();
        string path=Generated+"PorticoDrapery.asset";var old=AssetDatabase.LoadAssetAtPath<Mesh>(path);
        if(old){EditorUtility.CopySerialized(mesh,old);UnityEngine.Object.DestroyImmediate(mesh);mesh=old;}else AssetDatabase.CreateAsset(mesh,path);
        var obj=new GameObject("Saloon folded entry drapery");obj.transform.SetParent(root,false);obj.isStatic=true;
        obj.AddComponent<MeshFilter>().sharedMesh=mesh;
        var renderer=obj.AddComponent<MeshRenderer>();renderer.sharedMaterial=SaveMaterial("PorticoDrapery.mat",textile);renderer.shadowCastingMode=ShadowCastingMode.Off;renderer.receiveShadows=true;
        Debug.Log($"UNITY_SCENE_DRAPERY_READY vertices={vertices.Count} triangles={indices.Count/3}");
    }

    // Original project poster artwork becomes a softly folded balcony banner.
    // The positions are taken from the actual hotel placement and its veranda,
    // above the traversal height; this is static decoration without collision.
    static void AddHotelBanners(Transform root)
    {
        var shader=Shader.Find("Universal Render Pipeline/Lit");
        if(!shader)throw new InvalidDataException("Missing banner fabric shader");
        var material=new Material(shader){name="Copper Crossing woven sign"};
        material.SetTexture("_BaseMap",Need<Texture2D>(Transfer+"Environment/copper_banner.jpg"));
        material.SetColor("_BaseColor",Color.white);material.SetFloat("_Cull",0);material.SetFloat("_Smoothness",.19f);
        var verts=new System.Collections.Generic.List<Vector3>();
        var uvs=new System.Collections.Generic.List<Vector2>();
        var indices=new System.Collections.Generic.List<int>();
        // main hotel and the two outer hotel frontages use the same source
        // geometry, with their actual map transforms.
        void Add(Vector3 position,float yaw,float scale,float x)
        {
            var turn=Quaternion.Euler(0,yaw,0);const int nx=12,ny=14;
            int first=verts.Count;
            for(int j=0;j<=ny;j++)for(int i=0;i<=nx;i++){
                float u=(float)i/nx,v=(float)j/ny;
                float px=x+(u-.5f)*1.42f;
                float py=5.84f-v*1.72f-.16f*(1-Mathf.Abs(2*u-1))*Mathf.Pow(v,6);
                float pz=4.48f+Mathf.Sin(u*Mathf.PI*3.1f)*.075f*v;
                verts.Add(ConvertPoint(position+turn*(new Vector3(px,py,pz)*scale)));
                uvs.Add(new Vector2(u,1-v));
            }
            for(int j=0;j<ny;j++)for(int i=0;i<nx;i++){
                int a=first+j*(nx+1)+i,b=a+1,c=a+nx+1,d=c+1;
                // Reflected X basis. Front normals point toward the street.
                indices.AddRange(new[]{a,b,c,b,d,c});
            }
        }
        Add(new Vector3(-10.1f,0,12.3f),90f,.67f,4.46f);
        Add(new Vector3(-25.4f,0,-18f),90f,.69f,-4.46f);
        Add(new Vector3(25.4f,0,-18f),-90f,.69f,4.46f);
        var mesh=new Mesh{name="Copper Crossing balcony fabric"};mesh.SetVertices(verts);mesh.SetUVs(0,uvs);mesh.SetTriangles(indices,0);mesh.RecalculateNormals();mesh.RecalculateBounds();
        var path=Generated+"TownBanners.asset";var previous=AssetDatabase.LoadAssetAtPath<Mesh>(path);
        if(previous){EditorUtility.CopySerialized(mesh,previous);UnityEngine.Object.DestroyImmediate(mesh);mesh=previous;}else AssetDatabase.CreateAsset(mesh,path);
        var obj=new GameObject("Copper Crossing hotel banners");obj.transform.SetParent(root,false);obj.isStatic=true;
        obj.AddComponent<MeshFilter>().sharedMesh=mesh;
        var render=obj.AddComponent<MeshRenderer>();render.sharedMaterial=SaveMaterial("TownBanners.mat",material);render.shadowCastingMode=ShadowCastingMode.Off;render.receiveShadows=true;
        Debug.Log($"UNITY_TOWN_BANNER_ART_READY 3 vertices={verts.Count}");
    }

    // Three small, world-anchored dust volumes in sunlit circulation areas.
    // 108 quads total maximum; no lights, collisions, per-frame allocations
    // or post-process effects. Particle size stays below a few screen pixels.
    static void AddAtmosphericMotes(Transform root)
    {
        var shader=Shader.Find("CopperCrossing/AmbientDust");
        if(!shader)throw new InvalidDataException("Missing ambient dust shader");
        var material=SaveMaterial("FrontierDust.mat",new Material(shader));
        Vector3[] centers={new Vector3(0,1.3f,4.0f),new Vector3(-8.5f,1.4f,1.0f),new Vector3(9.5f,1.4f,-7.0f)};
        for(int i=0;i<centers.Length;i++)
        {
            var obj=new GameObject("Sunlit dust motes "+i);
            obj.transform.SetParent(root,false);obj.transform.localPosition=centers[i];
            var ps=obj.AddComponent<ParticleSystem>();ps.Stop(true,ParticleSystemStopBehavior.StopEmittingAndClear);
            var main=ps.main;main.loop=true;main.prewarm=true;main.duration=8;
            main.simulationSpace=ParticleSystemSimulationSpace.World;
            main.startLifetime=new ParticleSystem.MinMaxCurve(4.5f,7.0f);
            main.startSpeed=new ParticleSystem.MinMaxCurve(.025f,.075f);
            main.startSize=new ParticleSystem.MinMaxCurve(.018f,.047f);
            main.startColor=new ParticleSystem.MinMaxGradient(new Color(.96f,.80f,.58f,.28f),new Color(.83f,.88f,.95f,.50f));
            main.maxParticles=36;main.playOnAwake=true;
            var emission=ps.emission;emission.rateOverTime=6;
            var shape=ps.shape;shape.shapeType=ParticleSystemShapeType.Box;shape.scale=new Vector3(8,2.4f,8);
            var motion=ps.velocityOverLifetime;motion.enabled=true;motion.space=ParticleSystemSimulationSpace.World;
            motion.x=new ParticleSystem.MinMaxCurve(.035f,.09f);motion.y=new ParticleSystem.MinMaxCurve(.015f,.04f);
            motion.z=new ParticleSystem.MinMaxCurve(-.03f,.025f);
            var life=ps.colorOverLifetime;life.enabled=true;var gradient=new Gradient();
            gradient.SetKeys(new[]{new GradientColorKey(Color.white,0),new GradientColorKey(Color.white,1)},
                new[]{new GradientAlphaKey(0,0),new GradientAlphaKey(1,.22f),new GradientAlphaKey(.85f,.73f),new GradientAlphaKey(0,1)});
            life.color=new ParticleSystem.MinMaxGradient(gradient);
            var renderer=obj.GetComponent<ParticleSystemRenderer>();
            renderer.sharedMaterial=material;renderer.renderMode=ParticleSystemRenderMode.Billboard;
            renderer.shadowCastingMode=ShadowCastingMode.Off;renderer.receiveShadows=false;
            ps.useAutoRandomSeed=false;ps.randomSeed=(uint)(382+i*17);ps.Play();
        }
        Debug.Log("UNITY_AMBIENT_MOTES_READY 3 max=108 soft_alpha=true");
    }

    static void Environment(Transform root, Metadata data)
    {
        var shader=Shader.Find("Skybox/Panoramic");
        if(!shader) throw new InvalidOperationException("Panoramic sky shader unavailable");
        var sky = new Material(shader);
        sky.SetTexture("_MainTex",Need<Texture2D>(Transfer+"Environment/frontier_sky_baked.jpg"));
        sky.SetFloat("_Exposure",1.14f);
        var lighting=root.gameObject.AddComponent<CopperCrossingSceneLighting>();
        lighting.skybox=SaveMaterial("FrontierSky.mat",sky);
        lighting.ambientSky=Hex("#a4b9d1");
        lighting.ambientEquator=Hex("#77716d");
        lighting.ambientGround=Hex("#4e3b35");
        lighting.fogColor=Hex("#baa29a");

        var sun=new GameObject("Late afternoon");
        sun.transform.SetParent(root,false);
        Vector3 r=Vec(data.sun_rotation_godot);
        // Godot light points along local -Z; Unity along local +Z.
        var dir=Quaternion.Euler(r.x,-r.y,-r.z)*Vector3.back;
        sun.transform.rotation=Quaternion.LookRotation(dir);
        var light=sun.AddComponent<Light>();
        light.type=LightType.Directional;
        light.color=Hex("#ffe1bf");
        light.intensity=1.62f;
        light.shadows=LightShadows.Soft;
        light.shadowStrength=.94f;
        light.shadowBias=.05f;
        light.shadowNormalBias=.3f;
        lighting.sun=light;
        if(SceneManager.GetActiveScene()==root.gameObject.scene)lighting.Apply();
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
            lamp.intensity=3.0f;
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
        grade.postExposure.Override(.03f);
        grade.contrast.Override(28f);
        grade.saturation.Override(13f);
        if(!profile.TryGet(out Bloom bloom))
        {
            bloom=profile.Add<Bloom>(true);
            AssetDatabase.AddObjectToAsset(bloom,profile);
        }
        bloom.threshold.Override(1.22f);
        bloom.intensity.Override(.27f);
        component.sharedProfile=profile;
        EditorUtility.SetDirty(profile);
    }

    static bool CopperCrossingActorValidation(CopperCrossingMatch m)
    {return CopperCrossingMatch.ValidRoster(m.bots)&&m.playerCamera&&m.foreground&&m.hudFont&&m.objectiveRing&&m.skins.Length==4&&m.spawnBlue.Length==4&&m.spawnOrange.Length==4&&m.bots.All(a=>a.visual&&a.ready&&a.walk&&a.stride);}
    static AnimationClip ClipAsset(AnimationClip clip,string variant)
    {
        if(!clip)throw new InvalidDataException("Character motion missing");
        string path=Generated+"Motion_"+variant+"_"+clip.name+".anim";
        var result=AssetDatabase.LoadAssetAtPath<AnimationClip>(path);
        var copy=UnityEngine.Object.Instantiate(clip);copy.name=clip.name;copy.legacy=false;
        if(result){EditorUtility.CopySerialized(copy,result);UnityEngine.Object.DestroyImmediate(copy);return result;}
        AssetDatabase.CreateAsset(copy,path);return copy;
    }
    static CopperCrossingActor AddRanger(Transform root, Vector3 origin, int index)
    {
        bool male=index%2==0; bool blue=index<3;
        string variant=male?"m":"f";
        var actorRoot=new GameObject($"{(blue?"Blue":"Orange")} operative {index+1}");
        actorRoot.transform.SetParent(root,false);actorRoot.transform.position=ConvertPoint(origin);actorRoot.transform.rotation=Quaternion.Euler(0,blue?180:0,0);
        var obj=Model("Characters/ranger_"+variant+".gltf",actorRoot.transform,"Animated ranger mesh");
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
        // Same credited rig/bind matrices, higher quality surface geometry close to the camera.
        var presentation=actorRoot.AddComponent<CopperCrossingCharacterPresentation>();
        var mainSkin=obj.GetComponentsInChildren<SkinnedMeshRenderer>(true).Single();
        var lodSource=Need<GameObject>(Transfer+"Characters/ranger_"+variant+"_lod.gltf")
            .GetComponentsInChildren<SkinnedMeshRenderer>(true).Single();
        if(!mainSkin.sharedMesh||!lodSource.sharedMesh||mainSkin.bones.Length!=lodSource.bones.Length||
           !mainSkin.bones.Select(b=>b.name).SequenceEqual(lodSource.bones.Select(b=>b.name)))
            throw new InvalidDataException("Character LOD bone mismatch: "+variant);
        var hiBind=mainSkin.sharedMesh.bindposes;var loBind=lodSource.sharedMesh.bindposes;
        if(hiBind.Length!=loBind.Length)throw new InvalidDataException("Character LOD bind pose mismatch");
        for(int i=0;i<hiBind.Length;i++)for(int k=0;k<16;k++)if(Mathf.Abs(hiBind[i][k]-loBind[i][k])>.0001f)
            throw new InvalidDataException("Character LOD bind matrix mismatch");
        presentation.skin=mainSkin;presentation.closeMesh=mainSkin.sharedMesh;presentation.distantMesh=lodSource.sharedMesh;
        Transform Bone(string name)=>obj.GetComponentsInChildren<Transform>(true).Single(t=>t.name==name);
        presentation.leftHand=Bone("LeftHand");presentation.rightHand=Bone("RightHand");
        presentation.leftShoulder=Bone("LeftArm");presentation.rightShoulder=Bone("RightArm");
        var emitter=Model("FictionalProps/emitter_carbine_v3_lod.gltf",obj.transform,"Original game art");
        emitter.transform.localScale=Vector3.one*.52f;
        presentation.decoration=emitter.transform;
        presentation.RefreshArtPose();
        Debug.Log($"UNITY_CHARACTER_PRESENTATION_READY index={index+1} detail={presentation.closeMesh.vertexCount} distant={presentation.distantMesh.vertexCount}");
        var actor=actorRoot.AddComponent<CopperCrossingActor>();actor.team=blue?0:1;actor.slot=blue?index+1:index-3;actor.visual=obj;
        actor.ready=ClipAsset(clips.FirstOrDefault(x=>x.name.IndexOf("Ready",StringComparison.OrdinalIgnoreCase)>=0),variant);
        actor.walk=ClipAsset(clips.FirstOrDefault(x=>x.name.IndexOf("Walk",StringComparison.OrdinalIgnoreCase)>=0),variant);
        actor.stride=ClipAsset(clips.FirstOrDefault(x=>x.name.IndexOf("Stride",StringComparison.OrdinalIgnoreCase)>=0),variant);
        return actor;
    }
}
