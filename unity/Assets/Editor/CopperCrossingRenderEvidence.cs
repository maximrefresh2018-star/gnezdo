using System;
using System.IO;
using System.Security.Cryptography;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEditor;

/// <summary>Capture actual URP editor frames from the generated scene for private QA.
/// These are editor renders, not on-device screenshots or performance measurements.
/// Output in numbered log records so QA evidence survives ordinary build-log export.
/// </summary>
public static class CopperCrossingRenderEvidence
{
    const int Width=1280, Height=720, ChunkSize=2048;
    public static void Capture()
    {
        Camera camera=Camera.main;
        if(!camera) throw new InvalidOperationException("The generated visual-lab camera is missing.");
        if(SystemInfo.graphicsDeviceType==GraphicsDeviceType.Null)
            throw new InvalidOperationException("Unity render QA needs a graphics device, not -nographics.");
        var savedPosition=camera.transform.position;
        var savedRotation=camera.transform.rotation;
        var savedTarget=camera.targetTexture;
        var savedActive=RenderTexture.active;
        var target=new RenderTexture(Width, Height, 24, RenderTextureFormat.ARGB32, RenderTextureReadWrite.sRGB);
        target.name="Copper Crossing QA camera frame";
        var pixels=new Texture2D(Width,Height,TextureFormat.RGB24,false,false);
        try
        {
            if(!target.Create()) throw new IOException("Unable to allocate visual QA render texture.");
            CopperCrossingVisualLab.SetPlazaPose(camera.transform);
            Render(camera,target,pixels,"plaza");
            camera.transform.position = new Vector3(1.1f,1.72f,6.5f);
            camera.transform.rotation = Quaternion.LookRotation(new Vector3(-Mathf.Sin(.47f)*Mathf.Cos(.025f),Mathf.Sin(.025f),-Mathf.Cos(.47f)*Mathf.Cos(.025f)),Vector3.up);
            Render(camera,target,pixels,"plaza_alt");
            Debug.Log("UNITY_EDITOR_RENDER_EVIDENCE_PASS 2");
            CaptureIndividualCharacters(camera,target,pixels);
        }
        finally
        {
            camera.targetTexture=savedTarget;
            camera.transform.SetPositionAndRotation(savedPosition,savedRotation);
            RenderTexture.active=savedActive;
            target.Release();
            UnityEngine.Object.DestroyImmediate(target);
            UnityEngine.Object.DestroyImmediate(pixels);
        }
    }

    // Called only by the actual PlayMode test. The original, live Canvas and
    // its actual text/actions are captured, not a separately drawn UI mockup.
    // Temporarily bind the overlay canvas to the capture camera so a batch
    // URP camera render includes it without relying on WaitForEndOfFrame.
    public static void CaptureRuntimeHud(string id)
    {
        if(!Application.isPlaying||!id.StartsWith("runtime_",StringComparison.Ordinal))
            throw new InvalidOperationException("Runtime HUD QA requires PlayMode");
        var camera=Camera.main;
        var hud=GameObject.Find("Copper HUD");
        var canvas=hud?hud.GetComponent<Canvas>():null;
        if(!camera||!canvas)throw new InvalidDataException("Real HUD or camera missing");
        var oldMode=canvas.renderMode;var oldCamera=canvas.worldCamera;
        var oldDistance=canvas.planeDistance;var oldTarget=camera.targetTexture;
        var oldActive=RenderTexture.active;
        var target=new RenderTexture(Width,Height,24,RenderTextureFormat.ARGB32,RenderTextureReadWrite.sRGB);
        var pixels=new Texture2D(Width,Height,TextureFormat.RGB24,false,false);
        try{
            if(!target.Create())throw new IOException("Runtime frame allocation failed");
            camera.targetTexture=target;
            canvas.renderMode=RenderMode.ScreenSpaceCamera;canvas.worldCamera=camera;
            canvas.planeDistance=Mathf.Max(camera.nearClipPlane+.05f,.14f);
            Canvas.ForceUpdateCanvases();
            Render(camera,target,pixels,id);
            Debug.Log("UNITY_RUNTIME_HUD_CAPTURED "+id);
        }finally{
            canvas.renderMode=oldMode;canvas.worldCamera=oldCamera;canvas.planeDistance=oldDistance;
            camera.targetTexture=oldTarget;RenderTexture.active=oldActive;
            Canvas.ForceUpdateCanvases();target.Release();
            UnityEngine.Object.Destroy(target);UnityEngine.Object.Destroy(pixels);
        }
    }

