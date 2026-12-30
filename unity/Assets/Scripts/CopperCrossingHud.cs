using UnityEngine;
using UnityEngine.UI;
using UnityEngine.EventSystems;
using System;
using System.Collections.Generic;

// Native canvas, separate static and dynamic groups: lightweight mobile UI.
public sealed class CopperCrossingHud : MonoBehaviour
{
    static readonly string[] QualityNames={"LOW","BALANCED","HIGH"};
    static readonly Color Ink=new Color(.07f,.10f,.14f,.90f),Blue=new Color(.12f,.73f,1f),Orange=new Color(1f,.45f,.13f),Gold=new Color(1f,.77f,.24f);
    CopperCrossingMatch game;
    Font font;
    GameObject home,match,pause,result,settings;
    Text timer,scoreA,scoreB,health,shield,ammo,point,med,settingText,resultText;
    RectTransform hpFill,shieldFill,joystickDot;
    Image[] markers;
    Sprite circle;
    readonly Dictionary<string,Sprite> glyphs=new Dictionary<string,Sprite>();
    RectTransform canvas;
    public void Build(CopperCrossingMatch owner,Font chosenFont)
    {
        game=owner;font=chosenFont?chosenFont:Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
        var root=new GameObject("Copper HUD",typeof(RectTransform),typeof(Canvas),typeof(CanvasScaler),typeof(GraphicRaycaster));
        UnityEngine.SceneManagement.SceneManager.MoveGameObjectToScene(root,gameObject.scene);
        var c=root.GetComponent<Canvas>();c.renderMode=RenderMode.ScreenSpaceOverlay;c.sortingOrder=10;
        var scaler=root.GetComponent<CanvasScaler>();scaler.uiScaleMode=CanvasScaler.ScaleMode.ScaleWithScreenSize;scaler.referenceResolution=new Vector2(1280,720);scaler.matchWidthOrHeight=.5f;canvas=root.GetComponent<RectTransform>();
        if(!FindFirstObjectByType<EventSystem>()){var events=new GameObject("UI events",typeof(EventSystem),typeof(StandaloneInputModule));UnityEngine.SceneManagement.SceneManager.MoveGameObjectToScene(events,gameObject.scene);}
        circle=MakeCircle();
        match=Group("Match");home=Group("Home");pause=Group("Pause");result=Group("Result");settings=Group("Settings");
        BuildMatch();BuildHome();BuildPause();BuildSettings();BuildResult();game.HudChanged+=Refresh;ShowHome();
    }
    GameObject Group(string name){var o=new GameObject(name,typeof(RectTransform));var r=o.GetComponent<RectTransform>();r.SetParent(canvas,false);r.anchorMin=Vector2.zero;r.anchorMax=Vector2.one;r.offsetMin=r.offsetMax=Vector2.zero;return o;}
    RectTransform Place(GameObject parent,string name,Vector2 anchor,Vector2 size,Vector2 pos)
    {var o=new GameObject(name,typeof(RectTransform));var r=o.GetComponent<RectTransform>();r.SetParent(parent.transform,false);r.anchorMin=r.anchorMax=anchor;r.sizeDelta=size;r.anchoredPosition=pos;return r;}
    Image Panel(GameObject parent,string name,Vector2 anchor,Vector2 size,Vector2 pos,Color color,Sprite sprite=null)
    {var r=Place(parent,name,anchor,size,pos);var i=r.gameObject.AddComponent<Image>();i.color=color;i.sprite=sprite;i.raycastTarget=false;return i;}
    Text Caption(GameObject parent,string text,int size,Vector2 anchor,Vector2 dim,Vector2 pos,Color color)
    {var r=Place(parent,text,anchor,dim,pos);var t=r.gameObject.AddComponent<Text>();t.font=font;t.fontSize=size;t.fontStyle=FontStyle.Bold;t.text=text;t.alignment=TextAnchor.MiddleCenter;t.color=color;t.raycastTarget=false;t.resizeTextForBestFit=false;return t;}
    Button ButtonAt(GameObject parent,string label,Vector2 anchor,Vector2 size,Vector2 pos,Action action,bool round=false,Color? color=null,int fontSize=26)
    {var i=Panel(parent,label,anchor,size,pos,color??Ink,round?circle:null);i.raycastTarget=true;var b=i.gameObject.AddComponent<Button>();b.targetGraphic=i;
        if(round&&IsIcon(label))Panel(i.gameObject,"Native icon",P(.5f,.5f),size*.57f,Vector2.zero,Color.white,Icon(label));
        else Caption(i.gameObject,label,fontSize,new Vector2(.5f,.5f),size,Vector2.zero,Color.white);
        b.onClick.AddListener(()=>action());return b;}
    void Shade(GameObject group){var r=Place(group,"Backdrop",new Vector2(.5f,.5f),Vector2.zero,Vector2.zero);r.anchorMin=Vector2.zero;r.anchorMax=Vector2.one;r.offsetMin=r.offsetMax=Vector2.zero;var i=r.gameObject.AddComponent<Image>();i.color=new Color(.035f,.055f,.08f,.81f);i.raycastTarget=true;}
    static Vector2 P(float x,float y)=>new Vector2(x,y);
    void BuildMatch()
    {
        Panel(match,"score",P(.5f,1),P(420,50),P(0,-29),Ink);Panel(match,"blue flag",P(.5f,1),P(66,10),P(-105,-42),Blue);Panel(match,"orange flag",P(.5f,1),P(66,10),P(105,-42),Orange);
        scoreA=Caption(match,"0",28,P(.5f,1),P(100,50),P(-148,-26),Blue);timer=Caption(match,"5:00",27,P(.5f,1),P(110,50),P(0,-26),Color.white);scoreB=Caption(match,"0",28,P(.5f,1),P(100,50),P(148,-26),Orange);
        var p=Panel(match,"objective",P(.5f,1),P(56,56),P(0,-89),Ink,circle);point=Caption(p.gameObject,"A",25,P(.5f,.5f),P(54,54),Vector2.zero,Color.white);
        ButtonAt(match,"≡",P(0,1),P(64,64),P(47,-47),()=>game.TogglePause(),true);
        // Four independent crosshair ticks, not a blocking central widget.
        foreach(Vector2 d in new[]{Vector2.up,Vector2.down,Vector2.left,Vector2.right})Panel(match,"reticle",P(.5f,.5f),d.x==0?P(3,13):P(13,3),d*13,Color.white);
        Panel(match,"move base",P(0,0),P(170,170),P(120,115),new Color(.12f,.16f,.20f,.43f),circle);
        joystickDot=Panel(match,"move knob",P(0,0),P(68,68),P(120,115),new Color(.94f,.96f,.99f,.72f),circle).rectTransform;
        Panel(match,"survival",P(.5f,0),P(268,72),P(-125,43),Ink);
        health=Caption(match,"1000",25,P(.5f,0),P(80,30),P(-215,61),Color.white);shield=Caption(match,"500",22,P(.5f,0),P(80,30),P(-215,29),Gold);
        Panel(match,"health track",P(.5f,0),P(160,11),P(-81,61),new Color(.23f,.27f,.32f,.9f));Panel(match,"shield track",P(.5f,0),P(160,11),P(-81,29),new Color(.32f,.27f,.18f,.9f));
        hpFill=Panel(match,"health",P(.5f,0),P(160,11),P(-161,61),Color.white).rectTransform;hpFill.pivot=P(0,.5f);
        shieldFill=Panel(match,"shield",P(.5f,0),P(160,11),P(-161,29),Gold).rectTransform;shieldFill.pivot=P(0,.5f);
        var am=Panel(match,"magazine",P(.5f,0),P(174,50),P(104,40),Ink);ammo=Caption(am.gameObject,"27 / 95",31,P(.5f,.5f),P(168,48),Vector2.zero,Color.white);
        ButtonAt(match,"◎",P(1,0),P(78,78),P(-65,278),()=>game.ToggleAim(),true,fontSize:35);
        var shoot=ButtonAt(match,"PULSE",P(1,0),P(100,100),P(-96,166),()=>{},true, new Color(.15f,.21f,.27f,.71f),17);
        var trigger=shoot.gameObject.AddComponent<EventTrigger>();var down=new EventTrigger.Entry{eventID=EventTriggerType.PointerDown};down.callback.AddListener(_=>game.SetFire(true));trigger.triggers.Add(down);var up=new EventTrigger.Entry{eventID=EventTriggerType.PointerUp};up.callback.AddListener(_=>game.SetFire(false));trigger.triggers.Add(up);var exit=new EventTrigger.Entry{eventID=EventTriggerType.PointerExit};exit.callback.AddListener(_=>game.SetFire(false));trigger.triggers.Add(exit);
        ButtonAt(match,"↻",P(1,0),P(72,72),P(-58,61),()=>game.Reload(),true,fontSize:33);
        var heal=ButtonAt(match,"+",P(1,1),P(70,70),P(-63,-111),()=>game.Heal(),true,fontSize:38);med=Caption(heal.gameObject,"3",16,P(1,0),P(28,24),P(-8,8),Gold);
        markers=new Image[game.bots.Length];for(int i=0;i<markers.Length;i++)markers[i]=Panel(match,"Team marker",P(.5f,.5f),P(26,24),Vector2.zero,game.bots[i].team==0?Blue:Orange,Icon("▼"));
    }
    void BuildHome(){Shade(home);Caption(home,"COPPER CROSSING",57,P(.5f,.5f),P(850,88),P(0,185),Gold);Caption(home,"OFFLINE / 4 × 4",21,P(.5f,.5f),P(560,50),P(0,111),Color.white);ButtonAt(home,"CONTROL POINT",P(.5f,.5f),P(450,64),P(0,30),()=>game.StartRound(true),color:new Color(.10f,.40f,.54f));ButtonAt(home,"TEAM MATCH",P(.5f,.5f),P(450,64),P(0,-49),()=>game.StartRound(false));ButtonAt(home,"SETTINGS / STYLE",P(.5f,.5f),P(450,64),P(0,-128),()=>ShowSettings());Caption(home,"Original frontier arena • no internet required",16,P(.5f,0),P(710,42),P(0,32),Color.white);}
    void BuildPause(){Shade(pause);Caption(pause,"PAUSED",52,P(.5f,.5f),P(540,74),P(0,130),Gold);ButtonAt(pause,"CONTINUE",P(.5f,.5f),P(380,64),P(0,45),()=>game.TogglePause());ButtonAt(pause,"SETTINGS",P(.5f,.5f),P(380,64),P(0,-35),()=>ShowSettings());ButtonAt(pause,"MAIN MENU",P(.5f,.5f),P(380,64),P(0,-115),()=>game.ReturnToMenu());}
    void BuildSettings(){Shade(settings);Caption(settings,"SETTINGS / STYLE",42,P(.5f,.5f),P(750,65),P(0,225),Gold);settingText=Caption(settings,"",22,P(.5f,.5f),P(650,138),P(0,119),Color.white);ButtonAt(settings,"- SENSITIVITY",P(.5f,.5f),P(245,55),P(-128,20),()=>game.ChangeSensitivity(-.15f),fontSize:21);ButtonAt(settings,"+ SENSITIVITY",P(.5f,.5f),P(245,55),P(128,20),()=>game.ChangeSensitivity(.15f),fontSize:21);ButtonAt(settings,"AUTO PULSE",P(.5f,.5f),P(245,55),P(-128,-45),()=>game.ToggleAuto(),fontSize:21);ButtonAt(settings,"NEXT STYLE",P(.5f,.5f),P(245,55),P(128,-45),()=>game.CycleSkin(),fontSize:21);ButtonAt(settings,"GRAPHICS QUALITY",P(.5f,.5f),P(500,55),P(0,-110),()=>game.SetQuality((game.Quality+1)%3),fontSize:21);ButtonAt(settings,"BACK",P(.5f,.5f),P(500,55),P(0,-180),()=>{if(game.InMatch)ShowPause(true);else ShowHome();});}
    void BuildResult(){Shade(result);resultText=Caption(result,"MATCH COMPLETE",42,P(.5f,.5f),P(850,150),P(0,100),Color.white);ButtonAt(result,"PLAY AGAIN",P(.5f,.5f),P(380,65),P(0,-30),()=>game.StartRound(game.ObjectiveMode));ButtonAt(result,"MAIN MENU",P(.5f,.5f),P(380,65),P(0,-112),()=>game.ReturnToMenu());}
    void Switch(GameObject g){home.SetActive(g==home);match.SetActive(g==match);pause.SetActive(g==pause);result.SetActive(g==result);settings.SetActive(g==settings);}
    public void ShowHome(){Switch(home);Refresh();}public void ShowMatch(){Switch(match);Refresh();}public void ShowPause(bool a){Switch(a?pause:match);Refresh();}void ShowSettings(){Switch(settings);Refresh();}
    public void ShowResult(){Switch(result);resultText.text=(game.BlueScore>game.OrangeScore?"BLUE VICTORY":game.BlueScore==game.OrangeScore?"DRAW":"ORANGE VICTORY")+"\n"+game.BlueScore+" : "+game.OrangeScore;}
    public void Refresh(){if(!game||!game.Player)return;scoreA.text=game.BlueScore.ToString();scoreB.text=game.OrangeScore.ToString();int sec=Mathf.CeilToInt(game.Remaining);timer.text=$"{sec/60}:{sec%60:00}";point.text=game.ObjectiveMode?"A":"•";point.color=game.Control==0?Blue:game.Control==1?Orange:Color.white;health.text=Mathf.CeilToInt(game.Player.health).ToString();shield.text=Mathf.CeilToInt(game.Player.shield).ToString();hpFill.localScale=new Vector3(game.Player.health/CopperCrossingMatch.MaxHealth,1,1);shieldFill.localScale=new Vector3(game.Player.shield/CopperCrossingMatch.MaxShield,1,1);ammo.text=game.Reloading?"RELOAD":$"{game.Ammo} / {game.Reserve}";med.text=game.Meds.ToString();joystickDot.anchoredPosition=P(120,115)+game.MoveVisual*47;settingText.text=$"Sensitivity {game.Sensitivity:F2}\nAuto pulse: {(game.AutoPulse?"ON":"OFF")}     Style: {game.SkinIndex+1}\nGraphics: {QualityNames[game.Quality]}";}
    void LateUpdate(){if(!game||!match||!match.activeInHierarchy||!game.Player)return;joystickDot.anchoredPosition=P(120,115)+game.MoveVisual*47;
        for(int i=0;i<markers.Length;i++){var a=game.bots[i];var target=a.transform.position+Vector3.up*1.94f;var screen=game.playerCamera.WorldToScreenPoint(target);
            bool visible=a.Alive&&screen.z>0&&screen.z<25&&screen.x>0&&screen.x<Screen.width&&screen.y>0&&screen.y<Screen.height&&!Physics.Linecast(game.playerCamera.transform.position,target,1,QueryTriggerInteraction.Ignore);
            markers[i].enabled=visible;if(visible&&RectTransformUtility.ScreenPointToLocalPointInRectangle(canvas,screen,null,out var pointLocal))markers[i].rectTransform.anchoredPosition=pointLocal;}}
    // The title font has no cmap entries for the original Unicode controls.
    // Draw independent antialiased geometric icons instead of missing-glyph
    // squares. No extra textures on disk, network fonts, or runtime text hacks.
    static bool IsIcon(string id)=>id=="≡"||id=="◎"||id=="↻"||id=="+"||id=="PULSE";
    static bool Stroke(Vector2 p,Vector2 a,Vector2 b,float radius=.065f){Vector2 d=b-a;return (p-(a+d*Mathf.Clamp01(Vector2.Dot(p-a,d)/Mathf.Max(.0001f,d.sqrMagnitude)))).sqrMagnitude<radius*radius;}
    static bool Polygon(Vector2 p,Vector2[] points){bool inside=false;for(int i=0,j=points.Length-1;i<points.Length;j=i++)if((points[i].y>p.y)!=(points[j].y>p.y)&&p.x<(points[j].x-points[i].x)*(p.y-points[i].y)/(points[j].y-points[i].y)+points[i].x)inside=!inside;return inside;}
    static readonly Vector2[] DownTriangle={new Vector2(.12f,.78f),new Vector2(.88f,.78f),new Vector2(.5f,.15f)};
    static readonly Vector2[] ReloadTip={new Vector2(.88f,.90f),new Vector2(.91f,.52f),new Vector2(.54f,.56f)};
    static readonly Vector2[] PulseMark={new Vector2(.59f,.97f),new Vector2(.15f,.44f),new Vector2(.47f,.44f),new Vector2(.37f,.03f),new Vector2(.88f,.61f),new Vector2(.55f,.61f)};
    static bool InIcon(string id,Vector2 p)
    {
        switch(id){
            case "≡":return Stroke(p,P(.16f,.24f),P(.84f,.24f))||Stroke(p,P(.16f,.50f),P(.84f,.50f))||Stroke(p,P(.16f,.76f),P(.84f,.76f));
            case "+":return Stroke(p,P(.18f,.50f),P(.82f,.50f),.085f)||Stroke(p,P(.50f,.18f),P(.50f,.82f),.085f);
            case "◎":return Mathf.Abs(Vector2.Distance(p,P(.5f,.5f))-.28f)<.048f||Vector2.Distance(p,P(.5f,.5f))<.055f||Stroke(p,P(.5f,.05f),P(.5f,.24f),.042f)||Stroke(p,P(.5f,.76f),P(.5f,.95f),.042f)||Stroke(p,P(.05f,.5f),P(.24f,.5f),.042f)||Stroke(p,P(.76f,.5f),P(.95f,.5f),.042f);
            case "↻":return (Mathf.Abs(Vector2.Distance(p,P(.5f,.5f))-.30f)<.061f&&!(p.x>.54f&&p.y>.69f))||Polygon(p,ReloadTip);
            case "PULSE":return Polygon(p,PulseMark);
            case "▼":return Polygon(p,DownTriangle);
            default:return false;
        }
    }
    Sprite Icon(string id)
    {
        if(glyphs.TryGetValue(id,out var cached))return cached;
        const int n=96;var tex=new Texture2D(n,n,TextureFormat.RGBA32,false);
        tex.name="Original HUD glyph "+id;tex.filterMode=FilterMode.Bilinear;tex.wrapMode=TextureWrapMode.Clamp;
        var colors=new Color32[n*n];
        for(int y=0;y<n;y++)for(int x=0;x<n;x++){
            int coverage=0;for(int sy=0;sy<2;sy++)for(int sx=0;sx<2;sx++)if(InIcon(id,P((x+(sx+.5f)*.5f)/n,(y+(sy+.5f)*.5f)/n)))coverage++;
            colors[y*n+x]=new Color32(255,255,255,(byte)(coverage*255/4));
        }
        tex.SetPixels32(colors);tex.Apply(false,true);
        var sprite=Sprite.Create(tex,new Rect(0,0,n,n),P(.5f,.5f));glyphs[id]=sprite;return sprite;
    }
    static Sprite MakeCircle(){const int n=128;var tex=new Texture2D(n,n,TextureFormat.RGBA32,false);var p=new Color32[n*n];for(int y=0;y<n;y++)for(int x=0;x<n;x++){float r=Vector2.Distance(P(x,y),P(63.5f,63.5f));byte a=(byte)(Mathf.Clamp01(63-r)*255);p[y*n+x]=new Color32(255,255,255,a);}tex.SetPixels32(p);tex.Apply(false,true);return Sprite.Create(tex,new Rect(0,0,n,n),P(.5f,.5f));}
}
