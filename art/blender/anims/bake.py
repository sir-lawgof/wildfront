"""Turns solved clips (core.py: one pose per frame, IK and hand poses applied) into Blender actions on the shared
armature, one action per clip, keyed on every frame with linear interpolation (the easing is already in the
frames)."""
import bpy
from mathutils import Quaternion, Vector

from .core import FPS
from .poses import BONES_ANIMATED


def _local(bone, q):
    """World-axis relative rotation (pose convention) -> pose-bone local quaternion."""
    b = bone.matrix_local.to_3x3()
    return (b.inverted() @ q.to_matrix() @ b).to_quaternion()


def _fcurves(action):
    try:
        return list(action.fcurves)
    except AttributeError:  # Blender 5: layered actions
        out = []
        for layer in action.layers:
            for strip in layer.strips:
                for cb in strip.channelbags:
                    out.extend(cb.fcurves)
        return out


def bake_clip(arm_ob, clip):
    action = bpy.data.actions.new(clip.export_name)
    action.use_fake_user = True
    arm_ob.animation_data_create()
    arm_ob.animation_data.action = action
    pbs = arm_ob.pose.bones
    for pb in pbs:
        pb.rotation_mode = "QUATERNION"
    hips_rest = arm_ob.data.bones["hips"].matrix_local.to_3x3()
    prev = {}
    for i, pose in enumerate(clip.frames()):
        for name in BONES_ANIMATED:
            pb = pbs[name]
            q = _local(pb.bone, pose.get(name, Quaternion()))
            if name in prev and prev[name].dot(q) < 0.0:
                q.negate()  # stay in one hemisphere so interpolation takes the short way
            prev[name] = q
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=i, group=name)
        pbs["hips"].location = hips_rest.inverted() @ Vector(pose.get("loc", (0.0, 0.0, 0.0)))
        pbs["hips"].keyframe_insert("location", frame=i, group="hips")
        if clip.hide_weapon:
            # a thrown weapon leaves the hand at release and a fresh one is in hand again by the end
            t = i / FPS
            gone = clip.hide_weapon[0] < t < clip.hide_weapon[1]
            pbs["socket_weapon"].scale = Vector((0.001, 0.001, 0.001)) if gone else Vector((1.0, 1.0, 1.0))
            pbs["socket_weapon"].keyframe_insert("scale", frame=i, group="socket_weapon")
    for fc in _fcurves(action):
        for kp in fc.keyframe_points:
            kp.interpolation = "CONSTANT" if fc.data_path.endswith("scale") else "LINEAR"
    action.use_frame_range = True
    action.frame_range = (0, clip.n_frames - 1)
    return action


def bake_all(arm_ob, clips):
    for c in clips:
        bake_clip(arm_ob, c)
    arm_ob.animation_data.action = None
    for pb in arm_ob.pose.bones:
        pb.rotation_quaternion = Quaternion()
        pb.location = Vector()
        pb.scale = Vector((1.0, 1.0, 1.0))