    static void CaptureIndividualCharacters(Camera camera,RenderTexture target,Texture2D pixels)
    {
        var match=UnityEngine.Object.FindFirstObjectByType<CopperCrossingMatch>();
        if(!match||match.bots.Length!=7)throw new InvalidDataException("Character render roster missing");
        var oldMask=camera.cullingMask;var oldFlags=camera.clearFlags;
        var oldColor=camera.backgroundColor;var oldFov=camera.fieldOfView;
        bool foreground=match.foreground.activeSelf;
        var sun=RenderSettings.sun;
        if(!sun)throw new InvalidDataException("Missing scene light for isolated portrait QA");
        var oldSunRotation=sun.transform.rotation;
        var oldSunColor=sun.color;var oldSunIntensity=sun.intensity;
        var oldSunShadows=sun.shadows;var oldFog=RenderSettings.fog;
        var oldAmbient=RenderSettings.ambientIntensity;
        var fillObject=new GameObject("Temporary portrait fill");
        var fill=fillObject.AddComponent<Light>();
        fill.type=LightType.Directional;fill.color=new Color(.79f,.87f,1f);
        fill.intensity=.72f;fill.shadows=LightShadows.None;fill.cullingMask=1<<30;
        try{
            match.foreground.SetActive(false);
            camera.clearFlags=CameraClearFlags.SolidColor;
            camera.backgroundColor=new Color(.28f,.32f,.37f);
            // Studio lights affect these isolated QA images only. Keep the
            // actual scene composition and lighting unchanged after capture.
            sun.color=new Color(1f,.96f,.9f);sun.intensity=2.1f;
            sun.shadows=LightShadows.None;RenderSettings.fog=false;
            RenderSettings.ambientIntensity=1f;
            camera.cullingMask=1<<30;camera.fieldOfView=36;
            int accepted=0;
            for(int i=0;i<match.bots.Length;i++)
            {
                var actor=match.bots[i];var art=actor.GetComponent<CopperCrossingCharacterPresentation>();
                if(!art||!art.closeMesh)throw new InvalidDataException("Missing close character art");
                art.RefreshArtPose();art.skin.sharedMesh=art.closeMesh;
                var pieces=actor.visual.GetComponentsInChildren<Transform>(true);
                int[] layers=new int[pieces.Length];
                for(int k=0;k<pieces.Length;k++){layers[k]=pieces[k].gameObject.layer;pieces[k].gameObject.layer=30;}
                try{
                    var center=actor.transform.position+Vector3.up*1.28f;
                    Vector3 hands=(art.leftHand.position+art.rightHand.position)*.5f;
                    Vector3 shoulders=(art.leftShoulder.position+art.rightShoulder.position)*.5f;
                    Vector3 front=Vector3.ProjectOnPlane(hands-shoulders,Vector3.up).normalized;
                    if(front.sqrMagnitude<.1f)front=actor.transform.forward;
                    var direction=(front+Vector3.Cross(Vector3.up,front)*.36f).normalized;
                    camera.transform.position=center+direction*2.15f+Vector3.up*.12f;
                    camera.transform.rotation=Quaternion.LookRotation(center-camera.transform.position,Vector3.up);
                    Vector3 side=Vector3.Cross(Vector3.up,direction).normalized;
                    sun.transform.rotation=Quaternion.LookRotation(-(direction+side*.36f+Vector3.up*.62f),Vector3.up);
                    fill.transform.rotation=Quaternion.LookRotation(-(direction-side*.8f+Vector3.up*.25f),Vector3.up);
                    if(Render(camera,target,pixels,$"character_{i+1:D2}"))accepted++;
                }finally{
                    for(int k=0;k<pieces.Length;k++)pieces[k].gameObject.layer=layers[k];
                }
            }
            if(accepted!=match.bots.Length)
                throw new InvalidDataException($"Character render quality {accepted}/{match.bots.Length}. All individual frames were saved for review.");
            Debug.Log("UNITY_CHARACTER_RENDER_EVIDENCE_PASS 7");
        }finally{
            UnityEngine.Object.DestroyImmediate(fillObject);
            sun.transform.rotation=oldSunRotation;sun.color=oldSunColor;
            sun.intensity=oldSunIntensity;sun.shadows=oldSunShadows;
            RenderSettings.fog=oldFog;RenderSettings.ambientIntensity=oldAmbient;
            match.foreground.SetActive(foreground);
            camera.cullingMask=oldMask;camera.clearFlags=oldFlags;camera.backgroundColor=oldColor;camera.fieldOfView=oldFov;
        }
    }

