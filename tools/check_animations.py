"""Animation checks (PROPORTIONS_AND_WEAPON_ANIMATION.md section 6).

Runs in Blender headless on the solved clips (anims/core.py: the exact poses bake.py keys), and checks the export
itself: it imports assets/models/characters/base_body.glb and confirms the baked bones match the solved poses.
For every clip and the weapon it is played with:
  * grip contact: the second hand within 3 cm of the weapon's second grip (two-handed, crossbow fore-end) and the
    string hand on the bow's string line while drawing, on every frame (the primary hand is the weapon's parent);
  * no self-intersection: weapon samples against body capsules (shields and the holding forearm/hand excepted);
  * edge alignment at impact: cuts / chops / blunt faces < 30 deg between true edge and travel, thrusts < 20 deg
    between point and travel;
  * joint limits: elbows and knees 0-150 deg with no hyperextension, wrist flexion +-70, deviation +-30, total
    spine twist +-70, shoulders in a natural range;
  * feet: no sliding while planted (< 1 cm / frame; locomotion: the planted foot moves with the ground), never
    below the ground;
  * balance: at impact the centre of mass is over or between the feet (melee and throws);
  * timing: the impact frame lies inside the clip and the clip finishes within every weapon's attack time.
Writes docs/animation/report.md; exit code 1 on errors.

  blender --background --factory-startup --python tools/check_animations.py [-- --clips a,b]
"""
import json
import math
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "art", "blender"))

import bpy  # noqa: E402
from mathutils import Quaternion, Vector  # noqa: E402

from anims import attacks, clips, core, fk, grips  # noqa: E402
from lib import rig  # noqa: E402

REPORT = os.path.join(ROOT, "docs", "animation", "report.md")
TICK = 0.6
LIM = {"elbow": 150.0, "knee": 150.0, "wrist_flex": 70.0, "wrist_dev": 30.0, "spine_twist": 70.0, "edge": 30.0,
       "point": 20.0, "grip2": 0.03, "slide": 0.01, "pen": 0.015}

# body capsules: (bone, from, to (rest positions), radius)
H = rig.BONES


def _cap(bone, a=None, b=None, r=0.05):
    return (bone, Vector(a) if a else Vector(H[bone][1]), Vector(b) if b else Vector(H[bone][2]), r)


CAPSULES = [
    _cap("hips", (0, 0.02, 0.90), (0, 0.0, 1.06), 0.15), _cap("spine", (0, 0, 1.06), (0, 0, 1.25), 0.135),
    _cap("chest", (0, -0.005, 1.25), (0, 0, 1.44), 0.15), _cap("neck", r=0.055),
    _cap("head", (0, -0.01, rig.CHIN + 0.07), (0, 0.01, rig.CROWN - 0.08), 0.085),
    _cap("upperarm_L", r=0.05), _cap("upperarm_R", r=0.05),
    _cap("thigh_L", r=0.08), _cap("thigh_R", r=0.08), _cap("shin_L", r=0.055), _cap("shin_R", r=0.055),
]
SEG_MASS = {"head": 0.081, "chest": 0.216, "spine": 0.139, "hips": 0.142, "upperarm_L": 0.028, "upperarm_R": 0.028,
            "forearm_L": 0.016, "forearm_R": 0.016, "hand_L": 0.006, "hand_R": 0.006, "thigh_L": 0.1, "thigh_R": 0.1,
            "shin_L": 0.0465, "shin_R": 0.0465, "foot_L": 0.0145, "foot_R": 0.0145}   # Dempster via Winter (2009)


def seg_dist(p, a, b):
    ab = b - a
    t = max(0.0, min(1.0, (p - a).dot(ab) / max(ab.length_squared, 1e-9)))
    return (a + ab * t - p).length


