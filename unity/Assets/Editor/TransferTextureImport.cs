using System.IO;
using UnityEditor;
using UnityEngine;

/// <summary>Keep mobile textures native, mipmapped and GPU-compressed.</summary>
public sealed class TransferTextureImport : AssetPostprocessor
{
    void OnPreprocessTexture()
    {
        if (!assetPath.StartsWith("Assets/Transfer/")) return;
        var importer=(TextureImporter)assetImporter;
        string stem=Path.GetFileNameWithoutExtension(assetPath);
        bool linear=stem.EndsWith("_linear")||stem.EndsWith("_normal");
        // glTFast's shaders sample raw glTF normal RGB, not Unity's swizzled normal-map importer.
        importer.textureType=TextureImporterType.Default;
        importer.sRGBTexture=!linear;
        importer.mipmapEnabled=true;
        importer.isReadable=false;
        importer.textureCompression=TextureImporterCompression.Compressed;
        importer.anisoLevel=4;
        importer.wrapMode=TextureWrapMode.Repeat;
        var android=importer.GetPlatformTextureSettings("Android");
        android.overridden=true;
        // ASTC 6x6 is a compact mobile profile; use 4x4 for close-up character and foreground art.
        android.format=(assetPath.Contains("/Characters/")||assetPath.Contains("/FictionalProps/"))?
            TextureImporterFormat.ASTC_4x4:TextureImporterFormat.ASTC_6x6;
        android.maxTextureSize=4096;
        android.compressionQuality=80;
        importer.SetPlatformTextureSettings(android);
    }
}