    static bool Render(Camera camera,RenderTexture target,Texture2D pixels,string id)
    {
        // Use the supported URP camera render request and include its actual post-processing.
        var request=new UniversalRenderPipeline.SingleCameraRequest { destination=target };
        if(!RenderPipeline.SupportsRenderRequest(camera,request))
            throw new InvalidOperationException("The active URP pipeline cannot capture a single camera.");
        // Warm up and bind all imported material textures before reading.
        // The first capture in QA #3 showed provisional material colors.
        for(int pass=0;pass<3;pass++)
            RenderPipeline.SubmitRenderRequest(camera,request);
        RenderTexture.active=target;
        pixels.ReadPixels(new Rect(0,0,Width,Height),0,0,false);
        pixels.Apply(false,false);
        Color32[] data=pixels.GetPixels32();
        double sum=0,squares=0;
        int pink=0;
        foreach(var c in data)
        {
            double l=.2126*c.r+.7152*c.g+.0722*c.b;
            sum+=l; squares+=l*l;
            if(c.r>220 && c.b>220 && c.g<50) pink++;
        }
        double mean=sum/data.Length;
        double deviation=Math.Sqrt(Math.Max(0,squares/data.Length-mean*mean));
        double pinkFraction=(double)pink/data.Length;
        bool portrait=id.StartsWith("character_",StringComparison.Ordinal);
        bool valid=true;
        if(portrait)
        {
            // Uniform background cannot pass on its own. Count visible pixels
            // that differ materially from the corner background and require
            // enough portrait coverage plus useful contrast within the subject.
            var background=data[0];int visible=0;double subjectSum=0,subjectSquares=0;
            foreach(var c in data)
            {
                if(Math.Abs(c.r-background.r)+Math.Abs(c.g-background.g)+Math.Abs(c.b-background.b)<30)continue;
                double l=.2126*c.r+.7152*c.g+.0722*c.b;
                visible++;subjectSum+=l;subjectSquares+=l*l;
            }
            double coverage=(double)visible/data.Length;
            double subjectMean=visible==0?0:subjectSum/visible;
            double subjectSpread=visible==0?0:Math.Sqrt(Math.Max(0,subjectSquares/visible-subjectMean*subjectMean));
            if(coverage<.08||coverage>.8||subjectMean<35||subjectSpread<13)
                valid=false;
            Debug.Log($"UNITY_QA_PORTRAIT_SUBJECT {id} coverage={coverage:P1} mean={subjectMean:F1} spread={subjectSpread:F1}");
        }
        if(mean<6 || mean>249 || deviation<8 || pinkFraction>.05)valid=false;
        if(!portrait&&!valid)
            throw new InvalidDataException($"Invalid rendered evidence {id}: mean={mean:F1}, spread={deviation:F1}, pink={pinkFraction:P2}");
        byte[] image=pixels.EncodeToJPG(84);
        if(image==null || image.Length<8000) throw new InvalidDataException("Rendered image is missing or unexpectedly small.");
        string sha;
        using(var hash=SHA256.Create()) sha=BitConverter.ToString(hash.ComputeHash(image)).Replace("-","").ToLowerInvariant();
        string encoded=Convert.ToBase64String(image);
        int chunks=(encoded.Length+ChunkSize-1)/ChunkSize;
        Debug.Log($"UNITY_QA_FRAME_BEGIN {id} {Width} {Height} {image.Length} {sha} {chunks}");
        for(int i=0;i<chunks;i++)
        {
            int start=i*ChunkSize;
            Debug.Log($"UNITY_QA_FRAME_CHUNK {id} {i:D4} {encoded.Substring(start,Math.Min(ChunkSize,encoded.Length-start))}");
        }
        Debug.Log($"UNITY_QA_FRAME_END {id} {chunks} mean={mean:F1} spread={deviation:F1} pink={pinkFraction:P2}");
        if(!valid)Debug.LogWarning($"UNITY_QA_PORTRAIT_REVIEW {id}");
        return valid;
    }
}
