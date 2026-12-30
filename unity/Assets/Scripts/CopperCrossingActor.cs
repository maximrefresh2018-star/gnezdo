using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Animations;
using UnityEngine.Playables;

public sealed class CopperCrossingActor : MonoBehaviour
{
    public int team,slot;
    public bool localPlayer;
    public GameObject visual;
    public AnimationClip ready,walk,stride;
    public float health,shield,respawnAt,nextThink,nextAction,shiftAt,shiftUntil,stuck;
    public Vector3 velocity,goal,shiftGoal;
    public List<Vector3> route=new List<Vector3>();
    public int routeIndex;
    public CopperCrossingActor enemy;
    public float Speed => velocity.magnitude;
    public bool Alive => health>0;
    CharacterController controller;
    PlayableGraph animationGraph;
    AnimationMixerPlayable mixer;
    AnimationClipPlayable idlePlayable,walkPlayable,stridePlayable;
    float vertical,phase,idleTime;
    public void Initialize(CopperCrossingMatch match)
    {
        gameObject.layer=8;controller=gameObject.AddComponent<CharacterController>();controller.height=1.75f;controller.radius=.32f;controller.center=new Vector3(0,.875f,0);controller.stepOffset=.32f;controller.slopeLimit=50;controller.skinWidth=.035f;controller.minMoveDistance=0;
        health=CopperCrossingMatch.MaxHealth;shield=CopperCrossingMatch.MaxShield;
        if(!visual||!ready||!walk||!stride)return;
        var animator=visual.GetComponent<Animator>();if(!animator)animator=visual.AddComponent<Animator>();animator.applyRootMotion=false;animator.cullingMode=AnimatorCullingMode.CullUpdateTransforms;
        animationGraph=PlayableGraph.Create("Copper locomotion");animationGraph.SetTimeUpdateMode(DirectorUpdateMode.Manual);mixer=AnimationMixerPlayable.Create(animationGraph,3);
        idlePlayable=AnimationClipPlayable.Create(animationGraph,ready);walkPlayable=AnimationClipPlayable.Create(animationGraph,walk);stridePlayable=AnimationClipPlayable.Create(animationGraph,stride);
        animationGraph.Connect(idlePlayable,0,mixer,0);animationGraph.Connect(walkPlayable,0,mixer,1);animationGraph.Connect(stridePlayable,0,mixer,2);
        var output=AnimationPlayableOutput.Create(animationGraph,"Locomotion",animator);output.SetSourcePlayable(mixer);mixer.SetInputWeight(0,1);animationGraph.Play();
    }
    public void ResetAt(Vector3 p,float yaw){controller.enabled=false;transform.SetPositionAndRotation(p,Quaternion.Euler(0,yaw,0));controller.enabled=true;health=CopperCrossingMatch.MaxHealth;shield=CopperCrossingMatch.MaxShield;vertical=0;velocity=Vector3.zero;nextThink=nextAction=shiftAt=shiftUntil=stuck=0;route.Clear();routeIndex=0;enemy=null;phase=0;idleTime=0;if(visual)visual.SetActive(true);Animate(0);}
    public void Down(float time){respawnAt=time;controller.enabled=false;velocity=Vector3.zero;if(visual)visual.SetActive(false);}
    public void Move(Vector3 target,float dt){Vector3 before=transform.position;Vector3 requested=Vector3.MoveTowards(velocity,target,dt*13f);if(controller.isGrounded&&vertical<0)vertical=-2;else vertical=Mathf.Max(-14,vertical-18f*dt);controller.Move((requested+Vector3.up*vertical)*dt);velocity=dt>0?CopperCrossingMatch.Planar(transform.position-before)/dt:Vector3.zero;Animate(dt);}
    void Animate(float dt){if(!animationGraph.IsValid())return;float speed=Speed;float moving=Mathf.Clamp01(speed/.8f),run=Mathf.Clamp01((speed-1.4f)/1.4f);float w=moving*(1-run),r=moving*run;mixer.SetInputWeight(0,1-moving);mixer.SetInputWeight(1,w);mixer.SetInputWeight(2,r);float cyclesPerSec=speed/Mathf.Lerp(1.4f*.93f,2.8f*.70f,run);phase=Mathf.Repeat(phase+dt*cyclesPerSec,1);idleTime=Mathf.Repeat(idleTime+dt,Mathf.Max(.01f,ready.length));idlePlayable.SetTime(idleTime);walkPlayable.SetTime(phase*walk.length);stridePlayable.SetTime(phase*stride.length);animationGraph.Evaluate(0);}
    void OnDestroy(){if(animationGraph.IsValid())animationGraph.Destroy();}
}
