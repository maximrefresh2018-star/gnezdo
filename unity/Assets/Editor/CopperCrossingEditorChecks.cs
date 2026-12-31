using System;
using System.Collections.Generic;
using UnityEngine;

// Edit-mode evidence: exact imported world and gameplay configuration.
// This does not claim that the APK has been installed or FPS measured.
public static class CopperCrossingEditorChecks
{
    public static void Validate(CopperCrossingMatch match)
    {
        var links=new List<int>[match.nodes.Length];for(int i=0;i<links.Length;i++)links[i]=new List<int>();
        for(int i=0;i<match.edges.Length;i+=2){int a=match.edges[i],b=match.edges[i+1];links[a].Add(b);links[b].Add(a);}
        var seen=new HashSet<int>{0};var q=new Queue<int>();q.Enqueue(0);
        while(q.Count>0)foreach(int v in links[q.Dequeue()])if(seen.Add(v))q.Enqueue(v);
        if(seen.Count!=match.nodes.Length)throw new InvalidOperationException("Disconnected match graph");
        Physics.SyncTransforms();
        int clear=0;foreach(var spawns in new[]{match.spawnBlue,match.spawnOrange})foreach(var p in spawns)
            if(!Physics.CheckCapsule(p+Vector3.up*.39f,p+Vector3.up*1.40f,.29f,1,QueryTriggerInteraction.Ignore))clear++;
        if(clear<8)throw new InvalidOperationException("One or more spawn positions intersect collision geometry: "+clear);
        foreach(var actor in match.bots){if(actor.ready.length<=0||actor.walk.length<=0||actor.stride.length<=0||actor.ready.legacy||actor.walk.legacy||actor.stride.legacy)throw new InvalidOperationException("Invalid animator clip");}
        if(CopperCrossingMatch.OwnerFor(2,2)!=-1||CopperCrossingMatch.OwnerFor(0,0)!=-1||CopperCrossingMatch.OwnerFor(4,0)!=0||CopperCrossingMatch.OwnerFor(0,4)!=1)throw new InvalidOperationException("Control point rules invalid");
        var dust=match.GetComponentsInChildren<ParticleSystem>(true);
        int particleBudget=0;
        foreach(var system in dust)
        {
            particleBudget+=system.main.maxParticles;
            var renderer=system.GetComponent<ParticleSystemRenderer>();
            if(!renderer||!renderer.sharedMaterial||renderer.sharedMaterial.shader.name!="CopperCrossing/AmbientDust"||
               system.collision.enabled||system.lights.enabled)
                throw new InvalidOperationException("Ambient dust must remain lightweight and decorative");
        }
        if(dust.Length!=3||particleBudget!=108)throw new InvalidOperationException("Ambient particle budget changed");
        Debug.Log($"UNITY_MOTES_EDITOR_CHECKS_PASS emitters={dust.Length} max_particles={particleBudget}");
        Debug.Log($"UNITY_MATCH_EDITOR_CHECKS_PASS connected={seen.Count} clear_spawns={clear} animated_bots={match.bots.Length} control_rules=4");
    }
}
