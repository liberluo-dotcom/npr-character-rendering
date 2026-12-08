using System.Collections;
using System.Collections.Generic;
using UnityEngine;

[ExecuteAlways]
public class face_dir : MonoBehaviour
{
    // Start is called before the first frame update
    public Material mat;


    // Update is called once per frame
    void Update()
    {
        mat.SetVector("_face_front",Vector3.forward);
        mat.SetVector("_face_right",Vector3.right);
    }
}
