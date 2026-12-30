using System;
using System.Collections;
using System.Reflection;
using NUnit.Framework;
using UnityEngine;
using UnityEngine.SceneManagement;
using UnityEngine.TestTools;

namespace CopperCrossingTests
{
    // Run against the same generated arena and production components packaged in the APK.
    // Test assembly is excluded from an ordinary Android build. No mock game simulation.
    public sealed class OfflineMatchPlayMode : IPrebuildSetup
    {
        const string ScenePath = "Assets/Generated/PlayModeArena.unity";
        static Type GetTypeFrom(string name, string asm)
        {
            var t=Type.GetType(name+", "+asm);
            Assert.That(t,Is.Not.Null,"Missing compiled production type "+name);
            return t;
        }
        public void Setup()
        {
#if UNITY_EDITOR
            // UBA runs tests before the normal pre-export hook. Generate the same game scene
            // from the already prepared transfer assets before entering Play Mode.
            var t=GetTypeFrom("CopperCrossingScene","Assembly-CSharp-Editor");
            t.GetMethod("BuildSceneForTests",BindingFlags.Public|BindingFlags.Static).Invoke(null,null);
            // The test runner must not remain alive indefinitely if it loses its execution scene.
            GetTypeFrom("CopperCrossingPlayModeWatchdog","Assembly-CSharp-Editor")
                .GetMethod("Arm",BindingFlags.Public|BindingFlags.Static).Invoke(null,null);
            Debug.Log("COPPER_PLAYMODE_SETUP_READY");
#endif
        }
        static T Prop<T>(object instance,string name) => (T)instance.GetType().GetProperty(name).GetValue(instance);
        static T Field<T>(object instance,string name) => (T)instance.GetType().GetField(name).GetValue(instance);
        static object Call(object instance,string name,params object[] args) => instance.GetType().GetMethod(name,BindingFlags.Instance|BindingFlags.Public).Invoke(instance,args);
        static float PlanarDistance(Vector3 a,Vector3 b) => new Vector2(a.x-b.x,a.z-b.z).magnitude;
        static Component FindMatch()
        {
            var type=GetTypeFrom("CopperCrossingMatch","Assembly-CSharp");
            return (Component)UnityEngine.Object.FindObjectOfType(type);
        }
        static void PressActualButton(string panel,string label)
        {
            var group=GameObject.Find(panel);Assert.That(group,Is.Not.Null,"Panel inactive: "+panel);
            // Transform.Find treats "/" as a path separator, even when it is
            // literally part of the production UI label "SETTINGS / STYLE".
            // Identify the exact, active direct child; do not skip the UI action.
            Transform child=null;
            foreach(Transform candidate in group.transform)
            {
                if(!string.Equals(candidate.name,label,StringComparison.Ordinal))continue;
                Assert.That(child,Is.Null,"Ambiguous direct UI child: "+label);
                child=candidate;
            }
            Assert.That(child,Is.Not.Null,"Button missing: "+label);
            Assert.That(child.gameObject.activeInHierarchy,Is.True,"Inactive UI button: "+label);
            var button=child.GetComponent("Button");Assert.That(button,Is.Not.Null,"Not a native UI button: "+label);
            Assert.That((bool)button.GetType().GetMethod("IsInteractable",Type.EmptyTypes).Invoke(button,null),Is.True,"Disabled UI button: "+label);
            var clicks=button.GetType().GetProperty("onClick").GetValue(button);
            clicks.GetType().GetMethod("Invoke",Type.EmptyTypes).Invoke(clicks,null);
        }
        static void RuntimeFrame(string id)
        {
#if UNITY_EDITOR
            try{
                GetTypeFrom("CopperCrossingRenderEvidence","Assembly-CSharp-Editor")
                    .GetMethod("CaptureRuntimeHud",BindingFlags.Public|BindingFlags.Static).Invoke(null,new object[]{id});
            }catch(Exception e){Debug.LogWarning("UNITY_RUNTIME_HUD_CAPTURE_REVIEW "+id+" "+e.GetBaseException().Message);}
#endif
        }
        [UnityTest,Timeout(120000)]
        public IEnumerator RealArenaBootsAndRunsOfflineMatch()
        {
            Debug.Log("COPPER_PLAYMODE_ENTERED");
#if UNITY_EDITOR
            yield return UnityEditor.SceneManagement.EditorSceneManager.LoadSceneAsyncInPlayMode(ScenePath,new LoadSceneParameters(LoadSceneMode.Additive));
#else
            yield return SceneManager.LoadSceneAsync("SampleScene",LoadSceneMode.Additive);
#endif
#if UNITY_EDITOR
            var arena=SceneManager.GetSceneByPath(ScenePath);
#else
            var arena=SceneManager.GetSceneByName("SampleScene");
#endif
            Assert.That(arena.IsValid()&&arena.isLoaded,Is.True);
            if(SceneManager.GetActiveScene()!=arena)SceneManager.SetActiveScene(arena);
            Assert.That(SceneManager.GetActiveScene(),Is.EqualTo(arena));
            yield return null;
            var match=FindMatch();Assert.That(match,Is.Not.Null,"Generated offline scene didn't load");
            var bots=Field<Array>(match,"bots");Assert.That(bots.Length,Is.EqualTo(7));
            Assert.That(GameObject.Find("Home"),Is.Not.Null,"Lobby canvas not active");
            var player=Prop<Component>(match,"Player");Assert.That(player,Is.Not.Null,"Local player was not initialized");
            int blue=1,orange=0;foreach(Component b in bots){if(Field<int>(b,"team")==0)blue++;else orange++;}
            Assert.That(blue,Is.EqualTo(4));Assert.That(orange,Is.EqualTo(4));
            RuntimeFrame("runtime_home");
            PressActualButton("Home","SETTINGS / STYLE");yield return null;
            Assert.That(GameObject.Find("Settings"),Is.Not.Null);
            int skinBefore=Prop<int>(match,"SkinIndex");
            PressActualButton("Settings","NEXT STYLE");yield return null;
            Assert.That(Prop<int>(match,"SkinIndex"),Is.EqualTo((skinBefore+1)%4));
            RuntimeFrame("runtime_style");
            for(int i=0;i<3;i++)PressActualButton("Settings","NEXT STYLE");
            Assert.That(Prop<int>(match,"SkinIndex"),Is.EqualTo(skinBefore));
            PressActualButton("Settings","BACK");yield return null;
            PressActualButton("Home","CONTROL POINT");yield return null;
            Assert.That(Prop<bool>(match,"InMatch"),Is.True);
            Debug.Log("COPPER_NATIVE_UI_PASS home=true settings=true style=true start=true");Assert.That(GameObject.Find("Match"),Is.Not.Null,"Match HUD did not activate");
            var matchPanel=GameObject.Find("Match");
            foreach(var label in new[]{"≡","◎","PULSE","↻","+"}){
                var icon=matchPanel.transform.Find(label+"/Native icon");Assert.That(icon,Is.Not.Null,"Missing generated glyph for "+label);
                var image=icon.GetComponent("Image");Assert.That(image,Is.Not.Null);
                Assert.That(image.GetType().GetProperty("sprite").GetValue(image),Is.Not.Null);
            }
            Debug.Log("COPPER_NATIVE_HUD_GLYPHS_PASS 5");
            // Check the actual live numeric text elements, not solely the
            // match fields: the prior rendered QA frame had a clipped 1000.
            foreach(var pair in new[]{new[]{"health value","1000"},new[]{"shield value","500"},new[]{"magazine/ammo value","27 / 95"},new[]{"+/med value","3"}})
            {
                var value=matchPanel.transform.Find(pair[0]);Assert.That(value,Is.Not.Null,"Missing native HUD value: "+pair[0]);
                var label=value.GetComponent("Text");Assert.That(label,Is.Not.Null);
                Assert.That(Prop<string>(label,"text"),Is.EqualTo(pair[1]));
                var size=(RectTransform)value;
                Assert.That(Prop<float>(label,"preferredWidth"),Is.LessThanOrEqualTo(size.rect.width+1f),"Numeric label width clips "+pair[0]);
                Assert.That(Prop<float>(label,"preferredHeight"),Is.LessThanOrEqualTo(size.rect.height+1f),"Numeric label height clips "+pair[0]);
            }
            Debug.Log("COPPER_NATIVE_HUD_VALUES_PASS 4");
            Assert.That(Prop<int>(match,"Ammo"),Is.EqualTo(27));Assert.That(Prop<int>(match,"Reserve"),Is.EqualTo(95));
            Assert.That(Field<float>(player,"health"),Is.EqualTo(1000));
            var starts=new Vector3[bots.Length];for(int i=0;i<bots.Length;i++)starts[i]=((Component)bots.GetValue(i)).transform.position;
            float startTime=Prop<float>(match,"Remaining");
            float deadline=Time.realtimeSinceStartup+65f;
            for(int i=0;i<5000&&startTime-Prop<float>(match,"Remaining")<8f&&Time.realtimeSinceStartup<deadline;i++)yield return null;
            Assert.That(startTime-Prop<float>(match,"Remaining"),Is.GreaterThan(7.5f),"Active match clock did not advance");
            int moved=0,blueMoved=0,orangeMoved=0;float maxTravel=0;
            float[] minX={float.PositiveInfinity,float.PositiveInfinity},maxX={float.NegativeInfinity,float.NegativeInfinity};
            for(int i=0;i<bots.Length;i++){
                var b=(Component)bots.GetValue(i);float d=PlanarDistance(starts[i],b.transform.position);int team=Field<int>(b,"team");if(d>.6f){moved++;if(team==0)blueMoved++;else orangeMoved++;}
                maxTravel=Mathf.Max(maxTravel,d);minX[team]=Mathf.Min(minX[team],b.transform.position.x);maxX[team]=Mathf.Max(maxX[team],b.transform.position.x);
                Debug.Log($"COPPER_BOT_OPENING team={team} slot={Field<int>(b,"slot")} start={starts[i]} end={b.transform.position} travel={d:F2}");
                Assert.That(b.transform.position.y,Is.GreaterThan(-1.0f),"Bot passed through the arena floor");
                Assert.That(Mathf.Abs(b.transform.position.x),Is.LessThan(27.5f),"Bot escaped the arena");
            }
            Assert.That(moved,Is.GreaterThanOrEqualTo(4),"Insufficient bot movement in a real running scene");
            Assert.That(blueMoved,Is.GreaterThanOrEqualTo(2),"Blue team did not use two moving actors");
            Assert.That(orangeMoved,Is.GreaterThanOrEqualTo(2),"Orange team did not use two moving actors");
            Assert.That(maxX[0]-minX[0],Is.GreaterThan(2.5f),"Blue bots bunched into one lane");
            Assert.That(maxX[1]-minX[1],Is.GreaterThan(2.5f),"Orange bots bunched into one lane");
            Debug.Log($"COPPER_OPENING_SPACING blue_width={maxX[0]-minX[0]:F2} orange_width={maxX[1]-minX[1]:F2}");
            RuntimeFrame("runtime_match");
            Call(match,"TogglePause");yield return null;
            Assert.That(Prop<bool>(match,"Paused"),Is.True);Assert.That(GameObject.Find("Pause"),Is.Not.Null);
            float frozen=Prop<float>(match,"Remaining");for(int f=0;f<3;f++)yield return null;
            Assert.That(Prop<float>(match,"Remaining"),Is.EqualTo(frozen),"Pause failed to stop the match clock");
            // Exercise the same collision-based movement method used by native input.
            Vector3 p0=player.transform.position;for(int f=0;f<25;f++)Call(player,"Move",Vector3.back*2.7f,.02f);
            Assert.That(PlanarDistance(p0,player.transform.position),Is.GreaterThan(.3f),"Local controller did not move");
            for(int f=0;f<25;f++)Call(player,"Move",Vector3.zero,.02f);
            Assert.That(Prop<float>(player,"Speed"),Is.LessThan(.15f),"Movement failed to come to rest");
            Call(match,"TogglePause");yield return null;
            Component enemy=null;foreach(Component b in bots)if(Field<int>(b,"team")==1){enemy=b;break;}
            Assert.That(enemy,Is.Not.Null);Call(match,"Respawn",enemy);float oldShield=Field<float>(enemy,"shield");Call(match,"Damage",enemy,100f,0);
            Assert.That(Field<float>(enemy,"shield"),Is.LessThan(oldShield));
            // A game-rule operation is tested, not a real-world action.
            int score=Prop<int>(match,"BlueScore");Call(match,"Damage",enemy,2000f,0);
            Assert.That(Prop<bool>(enemy,"Alive"),Is.False);Assert.That(Prop<int>(match,"BlueScore"),Is.GreaterThan(score));
            deadline=Time.realtimeSinceStartup+40f;
            for(int i=0;i<5000&&!Prop<bool>(enemy,"Alive")&&Time.realtimeSinceStartup<deadline;i++)yield return null;
            Assert.That(Prop<bool>(enemy,"Alive"),Is.True,"Respawn never restored the actor");
            Call(match,"ReturnToMenu");yield return null;
            Assert.That(GameObject.Find("Home"),Is.Not.Null);Assert.That(Prop<bool>(match,"InMatch"),Is.False);
            Call(match,"StartRound",false);yield return null;
            Assert.That(Prop<bool>(match,"ObjectiveMode"),Is.False);Assert.That(Prop<int>(match,"BlueScore"),Is.EqualTo(0));
            Call(match,"ReturnToMenu");
            Debug.Log($"COPPER_REAL_PLAYMODE_PASS roster=8 active_bots={moved} max_travel={maxTravel:F2} pause=true movement=true respawn=true modes=2");
#if UNITY_EDITOR
            GetTypeFrom("CopperCrossingPlayModeWatchdog","Assembly-CSharp-Editor")
                .GetMethod("Disarm",BindingFlags.Public|BindingFlags.Static).Invoke(null,null);
#endif
        }
    }
}
