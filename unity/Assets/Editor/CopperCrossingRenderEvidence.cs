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

    static void CaptureIndividualCharacters(Camera camera,RenderTexture target,Texture2D pixels)
    {
        var match=UnityEngine.Object.FindFirstObjectByType<CopperCrossingMatch>();
        if(!match||match.bots.Length!=7)throw new InvalidDataException("Character render roster missing");
        var oldMask=camera.cullingMask;var oldFlags=camera.clearFlags;
        var oldColor=camera.backgroundColor;var oldFov=camera.fieldOfView;
        bool foreground=match.foreground.activeSelf;
        try{
            match.foreground.SetActive(false);
            camera.clearFlags=CameraClearFlags.SolidColor;
            camera.backgroundColor=new Color(.18f,.21f,.25f);
            camera.cullingMask=1<<30;camera.fieldOfView=36;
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
                    Render(camera,target,pixels,$"character_{i+1:D2}");
                }finally{
                    for(int k=0;k<pieces.Length;k++)pieces[k].gameObject.layer=layers[k];
                }
            }
            Debug.Log("UNITY_CHARACTER_RENDER_EVIDENCE_PASS 7");
        }finally{
            match.foreground.SetActive(foreground);
            camera.cullingMask=oldMask;camera.clearFlags=oldFlags;camera.backgroundColor=oldColor;camera.fieldOfView=oldFov;
        }
    }

    static void Render(Camera camera,RenderTexture target,Texture2D pixels,string id)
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
        if(mean<6 || mean>249 || deviation<8 || pinkFraction>.05)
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
    }
}
