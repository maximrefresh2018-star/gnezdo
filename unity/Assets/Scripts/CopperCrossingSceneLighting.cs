using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.SceneManagement;

// The environment belongs to its arena, including when the test loads the arena additively.
public sealed class CopperCrossingSceneLighting : MonoBehaviour
{
    public Material skybox;
    public Light sun;
    public Color ambientSky,ambientEquator,ambientGround,fogColor;
    void OnEnable()
    {
        SceneManager.activeSceneChanged+=OnActiveSceneChanged;
        if(SceneManager.GetActiveScene()==gameObject.scene)Apply();
    }
    void OnDisable(){ SceneManager.activeSceneChanged-=OnActiveSceneChanged; }
    void OnActiveSceneChanged(Scene previous,Scene next){if(next==gameObject.scene)Apply();}
    public void Apply()
    {
        RenderSettings.skybox=skybox;
        RenderSettings.sun=sun;
        RenderSettings.ambientMode=AmbientMode.Trilight;
        RenderSettings.ambientSkyColor=ambientSky;
        RenderSettings.ambientEquatorColor=ambientEquator;
        RenderSettings.ambientGroundColor=ambientGround;
        RenderSettings.ambientIntensity=.76f;
        RenderSettings.fog=true;
        RenderSettings.fogMode=FogMode.Exponential;
        RenderSettings.fogColor=fogColor;
        RenderSettings.fogDensity=.0027f;
    }
}
