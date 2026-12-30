using System.IO;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEngine;

/// <summary>Fail closed: a missed pre-export hook cannot publish the blank template.</summary>
public sealed class VisualLabBuildGuard : IPreprocessBuildWithReport
{
    public int callbackOrder => -999;
    public void OnPreprocessBuild(BuildReport report)
    {
        if (!File.Exists("Assets/Transfer/CopperCrossingWorld.gltf") ||
            !File.Exists("Assets/Generated/FrontierGrade.asset") ||
            !File.Exists("Assets/Scenes/SampleScene.unity"))
            throw new BuildFailedException("Visual lab inputs have not been generated. Run the pre-build and pre-export steps.");
        if (!File.ReadAllText("Assets/Scenes/SampleScene.unity").Contains("Copper Crossing | Native URP visual lab"))
            throw new BuildFailedException("The generated world scene is missing. Do not build the blank Unity template.");
        Debug.Log("UNITY_VISUAL_BUILD_GUARD_PASS");
    }
}
