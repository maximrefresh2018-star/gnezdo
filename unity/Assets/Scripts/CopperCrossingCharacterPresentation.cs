using UnityEngine;

// Visual-only presentation on the seven rigged characters. Decorative item
// follows existing animated hands rather than floating independently of the rig.
[DefaultExecutionOrder(100)]
public sealed class CopperCrossingCharacterPresentation : MonoBehaviour
{
    public SkinnedMeshRenderer skin;
    public Mesh closeMesh,distantMesh;
    public Transform leftHand,rightHand,leftShoulder,rightShoulder,decoration;
    public Camera viewer;
    public float detailDistance=12f;
    float nextDetail;
    public void RefreshArtPose()
    {
        if(!leftHand||!rightHand||!leftShoulder||!rightShoulder||!decoration)return;
        Vector3 hands=(leftHand.position+rightHand.position)*.5f;
        Vector3 shoulders=(leftShoulder.position+rightShoulder.position)*.5f;
        Vector3 front=Vector3.ProjectOnPlane(hands-shoulders,transform.up);
        if(front.sqrMagnitude<.001f)return;
        front.Normalize();
        // Keep the decorative game mesh with the animated palms. This does
        // not affect collision, match rules or any real-world device.
        decoration.SetPositionAndRotation(hands+front*.065f+transform.up*.035f,Quaternion.LookRotation(front,transform.up));
    }
    void LateUpdate()
    {
        RefreshArtPose();
        if(!viewer||!skin||!closeMesh||!distantMesh||Time.unscaledTime<nextDetail)return;
        nextDetail=Time.unscaledTime+.18f;
        float d2=(viewer.transform.position-transform.position).sqrMagnitude;
        // Hysteresis avoids repeatedly changing the skinned mesh around one boundary.
        float cutoff=skin.sharedMesh==closeMesh?detailDistance+1.5f:detailDistance-1.5f;
        Mesh target=d2<cutoff*cutoff?closeMesh:distantMesh;
        if(skin.sharedMesh!=target)skin.sharedMesh=target;
    }
}
