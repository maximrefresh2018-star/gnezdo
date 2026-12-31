using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Animations;
using UnityEngine.Playables;

// Offline game rules and character locomotion. No network or paid dependencies.
public sealed class CopperCrossingMatch : MonoBehaviour
{
    public Camera playerCamera;
    public GameObject foreground;
    public CopperCrossingActor[] bots;
    public Vector3[] nodes, covers, spawnBlue, spawnOrange;
    public int[] edges;
    public Material[] skins;
    public MeshRenderer objectiveRing;
    public AudioClip pulse, reload, heal, contact;
    public Font hudFont;
    public const float RoundTime = 300f;
    public const float MaxHealth = 1000f, MaxShield = 500f;
    public int BlueScore { get; private set; }
    public int OrangeScore { get; private set; }
    public float Remaining { get; private set; } = RoundTime;
    public int Control { get; private set; } = -1;
    public int Ammo { get; private set; } = 27;
    public int Reserve { get; private set; } = 95;
    public int Meds { get; private set; } = 3;
    public bool InMatch { get; private set; }
    public bool Paused { get; private set; }
    public bool Finished { get; private set; }
    public float Sensitivity { get; private set; } = .9f;
    public bool AutoPulse { get; private set; } = true;
    public bool ObjectiveMode { get; private set; } = true;
    public int SkinIndex { get; private set; }
    public int Quality { get; private set; } = 1;
    public CopperCrossingActor Player { get; private set; }
    public Vector2 MoveVisual { get; private set; }
    public bool Reloading => reloadLeft > 0;
    public event Action HudChanged;
    CopperCrossingActor[] roster;
    List<int>[] graph;
    float[] routeCost;int[] routePrevious;bool[] routeClosed;
    static readonly float[] SteerAngles={45,-45,75,-75};
    AudioSource sound;
    CopperCrossingHud hud;
    float yaw,pitch,clock,reloadLeft,nextPulse,scoreClock,nextHud,stepTime,aimBlend;
    int moveFinger=-1, lookFinger=-1;
    Vector2 moveStart,moveNow,lookDelta;
    bool aiming,fireHeld;
    Vector3 baseForeground,modelBob;
    Quaternion baseForegroundRotation;
    float gaitBlend,eyeBob;
    public static Vector3 Planar(Vector3 v) => new Vector3(v.x,0,v.z);
    public static int ScoreFor(int team,int blue,int orange) => team==0?blue:orange;
    public static int OwnerFor(int blue,int orange) => blue>0&&orange==0?0:orange>0&&blue==0?1:-1;
    public static bool ValidRoster(CopperCrossingActor[] a)
    {
        if(a==null||a.Length!=7)return false;
        int blue=0,orange=0;
        foreach(var b in a){if(!b)return false;if(b.team==0)blue++;else if(b.team==1)orange++;else return false;}
        return blue==3&&orange==4;
    }
    void Awake()
    {
        if(!ValidRoster(bots)||nodes==null||nodes.Length<200||edges==null||edges.Length<1000||spawnBlue.Length!=4||spawnOrange.Length!=4)
        {Debug.LogError("COPPER_MATCH_LAYOUT_INVALID");enabled=false;return;}
        Application.targetFrameRate=60; Screen.sleepTimeout=SleepTimeout.NeverSleep;
        routeCost=new float[nodes.Length];routePrevious=new int[nodes.Length];routeClosed=new bool[nodes.Length];
        graph=new List<int>[nodes.Length];for(int i=0;i<graph.Length;i++)graph[i]=new List<int>();
        for(int i=0;i+1<edges.Length;i+=2){int a=edges[i],b=edges[i+1];if(a<0||b<0||a>=graph.Length||b>=graph.Length)continue;graph[a].Add(b);graph[b].Add(a);}
        var root=new GameObject("Local player");UnityEngine.SceneManagement.SceneManager.MoveGameObjectToScene(root,gameObject.scene);root.layer=8;
        Player=root.AddComponent<CopperCrossingActor>();Player.team=0;Player.slot=0;Player.localPlayer=true;
        roster=new CopperCrossingActor[8];roster[0]=Player;Array.Copy(bots,0,roster,1,7);
        foreach(var a in roster)a.Initialize(this);
        sound=gameObject.AddComponent<AudioSource>();sound.playOnAwake=false;sound.spatialBlend=0;
        baseForeground=foreground.transform.localPosition;
        baseForegroundRotation=foreground.transform.localRotation;
        SkinIndex=Mathf.Clamp(PlayerPrefs.GetInt("cc_skin",0),0,Mathf.Max(0,skins.Length-1));
        Sensitivity=Mathf.Clamp(PlayerPrefs.GetFloat("cc_sensitivity",.9f),.45f,1.8f);
        AutoPulse=PlayerPrefs.GetInt("cc_auto",1)!=0;Quality=Mathf.Clamp(PlayerPrefs.GetInt("cc_quality",1),0,2);
        SetQuality(Quality);ApplySkin();
        hud=gameObject.AddComponent<CopperCrossingHud>();hud.Build(this,hudFont);
        Debug.Log("COPPER_MATCH_READY roster=8 blue=4 orange=4 navigation="+nodes.Length+" edges="+edges.Length/2);
    }
    void OnDestroy(){if(hud)HudChanged-=hud.Refresh;}
    public void StartRound(bool objective)
    {
        ObjectiveMode=objective;BlueScore=OrangeScore=0;Remaining=RoundTime;Control=-1;scoreClock=clock=0;
        InMatch=true;Paused=Finished=false;Ammo=27;Reserve=95;Meds=3;reloadLeft=nextPulse=0;
        foreach(var a in roster)Respawn(a);
        yaw=180;pitch=0;aiming=false;aimBlend=0;stepTime=0;gaitBlend=eyeBob=0;modelBob=Vector3.zero;moveFinger=lookFinger=-1;
        if(objectiveRing){objectiveRing.enabled=objective;objectiveRing.material.SetColor("_BaseColor",Color.white);}
        UpdateCamera(0);hud.ShowMatch();HudChanged?.Invoke();
    }
    public void Respawn(CopperCrossingActor a)
    {
        Vector3 p=(a.team==0?spawnBlue:spawnOrange)[a.slot];
        a.ResetAt(p,a.team==0?180f:0f);
        if(a==Player){yaw=180;pitch=0;Ammo=27;Reserve=95;reloadLeft=0;}
    }
    public void TogglePause(){if(!InMatch||Finished)return;Paused=!Paused;moveFinger=lookFinger=-1;MoveVisual=Vector2.zero;fireHeld=false;hud.ShowPause(Paused);}
    public void ReturnToMenu(){foreground.SetActive(true);InMatch=false;Paused=Finished=false;moveFinger=lookFinger=-1;MoveVisual=Vector2.zero;fireHeld=false;hud.ShowHome();}
    public void SetSkin(int index)
    {
        if(skins==null||index<0||index>=skins.Length)return;
        SkinIndex=index;PlayerPrefs.SetInt("cc_skin",SkinIndex);PlayerPrefs.Save();
        ApplySkin();HudChanged?.Invoke();
    }
    public void CycleSkin(){if(skins!=null&&skins.Length>0)SetSkin((SkinIndex+1)%skins.Length);}
    void ApplySkin(){if(skins.Length==0||!foreground)return;foreach(var r in foreground.GetComponentsInChildren<Renderer>(true)){var ms=r.sharedMaterials;bool dirty=false;for(int i=0;i<ms.Length;i++)if(ms[i]&&Array.Exists(skins,x=>x==ms[i])){ms[i]=skins[SkinIndex];dirty=true;}if(dirty)r.sharedMaterials=ms;}}
    public void ChangeSensitivity(float n){Sensitivity=Mathf.Clamp(Sensitivity+n,.45f,1.8f);PlayerPrefs.SetFloat("cc_sensitivity",Sensitivity);PlayerPrefs.Save();HudChanged?.Invoke();}
    public void ToggleAuto(){AutoPulse=!AutoPulse;PlayerPrefs.SetInt("cc_auto",AutoPulse?1:0);PlayerPrefs.Save();HudChanged?.Invoke();}
    public void SetQuality(int value){Quality=Mathf.Clamp(value,0,2);PlayerPrefs.SetInt("cc_quality",Quality);PlayerPrefs.Save();if(playerCamera)playerCamera.allowMSAA=Quality>0;var pipeline=UnityEngine.Rendering.GraphicsSettings.currentRenderPipeline as UnityEngine.Rendering.Universal.UniversalRenderPipelineAsset;if(pipeline){pipeline.renderScale=Quality==0?.72f:Quality==1?.88f:1f;pipeline.shadowDistance=Quality==0?15f:Quality==1?25f:35f;}HudChanged?.Invoke();}
    public void ToggleAim(){if(InMatch&&!Paused)aiming=!aiming;}
    public void SetFire(bool down){fireHeld=down;}
    public void Reload(){if(!InMatch||Paused||Ammo==27||Reserve<=0||reloadLeft>0)return;reloadLeft=1.25f;Play(reload);}
    public void Heal(){if(!InMatch||Paused||!Player.Alive||Meds==0||Player.health>=MaxHealth)return;Meds--;Player.health=Mathf.Min(MaxHealth,Player.health+400);Play(heal);HudChanged?.Invoke();}
    public void Play(AudioClip clip){if(clip&&sound)sound.PlayOneShot(clip,.55f);}
    public void AddPoint(int t,int count){if(t==0)BlueScore+=count;else OrangeScore+=count;}
    public void Damage(CopperCrossingActor target,float amount,int team)
    {
        if(!target||!target.Alive||target.team==team)return;
        float armor=Mathf.Min(amount,target.shield);target.shield-=armor;target.health=Mathf.Max(0,target.health-(amount-armor));
        if(target.health<=0){target.Down(clock+3.0f);AddPoint(team,ObjectiveMode?5:1);}
        if(target==Player)HudChanged?.Invoke();
    }
    void Update()
    {
        if(!InMatch||Paused||Finished)return;
        float dt=Mathf.Min(Time.deltaTime,.05f);clock+=dt;Remaining=Mathf.Max(0,Remaining-dt);
        ReadInput();
        if(Paused)return;
        if(!Player.Alive){if(clock>=Player.respawnAt)Respawn(Player);}
        else{
            yaw+=lookDelta.x*.13f*Sensitivity;pitch=Mathf.Clamp(pitch+lookDelta.y*.13f*Sensitivity,-70,70);
            var move=Quaternion.Euler(0,yaw,0)*new Vector3(MoveVisual.x,0,MoveVisual.y);
            Player.Move(move*4.65f,dt);Player.transform.rotation=Quaternion.Euler(0,yaw,0);
            if(reloadLeft>0){reloadLeft-=dt;if(reloadLeft<=0){int amount=Mathf.Min(27-Ammo,Reserve);Ammo+=amount;Reserve-=amount;}}
            if(clock>=nextPulse&&reloadLeft<=0&&Ammo>0&&(fireHeld||AutoPulse))
            {
                var target=LookTarget();if(fireHeld||target){Ammo--;nextPulse=clock+.18f;Play(pulse);if(target){Damage(target,125,0);Play(contact);}if(Ammo==0)Reload();}
            }
        }
        foreach(var bot in bots){if(!bot.Alive){if(clock>=bot.respawnAt)Respawn(bot);continue;}BotTick(bot,dt);}
        UpdateCamera(dt);UpdateControl(dt);
        if(Remaining<=0||BlueScore>=(ObjectiveMode?500:35)||OrangeScore>=(ObjectiveMode?500:35)){Finished=true;hud.ShowResult();}
        if(clock>=nextHud){nextHud=clock+.10f;HudChanged?.Invoke();}
    }
    CopperCrossingActor LookTarget()
    {
        if(Physics.Raycast(playerCamera.transform.position,playerCamera.transform.forward,out var hit,30f,(1<<0)|(1<<8),QueryTriggerInteraction.Ignore)){
            var a=hit.collider.GetComponent<CopperCrossingActor>();return a&&a.team!=0&&a.Alive?a:null;
        }
        return null;
    }
    void ReadInput()
    {
        lookDelta=Vector2.zero;MoveVisual=Vector2.zero;
        for(int i=0;i<Input.touchCount;i++){
            var t=Input.GetTouch(i);Vector2 p=t.position;
            if(t.phase==TouchPhase.Began){if(p.x<Screen.width*.39f&&p.y<Screen.height*.78f&&moveFinger<0){moveFinger=t.fingerId;moveStart=p;moveNow=p;}else if(p.x>Screen.width*.39f&&p.x<Screen.width*.82f&&p.y<Screen.height*.90f&&p.y>Screen.height*.18f&&lookFinger<0)lookFinger=t.fingerId;}
            if(t.fingerId==moveFinger){moveNow=p;if(t.phase==TouchPhase.Ended||t.phase==TouchPhase.Canceled)moveFinger=-1;}
            if(t.fingerId==lookFinger){if(t.phase==TouchPhase.Moved)lookDelta+=new Vector2(t.deltaPosition.x,-t.deltaPosition.y)*720f/Screen.height;if(t.phase==TouchPhase.Ended||t.phase==TouchPhase.Canceled)lookFinger=-1;}
        }
        if(moveFinger>=0)MoveVisual=Vector2.ClampMagnitude((moveNow-moveStart)/(Screen.height*.105f),1);
        if(Input.touchCount==0){MoveVisual=Vector2.ClampMagnitude(new Vector2(Input.GetAxisRaw("Horizontal"),Input.GetAxisRaw("Vertical")),1);if(Input.GetMouseButton(1))lookDelta=new Vector2(Input.GetAxis("Mouse X"),-Input.GetAxis("Mouse Y"))*10f;if(Input.GetKeyDown(KeyCode.R))Reload();if(Input.GetKeyDown(KeyCode.Escape))TogglePause();}
    }
    void UpdateCamera(float dt)
    {
        if(!Player)return;
        // Cosmetic only: match the walking/running cycle to travelled distance.
        // On stopping, the camera and complete foreground settle instead of
        // freezing at an arbitrary oscillation phase. Aim tracking stays direct.
        float speed=Player.Speed,run=Mathf.Clamp01(speed/4.65f);
        float blend=dt>0?1-Mathf.Exp(-12f*dt):1;
        gaitBlend=Mathf.Lerp(gaitBlend,run,blend);
        float stride=Mathf.Lerp(1.35f,3.2f,run);
        stepTime=Mathf.Repeat(stepTime+speed*dt*2f*Mathf.PI/stride,2f*Mathf.PI);
        float eyeGoal=(Mathf.Cos(stepTime*2f)-.15f)*.012f*gaitBlend;
        eyeBob=Mathf.Lerp(eyeBob,eyeGoal,blend);
        playerCamera.transform.SetPositionAndRotation(Player.transform.position+Vector3.up*(1.70f+eyeBob),Quaternion.Euler(pitch,yaw,0));
        aimBlend=Mathf.MoveTowards(aimBlend,aiming?1:0,dt*6.5f);playerCamera.fieldOfView=Mathf.Lerp(60,47,aimBlend);
        float motion=gaitBlend*(1-.82f*aimBlend);
        Vector3 targetBob=new Vector3(Mathf.Sin(stepTime)*.016f,-Mathf.Cos(stepTime*2f)*.011f,Mathf.Sin(stepTime*2f)*.008f)*motion;
        modelBob=Vector3.Lerp(modelBob,targetBob,blend);
        foreground.transform.localPosition=baseForeground+new Vector3(-.34f*aimBlend,0,0)+modelBob;
        var settle=Quaternion.Euler(Mathf.Sin(stepTime*2f)*.32f*motion,Mathf.Sin(stepTime)*.22f*motion,Mathf.Sin(stepTime)*.55f*motion);
        foreground.transform.localRotation=Quaternion.Slerp(foreground.transform.localRotation,baseForegroundRotation*settle,blend);
        foreground.SetActive(Player.Alive);
    }
    void UpdateControl(float dt)
    {
        if(!ObjectiveMode){Control=-1;return;}
        int a=0,b=0;foreach(var x in roster)if(x.Alive&&Planar(x.transform.position).sqrMagnitude<16f&&Mathf.Abs(x.transform.position.y)<1.5f){if(x.team==0)a++;else b++;}
        int owner=OwnerFor(a,b);if(owner!=Control&&objectiveRing)objectiveRing.material.SetColor("_BaseColor",owner==0?new Color(.12f,.73f,1f):owner==1?new Color(1f,.45f,.13f):Color.white);Control=owner;scoreClock+=dt;if(scoreClock>1f){scoreClock-=1f;if(Control>=0)AddPoint(Control,4);}
    }
    bool Clear(Vector3 a,Vector3 b){return !Physics.Linecast(a+Vector3.up*.85f,b+Vector3.up*.85f,1,QueryTriggerInteraction.Ignore);}
    int Nearest(Vector3 p){int best=0;float d=float.PositiveInfinity;for(int i=0;i<nodes.Length;i++){float q=(nodes[i]-p).sqrMagnitude;if(q<d){best=i;d=q;}}return best;}
    void Route(Vector3 from,Vector3 to,List<Vector3> output)
    {
        output.Clear();if(Clear(from,to)){output.Add(to);return;}
        int start=Nearest(from),end=Nearest(to),n=nodes.Length;
        var cost=routeCost;var prev=routePrevious;var closed=routeClosed;for(int i=0;i<n;i++){cost[i]=float.PositiveInfinity;prev[i]=-1;closed[i]=false;}cost[start]=0;
        for(int k=0;k<n;k++){int u=-1;float min=float.PositiveInfinity;for(int i=0;i<n;i++)if(!closed[i]){float q=cost[i]+Vector3.Distance(nodes[i],nodes[end]);if(q<min){min=q;u=i;}}if(u<0||u==end)break;closed[u]=true;foreach(int v in graph[u]){float q=cost[u]+Vector3.Distance(nodes[u],nodes[v]);if(q<cost[v]){cost[v]=q;prev[v]=u;}}}
        if(start!=end&&prev[end]<0)return;for(int at=end;at>=0&&at!=start;at=prev[at])output.Add(nodes[at]);output.Reverse();if(output.Count==0||Clear(nodes[end],to))output.Add(to);
    }
    void BotTick(CopperCrossingActor a,float dt)
    {
        Vector3 pos=a.transform.position;
        if(clock>=a.nextThink){a.nextThink=clock+.30f+a.slot*.031f;CopperCrossingActor enemy=null;float best=400;
            foreach(var x in roster)if(x.Alive&&x.team!=a.team){float d=(x.transform.position-pos).sqrMagnitude;if(d<best&&Clear(pos,x.transform.position)){enemy=x;best=d;}}
            a.enemy=enemy;float side=a.team==0?1:-1;float lane=a.slot==1?-1:1;Vector3 goal;
            if(a.slot==1||a.slot==3)goal=pos.z*side>8?new Vector3(lane*15,0,side*6):new Vector3(lane*11,0,-side*5);
            else goal=new Vector3(a.slot==2?side*5:side*1.6f,0,a.slot==2?side*6:side*1.5f);
            if(!ObjectiveMode&&enemy==null){foreach(var x in roster)if(x.Alive&&x.team!=a.team){float d=(x.transform.position-pos).sqrMagnitude;if(d<best){best=d;goal=x.transform.position+new Vector3(lane*2,0,side);}}}
            if(enemy){Vector3 ep=enemy.transform.position;float dist=Vector3.Distance(pos,ep);if(dist<12){goal=pos;if(a.health+a.shield<620||dist<3.2f){float c=144;foreach(var cover in covers){float d=(cover-pos).sqrMagnitude;if(d<c&&!Clear(cover,ep)){goal=cover;c=d;}}}else if(clock>=a.shiftAt){a.shiftAt=clock+1.6f+a.slot*.2f;Vector3 lateral=Vector3.Cross(Vector3.up,Planar(ep-pos).normalized)*lane;var candidate=pos+lateral*1.9f;if(Clear(pos,candidate)){goal=candidate;a.shiftUntil=clock+.65f;a.shiftGoal=candidate;}}if(clock<a.shiftUntil)goal=a.shiftGoal;}else if(a.slot!=3)goal=ep;}
            if((goal-a.goal).sqrMagnitude>.8f||a.route.Count==0){a.goal=goal;Route(pos,goal,a.route);a.routeIndex=0;}
        }
        while(a.routeIndex<a.route.Count&&Planar(a.route[a.routeIndex]-pos).sqrMagnitude<.36f)a.routeIndex++;
        Vector3 dir=a.routeIndex<a.route.Count?Planar(a.route[a.routeIndex]-pos):Vector3.zero;
        if(dir.sqrMagnitude>.16f){dir.Normalize();foreach(var x in roster)if(x!=a&&x.Alive){Vector3 gap=Planar(pos-x.transform.position);float d=gap.magnitude;if(d>.04f&&d<1.6f)dir+=gap.normalized*(1.6f-d)*.75f;}dir.Normalize();if(!Clear(pos,pos+dir*1.1f)){bool found=false;foreach(float angle in SteerAngles){var alt=Quaternion.Euler(0,angle,0)*dir;if(Clear(pos,pos+alt*1.1f)){dir=alt;found=true;break;}}if(!found)dir=Vector3.zero;}}
        a.Move(dir*(a.slot==3?3.15f:2.8f),dt);
        Vector3 heading=a.Speed>.15f?a.velocity: a.enemy?Planar(a.enemy.transform.position-pos):Vector3.zero;
        if(heading.sqrMagnitude>.01f)a.transform.rotation=Quaternion.Slerp(a.transform.rotation,Quaternion.LookRotation(heading.normalized),1-Mathf.Exp(-10f*dt));
        if(a.Speed<.7f&&a.enemy&&a.enemy.Alive&&clock>=a.nextAction&&Clear(pos,a.enemy.transform.position)){a.nextAction=clock+.65f+.13f*a.slot;Damage(a.enemy,82,a.team);}
        if(dir.sqrMagnitude>.2f&&a.Speed<.12f)a.stuck+=dt;else a.stuck=0;if(a.stuck>.6f){a.route.Clear();a.nextThink=0;a.stuck=0;}
    }
}