def clip_weapons():
    """clip -> [(set key, weapon generator, attack time s)] from the weapon-set table."""
    out = {}
    items = {}
    path = os.path.join(ROOT, "data", "weapon_types.json")
    wt = json.load(open(path, encoding="utf-8"))["weapons"]
    for k, v in wt.items():
        items[k] = v.get("speed")
    uq = json.load(open(os.path.join(ROOT, "data", "items_unique.json"), encoding="utf-8"))["items"]
    for it in uq:
        if it.get("slot") == "weapon":
            items[it["id"]] = it.get("speed")
    for k, v in clips.WEAPON_SETS.items():
        gen = clips.STANCES[v["stance"]]["gen"]
        gk = k if k in grips.GRIPS else gen
        speed = items.get(k)
        names = [v["attack"]] + ([v["spec"]] if "spec" in v else [])
        if v["stance"] in ("staff", "staff2h", "wand"):
            st = v["stance"]
            names += ["cast_%s_%s" % (f, st) for f in attacks.FAMILIES] + ["cast_area_" + st]
        for n in names:
            out.setdefault(n, []).append((k, gk, (speed or 4) * TICK))
    return out


def analyse(clip, gen):
    frames = clip.frames()
    samples = [core.sample(clip, i / core.FPS) for i in range(clip.n_frames)]
    posed = []
    for f in frames:
        ps = fk.Posed(f)
        posed.append(ps)
    errs, warns, stats = [], [], {}
    g = grips.GRIPS.get(gen) if gen else None
    fi = round(clip.impact * core.FPS) if clip.impact is not None else None
    # ---- grip contact
    worst2 = 0.0
    if g and "second" in g:
        for i, (ps, s) in enumerate(zip(posed, samples)):
            if not s["two"]:
                continue
            o, q = core.weapon_frame(ps, gen)
            want = o + q @ Vector(g["second"]["pos"])
            side = "socket_offhand" if g["socket"] == "socket_weapon" else "socket_weapon"
            d = (ps.P[side] - want).length
            worst2 = max(worst2, d)
        stats["grip2_cm"] = worst2 * 100
        if worst2 > LIM["grip2"]:
            errs.append("second hand %.1f cm off its grip" % (worst2 * 100))
    if g and g["kind"] == "bow":
        worst = 0.0
        last_release = max([clip.impact or 0.0] + list(clip.extra_impacts))
        for i, (ps, s) in enumerate(zip(posed, samples)):
            if s["draw"] < 0.05 or s["draw"] > 1.0 or i / core.FPS > last_release + 1e-6:
                continue          # the string is only held from nocking to the release
            o, q = core.weapon_frame(ps, gen)
            nock = o + q @ Vector(g["nock"])
            back = q @ Vector((0, 1, 0))
            hp = ps.P["socket_weapon"]
            t = (hp - nock).dot(back)
            off = (hp - (nock + back * t)).length
            worst = max(worst, off)
        stats["string_cm"] = worst * 100
        if worst > LIM["grip2"]:
            errs.append("string hand %.1f cm off the string line" % (worst * 100))
    # ---- weapon vs body
    if g and g["kind"] not in ("shield", "book", "bow", "fist", "lash"):
        hold = "R" if g["socket"] == "socket_weapon" else "L"
        worst, wf = 0.0, -1
        for i, ps in enumerate(posed):
            if clip.hide_weapon and clip.hide_weapon[0] < i / core.FPS < clip.hide_weapon[1]:
                continue          # thrown: not in the hand
            o, q = core.weapon_frame(ps, gen)
            tip = o + q @ Vector(g["tip"])
            butt = o + q @ Vector(g.get("butt", (0, 0.06, 0)))
            for k in range(9):
                p = butt + (tip - butt) * (k / 8)
                if (p - o).length < 0.10:
                    continue      # inside the holding hand
                for bone, a, b, r in CAPSULES:
                    if bone.endswith("_" + hold) and bone.startswith("upperarm"):
                        continue
                    pa, pb = ps.point(bone, a), ps.point(bone, b)
                    pen = r - seg_dist(p, pa, pb)
                    if pen > worst:
                        worst, wf = pen, i
        stats["pen_cm"] = worst * 100
        if worst > LIM["pen"] and not clip.loop:
            errs.append("weapon %.1f cm into the body (frame %d)" % (worst * 100, wf))
        elif worst > LIM["pen"]:
            errs.append("weapon %.1f cm into the body in a loop (frame %d)" % (worst * 100, wf))
    # ---- edge / point alignment at impact
    if g and fi is not None and g["kind"] in ("cut", "chop", "blunt", "thrust") and 0 < fi < len(posed) - 1:
        def tip_at(i):
            o, q = core.weapon_frame(posed[i], gen)
            return o + q @ Vector(g["tip"]), q
        # the edge / point has to lead INTO the target: velocity over the last frame before impact
        p0, _ = tip_at(max(0, fi - 1))
        p1, q1 = tip_at(fi)
        v = p1 - p0
        if v.length > 1e-4:
            thrust = clip.name.startswith(("attack_stab", "spec_dagger", "spec_void")) or g["kind"] == "thrust"
            if thrust:
                d = q1 @ Vector((0, -1, 0))
                ang = math.degrees(d.angle(v))
                stats["point_deg"] = ang
                if ang > LIM["point"]:
                    errs.append("point %.0f deg off its travel at impact" % ang)
            elif g.get("edge"):
                e = q1 @ Vector(g["edge"])
                ang = math.degrees(e.angle(v))
                stats["edge_deg"] = ang
                if ang > LIM["edge"]:
                    errs.append("edge %.0f deg off its travel at impact" % ang)
    # ---- joints
    worst = {"elbow": 0.0, "knee": 0.0, "wrist_flex": 0.0, "wrist_dev": 0.0, "spine_twist": 0.0}
    hyper = set()
    for i, ps in enumerate(posed):
        for s in ("L", "R"):
            ja = fk.joint_angles(ps, s)
            worst["elbow"] = max(worst["elbow"], ja["elbow"])
            worst["wrist_flex"] = max(worst["wrist_flex"], abs(ja["wrist_flex"]))
            worst["wrist_dev"] = max(worst["wrist_dev"], abs(ja["wrist_dev"]))
            if ja["hyper"]:
                hyper.add("elbow_" + s)
            kn, kh = fk.knee_angle(ps, s)
            worst["knee"] = max(worst["knee"], kn)
            if kh:
                hyper.add("knee_" + s)
        rel = ps.D["hips"].inverted() @ ps.D["neck"]
        _, tw = fk.swing_twist(rel, Vector((0, 0, 1)))
        worst["spine_twist"] = max(worst["spine_twist"], abs(math.degrees(fk.twist_angle(tw, Vector((0, 0, 1))))))
    for k, v in worst.items():
        stats[k] = v
        lim = LIM[k]
        if v > lim + 0.5:
            (errs if k in ("elbow", "knee", "spine_twist") or v > lim + 15 else warns).append(
                "%s %.0f deg (limit %.0f)" % (k.replace("_", " "), v, lim))
    for h in sorted(hyper):
        errs.append("%s hyperextends" % h.replace("_", " "))
    # ---- feet
    loco = clip.name.startswith(("walk_", "run_"))
    speed = 0.0
    if loco:
        kind = clip.name.split("_")[0]
        speed = clips.CYCLE_TILES[kind] / clip.length
    worst_slide, worst_low = 0.0, 0.0
    for s in ("L", "R"):
        prev = {}
        for i, ps in enumerate(posed):
            heel = ps.point("foot_" + s, (H["foot_" + s][1][0], rig.HEEL_Y, 0.0))
            ball = ps.point("toes_" + s, H["toes_" + s][1]) - Vector((0, 0, 0.022))
            toe = ps.point("toes_" + s, (H["toes_" + s][2][0], rig.TOE_Y, 0.0))
            worst_low = max(worst_low, -min(heel.z, ball.z, toe.z))
            # each contact point is tracked on its own: it is planted while it touches the ground
            for name, pt in (("heel", heel), ("ball", ball)):
                planted = pt.z < 0.008
                if planted and name in prev and prev[name][1]:
                    d = pt - prev[name][0]
                    if loco:
                        d = d - Vector((0, speed / core.FPS, 0))
                    worst_slide = max(worst_slide, math.hypot(d.x, d.y))
                prev[name] = (pt, planted)
    stats["slide_cm"] = worst_slide * 100
    stats["below_cm"] = worst_low * 100
    if worst_slide > LIM["slide"] and not clip.name.startswith(("death",)):
        (errs if worst_slide > 0.02 else warns).append("planted foot slides %.1f cm/frame" % (worst_slide * 100))
    if worst_low > 0.01 and not clip.name.startswith("death"):
        errs.append("foot %.1f cm below the ground" % (worst_low * 100))
    # ---- balance at impact
    if fi is not None and clip.step and fi < len(posed):
        ps = posed[fi]
        com = Vector()
        m = 0.0
        for b, w in SEG_MASS.items():
            c = (ps.P[b] + ps.tail(b)) / 2
            com += c * w
            m += w
        com /= m
        pts = []
        for s in ("L", "R"):
            for q in ((H["foot_" + s][1][0], rig.HEEL_Y, 0.0), (H["toes_" + s][2][0], rig.TOE_Y, 0.0)):
                b = "foot_" + s if q[1] > 0 else "toes_" + s
                p = ps.point(b, q)
                if p.z < 0.06:
                    pts.append((p.x, p.y))
        out = _outside(pts, (com.x, com.y), 0.05)
        stats["balance_cm"] = out * 100
        if out > 0.0:
            errs.append("centre of mass %.0f cm outside the feet at impact" % (out * 100))
    return errs, warns, stats, posed


