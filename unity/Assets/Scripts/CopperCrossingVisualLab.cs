using UnityEngine;

/// <summary>Internal rendering camera controls, not a playable release.</summary>
public sealed class CopperCrossingVisualLab : MonoBehaviour
{
    public GameObject foreground;
    int view;
    Vector2 last;
    bool dragging;
    float yaw,pitch;
    static Vector3 Mirror(Vector3 p)=>new Vector3(-p.x,p.y,p.z);
    static void Pose(Transform t,Vector3 godotPosition,float godotYaw,float godotPitch)
    {
        t.position=Mirror(godotPosition);
        float y=godotYaw*Mathf.Deg2Rad,p=godotPitch*Mathf.Deg2Rad;
        Vector3 dir=new Vector3(Mathf.Sin(y)*Mathf.Cos(p),Mathf.Sin(p),-Mathf.Cos(y)*Mathf.Cos(p));
        t.rotation=Quaternion.LookRotation(dir,Vector3.up);
    }
    public static void SetPlazaPose(Transform t) => Pose(t,new Vector3(-2.2f,1.72f,6.4f),-.40f*Mathf.Rad2Deg,.025f*Mathf.Rad2Deg);
    void Start() { Application.targetFrameRate=60; Screen.sleepTimeout=SleepTimeout.NeverSleep; SetView(0); }
    void SetView(int value)
    {
        view=(value+3)%3;
        if(view==0) SetPlazaPose(transform);
        else if(view==1) Pose(transform,new Vector3(1f,1.72f,5.9f),-.55f*Mathf.Rad2Deg,.025f*Mathf.Rad2Deg);
        else Pose(transform,new Vector3(17.5f,1.72f,-7f),-.24f*Mathf.Rad2Deg,.02f*Mathf.Rad2Deg);
        if(foreground) foreground.SetActive(true);
        yaw=transform.eulerAngles.y;
        pitch=transform.eulerAngles.x>180?transform.eulerAngles.x-360:transform.eulerAngles.x;
    }
    void Update()
    {
        if(Input.touchCount>0)
        {
            var touch=Input.GetTouch(0);
            if(touch.phase==TouchPhase.Began) { last=touch.position; dragging=touch.position.y<Screen.height-90; }
            if(touch.phase==TouchPhase.Moved && dragging)
            {
                var delta=touch.position-last; yaw+=delta.x*.11f; pitch=Mathf.Clamp(pitch-delta.y*.11f,-65,65);
                transform.rotation=Quaternion.Euler(pitch,yaw,0);
            }
            last=touch.position;
            if(touch.phase==TouchPhase.Ended || touch.phase==TouchPhase.Canceled) dragging=false;
        }
        else if(Input.GetMouseButton(1))
        {
            yaw+=Input.GetAxis("Mouse X")*2f;
            pitch=Mathf.Clamp(pitch-Input.GetAxis("Mouse Y")*2f,-65,65);
            transform.rotation=Quaternion.Euler(pitch,yaw,0);
        }
    }
    void OnGUI()
    {
        GUI.matrix=Matrix4x4.TRS(Vector3.zero,Quaternion.identity,new Vector3(Screen.width/1280f,Screen.height/720f,1));
        GUI.Label(new Rect(16,12,510,28),"COPPER CROSSING / INTERNAL URP VISUAL QA");
        if(GUI.Button(new Rect(16,42,130,38),"Previous"))SetView(view-1);
        if(GUI.Button(new Rect(154,42,130,38),"Next"))SetView(view+1);
        if(GUI.Button(new Rect(292,42,165,38),"Hide/show foreground") && foreground)foreground.SetActive(!foreground.activeSelf);
    }
}
