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
        const string ScenePath = "Assets/Scenes/SampleScene.unity";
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
            t.GetMethod("BuildScene",BindingFlags.Public|BindingFlags.Static).Invoke(null,null);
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
        [UnityTest,Timeout(120000)]
        public IEnumerator RealArenaBootsAndRunsOfflineMatch()
        {
#if UNITY_EDITOR
            yield return UnityEditor.SceneManagement.EditorSceneManager.LoadSceneAsyncInPlayMode(ScenePath,new LoadSceneParameters(LoadSceneMode.Single));
#else
            yield return SceneManager.LoadSceneAsync("SampleScene",LoadSceneMode.Single);
#endif
            yield return null;
            var match=FindMatch();Assert.That(match,Is.Not.Null,"Generated offline scene didn't load");
            var bots=Field<Array>(match,"bots");Assert.That(bots.Length,Is.EqualTo(7));
            Assert.That(GameObject.Find("Home"),Is.Not.Null,"Lobby canvas not active");
            var player=Prop<Component>(match,"Player");Assert.That(player,Is.Not.Null,"Local player was not initialized");
            int blue=1,orange=0;foreach(Component b in bots){if(Field<int>(b,"team")==0)blue++;else orange++;}
            Assert.That(blue,Is.EqualTo(4));Assert.That(orange,Is.EqualTo(4));
            Call(match,"StartRound",true);yield return null;
            Assert.That(Prop<bool>(match,"InMatch"),Is.True);Assert.That(GameObject.Find("Match"),Is.Not.Null,"Match HUD did not activate");
            Assert.That(Prop<int>(match,"Ammo"),Is.EqualTo(27));Assert.That(Prop<int>(match,"Reserve"),Is.EqualTo(95));
            Assert.That(Field<float>(player,"health"),Is.EqualTo(1000));
            var starts=new Vector3[bots.Length];for(int i=0;i<bots.Length;i++)starts[i]=((Component)bots.GetValue(i)).transform.position;
            float startTime=Prop<float>(match,"Remaining");
            for(int i=0;i<1000&&startTime-Prop<float>(match,"Remaining")<3f;i++)yield return null;
            Assert.That(startTime-Prop<float>(match,"Remaining"),Is.GreaterThan(2.5f),"Active match clock did not advance");
            int moved=0;float maxTravel=0;
            for(int i=0;i<bots.Length;i++){
                var b=(Component)bots.GetValue(i);float d=PlanarDistance(starts[i],b.transform.position);if(d>.3f)moved++;maxTravel=Mathf.Max(maxTravel,d);
                Assert.That(b.transform.position.y,Is.GreaterThan(-1.0f),"Bot passed through the arena floor");
                Assert.That(Mathf.Abs(b.transform.position.x),Is.LessThan(27.5f),"Bot escaped the arena");
            }
            Assert.That(moved,Is.GreaterThanOrEqualTo(4),"Insufficient bot movement in a real running scene");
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
            Assert.That(enemy,Is.Not.Null);float oldShield=Field<float>(enemy,"shield");Call(match,"Damage",enemy,100f,0);
            Assert.That(Field<float>(enemy,"shield"),Is.LessThan(oldShield));
            // A game-rule operation is tested, not a real-world action.
            int score=Prop<int>(match,"BlueScore");Call(match,"Damage",enemy,2000f,0);
            Assert.That(Prop<bool>(enemy,"Alive"),Is.False);Assert.That(Prop<int>(match,"BlueScore"),Is.GreaterThan(score));
            for(int i=0;i<1000&&!Prop<bool>(enemy,"Alive");i++)yield return null;
            Assert.That(Prop<bool>(enemy,"Alive"),Is.True,"Respawn never restored the actor");
            Call(match,"ReturnToMenu");yield return null;
            Assert.That(GameObject.Find("Home"),Is.Not.Null);Assert.That(Prop<bool>(match,"InMatch"),Is.False);
            Call(match,"StartRound",false);yield return null;
            Assert.That(Prop<bool>(match,"ObjectiveMode"),Is.False);Assert.That(Prop<int>(match,"BlueScore"),Is.EqualTo(0));
            Call(match,"ReturnToMenu");
            Debug.Log($"COPPER_REAL_PLAYMODE_PASS roster=8 active_bots={moved} max_travel={maxTravel:F2} pause=true movement=true respawn=true modes=2");
        }
    }
}
