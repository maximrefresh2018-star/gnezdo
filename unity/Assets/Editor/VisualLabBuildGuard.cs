using System.IO;
using UnityEditor;
using UnityEditor.Build;
using UnityEditor.Build.Reporting;
using UnityEngine;
using UnityEngine.SceneManagement;

// Fail closed if cloud pre-export is skipped or the match is not serialized.
public sealed class VisualLabBuildGuard : IPreprocessBuildWithReport,IProcessSceneWithReport
{
    public int callbackOrder => -999;
    public void OnPreprocessBuild(BuildReport report)
    {
        if (!File.Exists("Assets/Transfer/CopperCrossingWorld.gltf") ||
            !File.Exists("Assets/Generated/FrontierGrade.asset") ||
            !File.Exists("Assets/Scenes/SampleScene.unity"))
            throw new BuildFailedException("Offline arena inputs have not been generated. Run the pre-build and pre-export steps.");
        if (!File.ReadAllText("Assets/Scenes/SampleScene.unity").Contains("Copper Crossing | Native URP offline arena"))
            throw new BuildFailedException("The generated world scene is missing. Do not build the blank Unity template.");
        Debug.Log("UNITY_VISUAL_BUILD_GUARD_PASS");
    }
    public void OnProcessScene(Scene scene,BuildReport report)
    {
        if(!BuildPipeline.isBuildingPlayer||scene.path!="Assets/Scenes/SampleScene.unity")return;
        CopperCrossingMatch match=null;
        foreach(var root in scene.GetRootGameObjects())if(root.TryGetComponent<CopperCrossingMatch>(out var m))match=m;
        if(!match||!CopperCrossingMatch.ValidRoster(match.bots)||match.nodes.Length!=244||match.edges.Length!=1756||!match.playerCamera||!match.objectiveRing||!match.hudFont)
            throw new BuildFailedException("Serialized offline game scene not populated.");
        Debug.Log("UNITY_OFFLINE_MATCH_BUILD_GUARD_PASS");
    }
}
