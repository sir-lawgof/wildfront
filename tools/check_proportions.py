"""Measure the built base body and skeleton against data/art/body_proportions.json
(PROPORTIONS_AND_WEAPON_ANIMATION.md section 2).

Runs in Blender headless on the EXPORTED model (assets/models/characters/base_body.glb), so it checks what the game
loads. Prints a table, writes docs/animation/proportions_report.md, exits 1 if any value is outside its tolerance.

  blender --background --factory-startup --python tools/check_proportions.py
  (python tools/build_assets.py runs it after building the characters)
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
GLB = os.path.join(ROOT, "assets", "models", "characters", "base_body.glb")
SPEC = json.load(open(os.path.join(ROOT, "data", "art", "body_proportions.json"), encoding="utf-8"))
H = float(SPEC["H"])
REPORT = os.path.join(ROOT, "docs", "animation", "proportions_report.md")
EDGES = {}   # region -> [(a, b)] world-space edges, for plane slices


def load():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=GLB)
    arm = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
    arm.data.pose_position = "REST"   # the importer leaves the first clip applied
    bpy.context.view_layer.update()
    regions = {}
    dg = bpy.context.evaluated_depsgraph_get()
    for o in bpy.context.scene.objects:
        if o.type != "MESH":
            continue
        name = o.name.split(".")[0]
        if not (name.startswith("body__")):
            continue
        ev = o.evaluated_get(dg)
        me = ev.to_mesh()
        vs = [o.matrix_world @ v.co for v in me.vertices]
        regions[name[6:]] = vs
        EDGES[name[6:]] = [(vs[e.vertices[0]], vs[e.vertices[1]]) for e in me.edges]
        ev.to_mesh_clear()
    bones = {b.name: (arm.matrix_world @ b.head_local, arm.matrix_world @ b.tail_local) for b in arm.data.bones}
    return regions, bones


def pts(regions, *names, side=None):
    out = []
    for n, vs in regions.items():
        if any(n == k or n.startswith(k + "_") for k in names):
            if side == "L" and not n.endswith("_L"):
                continue
            out += vs
    return out


def band(vs, z, dz=0.012):
    return [v for v in vs if abs(v.z - z) <= dz]


def names_of(regions, names, side=None):
    out = []
    for n in regions:
        if any(n == k or n.startswith(k + "_") for k in names):
            if side == "L" and not n.endswith("_L"):
                continue
            out.append(n)
    return out


def slice_z(regions, names, z, side=None, keep=None):
    """Points where the region surfaces cross the plane at height z (a true cross-section)."""
    out = []
    for n in names_of(regions, names, side):
        for a, b in EDGES.get(n, []):
            if (a.z - z) * (b.z - z) < 0.0:
                t = (z - a.z) / (b.z - a.z)
                q = a + (b - a) * t
                if keep is None or keep(q):
                    out.append(q)
    return out


def span(vs, axis):
    if not vs:
        return 0.0
    a = [getattr(v, axis) for v in vs]
    return max(a) - min(a)


def hull_perimeter(vs):
    p = sorted({(round(v.x, 5), round(v.y, 5)) for v in vs})
    if len(p) < 3:
        return 0.0

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, hi = [], []
    for q in p:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], q) <= 0:
            lo.pop()
        lo.append(q)
    for q in reversed(p):
        while len(hi) >= 2 and cross(hi[-2], hi[-1], q) <= 0:
            hi.pop()
        hi.append(q)
    h = lo[:-1] + hi[:-1]
    return sum(math.dist(h[i], h[(i + 1) % len(h)]) for i in range(len(h)))


def measure(regions, bones):
    hd = {n: b[0] for n, b in bones.items()}
    m = {}
    head = regions.get("head", [])
    fingers_l = pts(regions, "index", "fingers", "thumb", side="L")
    hand_l = pts(regions, "hand", side="L") + fingers_l
    foot_l = [v for v in pts(regions, "foot", "toes", "shin", side="L") if v.z < 0.06]
    lm = m["landmarks"] = {}
    lm["crown"] = max(v.z for v in head)
    lm["chin"] = hd["head"].z
    lm["shoulder"] = hd["upperarm_L"].z
    lm["elbow"] = hd["forearm_L"].z
    lm["hip"] = hd["thigh_L"].z
    lm["wrist"] = hd["hand_L"].z
    torso_mid = [v for v in pts(regions, "hips") if abs(v.x) < 0.02]
    lm["crotch"] = min(v.z for v in torso_mid) if torso_mid else 0.0
    lm["fingertip"] = min(v.z for v in fingers_l)
    lm["knee"] = hd["shin_L"].z
    lm["ankle"] = hd["foot_L"].z
    sg = m["segments"] = {}
    sg["upper_arm"] = (hd["forearm_L"] - hd["upperarm_L"]).length
    sg["forearm"] = (hd["hand_L"] - hd["forearm_L"]).length
    sg["hand"] = hd["hand_L"].z - lm["fingertip"]
    sg["palm"] = hd["hand_L"].z - hd["fingers_01_L"].z
    sg["fingers"] = hd["fingers_01_L"].z - lm["fingertip"]
    sg["thigh"] = (hd["shin_L"] - hd["thigh_L"]).length
    sg["shank"] = (hd["foot_L"] - hd["shin_L"]).length
    sg["foot"] = span(foot_l, "y")
    sg["head"] = lm["crown"] - lm["chin"]
    sg["neck"] = lm["chin"] - hd["neck"].z
    wd = m["widths"] = {}
    sl = lambda names, z, side=None, keep=None: slice_z(regions, names, z, side, keep)
    upper = [v for v in pts(regions, "chest", "clavicle", "upperarm", "neck") if 1.30 <= v.z <= 1.56]
    wd["shoulders"] = span(upper, "x")
    wd["chest"] = span(sl(["chest"], 1.33), "x")
    wd["waist"] = min(span(sl(["spine"], z), "x") for z in (1.08, 1.11, 1.14))
    not_arm = lambda q: abs(q.x) < 0.19
    wd["hips"] = max(span(sl(["hips", "thigh"], z, keep=not_arm), "x") for z in (0.88, 0.91, 0.94))
    hz = hd["head"].z + (lm["crown"] - hd["head"].z) * 0.68
    wd["head"] = span(sl(["head"], hz), "x")
    kz = hd["fingers_01_L"].z
    # hand breadth: across the metacarpal heads (index to little finger), just above the knuckles
    wd["hand"] = span(sl(["hand", "index", "fingers"], kz + 0.012, "L"), "y")
    wd["foot"] = span(foot_l, "x")
    dp = m["depths"] = {}
    dp["chest"] = span(sl(["chest"], 1.33), "y")
    dp["waist"] = span(sl(["spine"], 1.11), "y")
    dp["hips"] = max(span(sl(["hips", "thigh"], z, keep=not_arm), "y") for z in (0.88, 0.91, 0.94))
    dp["head"] = span(sl(["head"], hz), "y")
    gt = m["girths"] = {}
    el, wr, sh = hd["forearm_L"], hd["hand_L"], hd["upperarm_L"]
    # mid-neck, inside the neck column (the trapezius rises beside it at this height)
    gt["neck"] = hull_perimeter(sl(["neck", "chest", "clavicle"], (hd["neck"].z + hd["head"].z) / 2 + 0.02,
                                   keep=lambda q: abs(q.x) < 0.08))
    def near_arm(f):
        c = sh + (el - sh) * f
        return lambda q: math.hypot(q.x - c.x, q.y - c.y) < 0.085
    gt["upper_arm"] = max(hull_perimeter(sl(["upperarm"], sh.z + (el.z - sh.z) * f, "L", near_arm(f)))
                          for f in (0.35, 0.45, 0.55))
    gt["forearm"] = max(hull_perimeter(sl(["forearm"], el.z + (wr.z - el.z) * f, "L")) for f in (0.2, 0.3, 0.4))
    gt["wrist"] = hull_perimeter(sl(["forearm", "hand"], wr.z + 0.012, "L"))
    left = lambda q: q.x > 0.0
    gt["thigh"] = max(hull_perimeter(sl(["thigh"], z, "L", left)) for z in (0.76, 0.79, 0.82))
    gt["knee"] = hull_perimeter(sl(["thigh", "shin"], hd["shin_L"].z, "L"))
    gt["calf"] = max(hull_perimeter(sl(["shin"], z, "L")) for z in (0.38, 0.41, 0.44))
    gt["ankle"] = hull_perimeter(sl(["shin", "foot"], hd["foot_L"].z + 0.04, "L"))
    return m


def main():
    regions, bones = load()
    m = measure(regions, bones)
    rows, fails = [], 0
    for group in ("landmarks", "segments", "widths", "depths", "girths"):
        for k, s in SPEC[group].items():
            if k.startswith("_"):
                continue
            target = s["v"] * H
            tol = s["rel"] * target if "rel" in s else s["tol"] * H
            cur = m[group].get(k)
            ok = cur is not None and abs(cur - target) <= tol
            fails += 0 if ok else 1
            rows.append((group, k, s["v"], target, cur, cur / H if cur else 0.0, tol, ok))
    head_count = H / m["segments"]["head"] if m["segments"]["head"] else 0
    lines = ["# Body proportions report", "",
             "GENERATED by `tools/check_proportions.py` from `assets/models/characters/base_body.glb` against "
             "`data/art/body_proportions.json` (H = %.2f tiles; %.2f heads tall)." % (H, head_count), "",
             "| Group | Measure | Target (×H) | Target | Built | Built (×H) | Tolerance | |",
             "| --- | --- | --- | --- | --- | --- | --- | --- |"]
    for g, k, f, t, c, cf, tol, ok in rows:
        lines.append("| %s | %s | %.3f | %.3f | %s | %.3f | ±%.3f | %s |" % (
            g, k, f, t, "%.3f" % c if c is not None else "–", cf, tol, "ok" if ok else "**FAIL**"))
    lines += ["", "%d of %d within tolerance." % (len(rows) - fails, len(rows)), ""]
    txt = "\n".join(lines)
    os.makedirs(os.path.dirname(REPORT), exist_ok=True)
    with open(REPORT, "w", encoding="utf-8", newline="\n") as f:
        f.write(txt)
    for g, k, f, t, c, cf, tol, ok in rows:
        print("PROP %-10s %-10s target %.3f built %s tol %.3f %s" % (g, k, t, "%.3f" % c if c is not None else "-",
                                                                    tol, "ok" if ok else "FAIL"))
    print("PROP %d/%d ok, %.2f heads" % (len(rows) - fails, len(rows), head_count))
    sys.exit(1 if fails else 0)


main()
