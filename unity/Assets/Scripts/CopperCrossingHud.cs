using UnityEngine;
using UnityEngine.UI;
using UnityEngine.EventSystems;
using System;
using System.Collections.Generic;

// Native canvas, separate static and dynamic groups: lightweight mobile UI.
public sealed class CopperCrossingHud : MonoBehaviour
{
    static readonly string[] QualityNames={"LOW","BALANCED","HIGH"};
    static readonly string[] StyleNames={"COPPER","GLACIER","SAGE","VIOLET"};
    static readonly Color[] StyleSwatches={new Color(.82f,.34f,.13f),new Color(.35f,.78f,.86f),new Color(.55f,.67f,.40f),new Color(.77f,.55f,.91f)};
    static readonly Color Ink=new Color(.07f,.10f,.14f,.90f),Blue=new Color(.12f,.73f,1f),Orange=new Color(1f,.45f,.13f),Gold=new Color(1f,.77f,.24f);
    CopperCrossingMatch game;
    Font font;
    GameObject home,match,pause,result,settings,loadout;
    Text timer,scoreA,scoreB,health,shield,ammo,point,med,settingText,resultText,selectedStyle;
    readonly Image[] styleCards=new Image[4];
    RectTransform hpFill,shieldFill,joystickDot;
    Image[] markers;
    Sprite circle,outline,rounded;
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
        circle=MakeCircle();outline=MakeOutlineCircle();rounded=MakeRoundedPanel();
        match=Group("Match");home=Group("Home");pause=Group("Pause");result=Group("Result");settings=Group("Settings");loadout=Group("Loadout");
        BuildMatch();BuildHome();BuildPause();BuildSettings();BuildLoadout();BuildResult();game.HudChanged+=Refresh;ShowHome();
    }
    GameObject Group(string name){var o=new GameObject(name,typeof(RectTransform));var r=o.GetComponent<RectTransform>();r.SetParent(canvas,false);r.anchorMin=Vector2.zero;r.anchorMax=Vector2.one;r.offsetMin=r.offsetMax=Vector2.zero;return o;}
    RectTransform Place(GameObject parent,string name,Vector2 anchor,Vector2 size,Vector2 pos)
    {var o=new GameObject(name,typeof(RectTransform));var r=o.GetComponent<RectTransform>();r.SetParent(parent.transform,false);r.anchorMin=r.anchorMax=anchor;r.sizeDelta=size;r.anchoredPosition=pos;return r;}
    Image Panel(GameObject parent,string name,Vector2 anchor,Vector2 size,Vector2 pos,Color color,Sprite sprite=null)
    {var r=Place(parent,name,anchor,size,pos);var i=r.gameObject.AddComponent<Image>();i.color=color;i.sprite=sprite;i.raycastTarget=false;return i;}
    Text Caption(GameObject parent,string text,int size,Vector2 anchor,Vector2 dim,Vector2 pos,Color color)
    {var r=Place(parent,text,anchor,dim,pos);var t=r.gameObject.AddComponent<Text>();t.font=font;t.fontSize=size;t.fontStyle=FontStyle.Bold;t.text=text;t.alignment=TextAnchor.MiddleCenter;t.color=color;t.raycastTarget=false;t.resizeTextForBestFit=false;return t;}
    Button ButtonAt(GameObject parent,string label,Vector2 anchor,Vector2 size,Vector2 pos,Action action,bool round=false,Color? color=null,int fontSize=26)
    {var i=Panel(parent,label,anchor,size,pos,color??Ink,round?circle:rounded);i.raycastTarget=true;
        if(!round)i.type=Image.Type.Sliced;
        var b=i.gameObject.AddComponent<Button>();b.targetGraphic=i;
        if(round)Panel(i.gameObject,"Button border",P(.5f,.5f),size,Vector2.zero,new Color(.94f,.97f,1f,.57f),outline);
        if(round&&IsIcon(label))Panel(i.gameObject,"Native icon",P(.5f,.5f),size*.57f,Vector2.zero,Color.white,Icon(label));
        else Caption(i.gameObject,label,fontSize,new Vector2(.5f,.5f),size,Vector2.zero,Color.white);
        b.onClick.AddListener(()=>action());return b;}
    void Shade(GameObject group,float opacity=.81f){var r=Place(group,"Backdrop",new Vector2(.5f,.5f),Vector2.zero,Vector2.zero);r.anchorMin=Vector2.zero;r.anchorMax=Vector2.one;r.offsetMin=r.offsetMax=Vector2.zero;var i=r.gameObject.AddComponent<Image>();i.color=new Color(.035f,.055f,.08f,opacity);i.raycastTarget=true;}
    Image Rounded(GameObject parent,string name,Vector2 anchor,Vector2 size,Vector2 pos,Color color)
    {var i=Panel(parent,name,anchor,size,pos,color,rounded);i.type=Image.Type.Sliced;return i;}
    static void FitHudValue(Text value,string name)
    {value.gameObject.name=name;value.horizontalOverflow=HorizontalWrapMode.Overflow;value.verticalOverflow=VerticalWrapMode.Overflow;}
    static Vector2 P(float x,float y)=>new Vector2(x,y);
    void BuildMatch()
    {
        Rounded(match,"score",P(.5f,1),P(410,46),P(0,-28),new Color(.066f,.094f,.13f,.80f));
        Rounded(match,"blue flag",P(.5f,1),P(49,12),P(-91,-28),Blue);
        Rounded(match,"orange flag",P(.5f,1),P(49,12),P(91,-28),Orange);
        scoreA=Caption(match,"0",29,P(.5f,1),P(100,50),P(-148,-28),Color.white);timer=Caption(match,"5:00",27,P(.5f,1),P(110,50),P(0,-28),Color.white);scoreB=Caption(match,"0",29,P(.5f,1),P(100,50),P(148,-28),Color.white);
        var p=Panel(match,"objective",P(.5f,1),P(56,56),P(0,-89),Ink,circle);point=Caption(p.gameObject,"A",25,P(.5f,.5f),P(54,54),Vector2.zero,Color.white);
        ButtonAt(match,"≡",P(0,1),P(64,64),P(47,-47),()=>game.TogglePause(),true);
        // Four independent crosshair ticks, not a blocking central widget.
        foreach(Vector2 d in new[]{Vector2.up,Vector2.down,Vector2.left,Vector2.right})Panel(match,"reticle",P(.5f,.5f),d.x==0?P(3,13):P(13,3),d*13,Color.white);
        Panel(match,"move base",P(0,0),P(170,170),P(120,115),new Color(.12f,.16f,.20f,.43f),circle);
        Panel(match,"move outline",P(0,0),P(170,170),P(120,115),new Color(.96f,.98f,1f,.54f),outline);
        joystickDot=Panel(match,"move knob",P(0,0),P(68,68),P(120,115),new Color(.94f,.96f,.99f,.72f),circle).rectTransform;
        Panel(joystickDot.gameObject,"move knob border",P(.5f,.5f),P(68,68),Vector2.zero,new Color(1f,1f,1f,.75f),outline);
        // Keep both text rows above their tracks and give the 4-digit value
        // enough room for the actual font ascender/descender.
        Rounded(match,"health row",P(.5f,0),P(298,35),P(-140,60),new Color(.065f,.09f,.12f,.78f));
        Rounded(match,"shield row",P(.5f,0),P(298,35),P(-140,23),new Color(.065f,.09f,.12f,.78f));
        health=Caption(match,"1000",24,P(.5f,0),P(100,38),P(-215,60),Color.white);
        shield=Caption(match,"500",24,P(.5f,0),P(100,38),P(-215,23),Gold);
        FitHudValue(health,"health value");FitHudValue(shield,"shield value");
        Panel(match,"health symbol",P(.5f,0),P(22,22),P(-272,60),Color.white,Icon("+"));
        Panel(match,"shield symbol",P(.5f,0),P(22,22),P(-272,23),Gold,Icon("SHIELD"));
        Rounded(match,"health track",P(.5f,0),P(168,13),P(-82,60),new Color(.23f,.27f,.32f,.9f));
        Rounded(match,"shield track",P(.5f,0),P(168,13),P(-82,23),new Color(.32f,.27f,.18f,.9f));
        hpFill=Rounded(match,"health",P(.5f,0),P(168,13),P(-166,60),Color.white).rectTransform;hpFill.pivot=P(0,.5f);
        shieldFill=Rounded(match,"shield",P(.5f,0),P(168,13),P(-166,23),Gold).rectTransform;shieldFill.pivot=P(0,.5f);
        var am=Rounded(match,"magazine",P(.5f,0),P(174,50),P(110,36),new Color(.065f,.09f,.12f,.78f));
        ammo=Caption(am.gameObject,"27 / 95",31,P(.5f,.5f),P(168,48),Vector2.zero,Color.white);FitHudValue(ammo,"ammo value");
        ButtonAt(match,"◎",P(1,0),P(78,78),P(-65,278),()=>game.ToggleAim(),true,fontSize:35);
        var shoot=ButtonAt(match,"PULSE",P(1,0),P(100,100),P(-96,166),()=>{},true, new Color(.15f,.21f,.27f,.71f),17);
        var trigger=shoot.gameObject.AddComponent<EventTrigger>();var down=new EventTrigger.Entry{eventID=EventTriggerType.PointerDown};down.callback.AddListener(_=>game.SetFire(true));trigger.triggers.Add(down);var up=new EventTrigger.Entry{eventID=EventTriggerType.PointerUp};up.callback.AddListener(_=>game.SetFire(false));trigger.triggers.Add(up);var exit=new EventTrigger.Entry{eventID=EventTriggerType.PointerExit};exit.callback.AddListener(_=>game.SetFire(false));trigger.triggers.Add(exit);
        ButtonAt(match,"↻",P(1,0),P(72,72),P(-58,61),()=>game.Reload(),true,fontSize:33);
        var heal=ButtonAt(match,"+",P(1,1),P(70,70),P(-63,-111),()=>game.Heal(),true,fontSize:38);med=Caption(heal.gameObject,"3",18,P(1,0),P(38,34),P(-4,7),Gold);FitHudValue(med,"med value");
        markers=new Image[game.bots.Length];for(int i=0;i<markers.Length;i++)markers[i]=Panel(match,"Team marker",P(.5f,.5f),P(26,24),Vector2.zero,game.bots[i].team==0?Blue:Orange,Icon("▼"));
    }
    void BuildHome()
    {
        Shade(home);Caption(home,"COPPER CROSSING",57,P(.5f,.5f),P(850,88),P(0,190),Gold);
        Caption(home,"OFFLINE / 4 × 4",21,P(.5f,.5f),P(560,50),P(0,117),Color.white);
        ButtonAt(home,"CONTROL POINT",P(.5f,.5f),P(450,60),P(0,47),()=>game.StartRound(true),color:new Color(.10f,.40f,.54f));
        ButtonAt(home,"TEAM MATCH",P(.5f,.5f),P(450,60),P(0,-23),()=>game.StartRound(false));
        ButtonAt(home,"LOADOUT",P(.5f,.5f),P(450,60),P(0,-93),()=>ShowLoadout());
        ButtonAt(home,"SETTINGS / STYLE",P(.5f,.5f),P(450,60),P(0,-163),()=>ShowSettings());
        Caption(home,"Original frontier arena • no internet required",16,P(.5f,0),P(710,42),P(0,32),Color.white);
    }
    void BuildPause(){Shade(pause);Caption(pause,"PAUSED",52,P(.5f,.5f),P(540,74),P(0,130),Gold);ButtonAt(pause,"CONTINUE",P(.5f,.5f),P(380,64),P(0,45),()=>game.TogglePause());ButtonAt(pause,"SETTINGS",P(.5f,.5f),P(380,64),P(0,-35),()=>ShowSettings());ButtonAt(pause,"MAIN MENU",P(.5f,.5f),P(380,64),P(0,-115),()=>game.ReturnToMenu());}
    void BuildSettings(){Shade(settings);Caption(settings,"SETTINGS / STYLE",42,P(.5f,.5f),P(750,65),P(0,225),Gold);settingText=Caption(settings,"",22,P(.5f,.5f),P(650,138),P(0,119),Color.white);ButtonAt(settings,"- SENSITIVITY",P(.5f,.5f),P(245,55),P(-128,20),()=>game.ChangeSensitivity(-.15f),fontSize:21);ButtonAt(settings,"+ SENSITIVITY",P(.5f,.5f),P(245,55),P(128,20),()=>game.ChangeSensitivity(.15f),fontSize:21);ButtonAt(settings,"AUTO PULSE",P(.5f,.5f),P(245,55),P(-128,-45),()=>game.ToggleAuto(),fontSize:21);ButtonAt(settings,"NEXT STYLE",P(.5f,.5f),P(245,55),P(128,-45),()=>game.CycleSkin(),fontSize:21);ButtonAt(settings,"GRAPHICS QUALITY",P(.5f,.5f),P(500,55),P(0,-110),()=>game.SetQuality((game.Quality+1)%3),fontSize:21);ButtonAt(settings,"BACK",P(.5f,.5f),P(500,55),P(0,-180),()=>{if(game.InMatch)ShowPause(true);else ShowHome();});}
    // A real native appearance selector on the live fictional prop. The
    // selected cosmetic finish has no effect on match rules.
    void BuildLoadout()
    {
        Shade(loadout,.38f);
        Rounded(loadout,"Loadout card",P(.5f,.5f),P(530,600),P(-315,0),new Color(.045f,.065f,.095f,.93f));
        Caption(loadout,"FIELD STYLES",43,P(.5f,.5f),P(490,64),P(-315,241),Gold);
        Caption(loadout,"CHOOSE A FINISH",20,P(.5f,.5f),P(480,44),P(-315,183),Color.white);
        selectedStyle=Caption(loadout,"",25,P(.5f,.5f),P(440,48),P(-315,132),Gold);
        for(int i=0;i<StyleNames.Length;i++){
            int index=i;
            var button=ButtonAt(loadout,StyleNames[i],P(.5f,.5f),P(420,57),P(-315,71-i*69),()=>game.SetSkin(index),fontSize:24);
            styleCards[i]=(Image)button.targetGraphic;
            Rounded(button.gameObject,"Finish swatch",P(0,.5f),P(34,34),P(32,0),StyleSwatches[i]);
        }
        ButtonAt(loadout,"BACK",P(.5f,.5f),P(420,57),P(-315,-229),()=>ShowHome(),color:new Color(.10f,.40f,.54f));
        Rounded(loadout,"Preview label",P(.5f,.5f),P(280,46),P(326,240),new Color(.07f,.10f,.14f,.76f));
        Caption(loadout,"LIVE PREVIEW",22,P(.5f,.5f),P(270,44),P(326,240),Color.white);
    }
    void ShowLoadout(){Switch(loadout);Refresh();}
    void BuildResult(){Shade(result);resultText=Caption(result,"MATCH COMPLETE",42,P(.5f,.5f),P(850,150),P(0,100),Color.white);ButtonAt(result,"PLAY AGAIN",P(.5f,.5f),P(380,65),P(0,-30),()=>game.StartRound(game.ObjectiveMode));ButtonAt(result,"MAIN MENU",P(.5f,.5f),P(380,65),P(0,-112),()=>game.ReturnToMenu());}
    void Switch(GameObject g){home.SetActive(g==home);match.SetActive(g==match);pause.SetActive(g==pause);result.SetActive(g==result);settings.SetActive(g==settings);loadout.SetActive(g==loadout);}
    public void ShowHome(){Switch(home);Refresh();}public void ShowMatch(){Switch(match);Refresh();}public void ShowPause(bool a){Switch(a?pause:match);Refresh();}void ShowSettings(){Switch(settings);Refresh();}
    public void ShowResult(){Switch(result);resultText.text=(game.BlueScore>game.OrangeScore?"BLUE VICTORY":game.BlueScore==game.OrangeScore?"DRAW":"ORANGE VICTORY")+"\n"+game.BlueScore+" : "+game.OrangeScore;}
    public void Refresh(){if(!game||!game.Player)return;scoreA.text=game.BlueScore.ToString();scoreB.text=game.OrangeScore.ToString();int sec=Mathf.CeilToInt(game.Remaining);timer.text=$"{sec/60}:{sec%60:00}";point.text=game.ObjectiveMode?"A":"•";point.color=game.Control==0?Blue:game.Control==1?Orange:Color.white;health.text=Mathf.CeilToInt(game.Player.health).ToString();shield.text=Mathf.CeilToInt(game.Player.shield).ToString();hpFill.localScale=new Vector3(game.Player.health/CopperCrossingMatch.MaxHealth,1,1);shieldFill.localScale=new Vector3(game.Player.shield/CopperCrossingMatch.MaxShield,1,1);ammo.text=game.Reloading?"RELOAD":$"{game.Ammo} / {game.Reserve}";med.text=game.Meds.ToString();joystickDot.anchoredPosition=P(120,115)+game.MoveVisual*47;settingText.text=$"Sensitivity {game.Sensitivity:F2}\nAuto pulse: {(game.AutoPulse?"ON":"OFF")}     Style: {StyleNames[game.SkinIndex]}\nGraphics: {QualityNames[game.Quality]}";if(selectedStyle){selectedStyle.text="EQUIPPED: "+StyleNames[game.SkinIndex];for(int i=0;i<styleCards.Length;i++)if(styleCards[i])styleCards[i].color=i==game.SkinIndex?new Color(.10f,.40f,.54f):Ink;}}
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
    static readonly Vector2[] ShieldMark={new Vector2(.13f,.88f),new Vector2(.87f,.88f),new Vector2(.82f,.42f),new Vector2(.70f,.20f),new Vector2(.50f,.06f),new Vector2(.30f,.20f),new Vector2(.18f,.42f)};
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
            case "SHIELD":return Polygon(p,ShieldMark);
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
    static Sprite MakeOutlineCircle()
    {
        const int n=128;var tex=new Texture2D(n,n,TextureFormat.RGBA32,false);
        tex.name="Original circular HUD edge";tex.wrapMode=TextureWrapMode.Clamp;tex.filterMode=FilterMode.Bilinear;
        var colors=new Color32[n*n];
        for(int y=0;y<n;y++)for(int x=0;x<n;x++){
            float r=Vector2.Distance(P(x,y),P(63.5f,63.5f));
            float alpha=Mathf.Clamp01(62.5f-r)*Mathf.Clamp01(r-59.7f);
            colors[y*n+x]=new Color32(255,255,255,(byte)(alpha*255));
        }
        tex.SetPixels32(colors);tex.Apply(false,true);return Sprite.Create(tex,new Rect(0,0,n,n),P(.5f,.5f));
    }
    static Sprite MakeRoundedPanel()
    {
        const int n=48;var tex=new Texture2D(n,n,TextureFormat.RGBA32,false);
        tex.name="Original soft panel corners";tex.wrapMode=TextureWrapMode.Clamp;tex.filterMode=FilterMode.Bilinear;
        var colors=new Color32[n*n];
        for(int y=0;y<n;y++)for(int x=0;x<n;x++){
            float dx=Mathf.Max(Mathf.Abs(x-23.5f)-12f,0),dy=Mathf.Max(Mathf.Abs(y-23.5f)-12f,0);
            float alpha=Mathf.Clamp01(11.5f-Mathf.Sqrt(dx*dx+dy*dy));
            colors[y*n+x]=new Color32(255,255,255,(byte)(alpha*255));
        }
        tex.SetPixels32(colors);tex.Apply(false,true);
        return Sprite.Create(tex,new Rect(0,0,n,n),P(.5f,.5f),100,0,SpriteMeshType.FullRect,new Vector4(12,12,12,12));
    }
    static Sprite MakeCircle(){const int n=128;var tex=new Texture2D(n,n,TextureFormat.RGBA32,false);var p=new Color32[n*n];for(int y=0;y<n;y++)for(int x=0;x<n;x++){float r=Vector2.Distance(P(x,y),P(63.5f,63.5f));byte a=(byte)(Mathf.Clamp01(63-r)*255);p[y*n+x]=new Color32(255,255,255,a);}tex.SetPixels32(p);tex.Apply(false,true);return Sprite.Create(tex,new Rect(0,0,n,n),P(.5f,.5f));}
}