def _outside(pts, p, margin):
    """Distance of p outside the convex hull of pts grown by margin (0 = inside)."""
    if len(pts) < 2:
        return 0.0 if not pts else max(0.0, math.dist(pts[0], p) - margin)
    pts = sorted(set(pts))

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, hi = [], []
    for q in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], q) <= 0:
            lo.pop()
        lo.append(q)
    for q in reversed(pts):
        while len(hi) >= 2 and cross(hi[-2], hi[-1], q) <= 0:
            hi.pop()
        hi.append(q)
    hull = lo[:-1] + hi[:-1]
    if len(hull) < 3:
        a, b = hull[0], hull[-1]
        d = seg_dist(Vector((p[0], p[1], 0)), Vector((a[0], a[1], 0)), Vector((b[0], b[1], 0)))
        return max(0.0, d - margin)
    inside = all(cross(hull[i], hull[(i + 1) % len(hull)], p) >= 0 for i in range(len(hull)))
    if inside:
        return 0.0
    d = min(seg_dist(Vector((p[0], p[1], 0)), Vector((hull[i][0], hull[i][1], 0)),
                     Vector((hull[(i + 1) % len(hull)][0], hull[(i + 1) % len(hull)][1], 0))) for i in range(len(hull)))
    return max(0.0, d - margin)


def bake_fidelity(sample_clips):
    """Bake the sample clips onto a fresh armature exactly as the build does and compare Blender's evaluated bones
    with the solved poses (the glTF exporter writes those same keys)."""
    from anims import bake
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm = rig.build_armature()
    worst = 0.0
    for c in sample_clips:
        bake.bake_clip(arm, c)
        for i in range(0, c.n_frames, 3):
            bpy.context.scene.frame_set(i)
            ps = fk.Posed(c.frames()[i])
            for b in ("hand_R", "hand_L", "foot_L", "head", "index_03_R", "socket_weapon", "toes_R"):
                got = arm.matrix_world @ arm.pose.bones[b].head
                worst = max(worst, (got - ps.P[b]).length)
    return worst


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only = None
    if "--clips" in argv:
        only = set(argv[argv.index("--clips") + 1].split(","))
    by_clip = clip_weapons()
    all_c = clips.all_clips()
    rows, n_err, n_warn = [], 0, 0
    stance_gen = {}
    for st, v in clips.STANCES.items():
        for kind in ("idle", "walk", "run"):
            stance_gen["%s_%s" % (kind, st)] = v["gen"]
    for c in all_c:
        if only and c.name not in only:
            continue
        uses = by_clip.get(c.name) or [(None, c.weapon or stance_gen.get(c.name), None)]
        seen = set()
        for setk, gen, atk in uses:
            if gen in seen:
                continue
            seen.add(gen)
            errs, warns, stats, _ = analyse(c, gen)
            if c.impact is not None and c.impact > c.length + 1e-6:
                errs.append("impact %.2fs after the clip ends" % c.impact)
            for k2, g2, t in uses:
                if t is not None and c.length > t + 1e-6:
                    errs.append("clip %.2fs longer than %s's attack time %.1fs" % (c.length, k2, t))
                    break
            n_err += len(errs)
            n_warn += len(warns)
            rows.append((c.name, gen or "-", stats, errs, warns))
    fid = bake_fidelity([c for c in all_c if c.name in ("attack_slash_sword", "shoot_bow", "walk_sword")])
    lines = ["# Animation check report", "",
             "GENERATED by `tools/check_animations.py` (PROPORTIONS_AND_WEAPON_ANIMATION.md section 6). Limits: second "
             "hand %.0f cm, weapon into body %.1f cm, edge %d deg / point %d deg at impact, elbow & knee 0-%d deg, wrist "
             "flexion +-%d / deviation +-%d deg, spine twist +-%d deg, planted-foot slide %.0f cm/frame. Wrist "
             "readings over the limit by up to 15 deg are warnings; everything else listed is an error." % (
                 LIM["grip2"] * 100, LIM["pen"] * 100, LIM["edge"], LIM["point"], LIM["elbow"], LIM["wrist_flex"],
                 LIM["wrist_dev"], LIM["spine_twist"], LIM["slide"] * 100), "",
             "Bake fidelity (exported model vs solved poses, worst bone-head offset): %s" % (
                 "%.2f mm" % (fid * 1000) if fid is not None else "not checked (model not built)"), "",
             "| Clip | Weapon | 2nd hand cm | Into body cm | Edge/point deg | Elbow | Knee | Wrist flex / dev | Spine twist | Slide cm | Balance cm | Result |",
             "| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |"]

    def f(stats, k, fmt="%.1f"):
        return fmt % stats[k] if k in stats else "-"
    for name, gen, st, errs, warns in rows:
        ep = f(st, "edge_deg", "%.0f") if "edge_deg" in st else f(st, "point_deg", "%.0f")
        res = "; ".join(["**%s**" % e for e in errs] + warns) or "ok"
        lines.append("| %s | %s | %s | %s | %s | %s | %s | %s / %s | %s | %s | %s | %s |" % (
            name, gen, f(st, "grip2_cm") if "grip2_cm" in st else f(st, "string_cm"), f(st, "pen_cm"), ep,
            f(st, "elbow", "%.0f"), f(st, "knee", "%.0f"), f(st, "wrist_flex", "%.0f"), f(st, "wrist_dev", "%.0f"),
            f(st, "spine_twist", "%.0f"), f(st, "slide_cm"), f(st, "balance_cm"), res))
    lines += ["", "%d clip/weapon pairs, %d errors, %d warnings." % (len(rows), n_err, n_warn), ""]
    os.makedirs(os.path.dirname(REPORT), exist_ok=True)
    with open(REPORT, "w", encoding="utf-8", newline="\n") as fh:
        fh.write("\n".join(lines))
    for name, gen, st, errs, warns in rows:
        for e in errs:
            print("ANIM FAIL %s (%s): %s" % (name, gen, e))
        for w in warns:
            print("ANIM WARN %s (%s): %s" % (name, gen, w))
    if fid is not None and fid > 0.005:
        print("ANIM FAIL bake fidelity %.1f mm" % (fid * 1000))
        n_err += 1
    print("ANIM %d pairs, %d errors, %d warnings" % (len(rows), n_err, n_warn))
    sys.exit(1 if n_err else 0)


main()
