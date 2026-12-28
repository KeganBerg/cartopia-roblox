"""Animates the townspeople in Blender and bakes the result into src/shared/PeopleMoves.luau.

Every person drawn by client/TownLife hangs on a few joints that code turns each frame. This rig has
those same joints, in both body styles' sizes, with inverse kinematics on the hands and feet: a foot
on the ground stays where it was put while the hips move over it, and a hand goes to a hip, a wrist
or a chin rather than to a guessed angle. client/PeopleMotion plays the baked clips back.

    pip install bpy==5.3.1 && python3 tools/anim/people.py
    blender --background --python tools/anim/people.py          (the same, in a full Blender)

BLEND=people.blend also saves the rig with every clip as an action, to open and look at.

Sizes are the figure's own units (a person is 0.69 tall), x to the side, y up, z the way they face.
A side is -1 or 1: its limbs are at x < 0 or x > 0. A clip's channels, in order, are CHANNELS.
"""

import math
import os
import re
import sys

import bpy
from mathutils import Euler, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
OUT = os.path.join(ROOT, "src/shared/PeopleMoves.luau")
U = 10  # Blender units to the figure unit (its IK solver is happier with metres than centimetres)
PI = math.pi

# Each style's joints (client/TownLife BLOCKY and HUMAN): shoulder and hip spread, shoulder height,
# neck, leg lengths, ankle height, and the shoe's heel and ball, from the ankle.
STYLES = {
    "blocky": dict(sx=0.1425, sy=0.255, hx=0.05, neck=0.352, thigh=0.115, shin=0.1, ankle=0.025, heel=-0.05, ball=0.07, half=0.1, deep=0.065),
    "human": dict(sx=0.097, sy=0.225, hx=0.038, neck=0.27, thigh=0.15, shin=0.135, ankle=0.034, heel=-0.034, ball=0.06, half=0.075, deep=0.05),
}
UPPER, FORE = 0.1, 0.105  # shoulder to elbow to the middle of the hand

CHANNELS = ["sway", "hip", "lean", "twist", "roll", "nod", "look", "tilt",
            "swingA", "kneeA", "spreadA", "footA", "swingB", "kneeB", "spreadB", "footB",
            "armA", "outA", "turnA", "elbowA", "armB", "outB", "turnB", "elbowB"]


def to_blender(p):  # (figure x, y up, z forward -> Blender x, y back, z up)
    return Vector((p[0], -p[2], p[1])) * U


def to_figure(v):
    return Vector((v.x, v.z, -v.y)) / U


# ---- The rig --------------------------------------------------------------------------------------

def build_rig(name, s):
    """One armature. Bones that point straight up have the figure's own axes as their local ones, so
    what's keyed on them is in its units; the limbs are real chains with IK to the hands and feet."""
    data = bpy.data.armatures.new(name)
    rig = bpy.data.objects.new(name, data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode="EDIT")
    stand = s["thigh"] + s["shin"] + s["ankle"]

    def bone(key, at, parent=None, tail=None, deform=True):
        b = data.edit_bones.new(key)
        b.head = to_blender(at)
        b.tail = to_blender(tail if tail else (at[0], at[1] + 0.04, at[2]))
        b.use_deform = deform
        if parent:
            b.parent = data.edit_bones[parent]
        return b

    bone("hips", (0, stand, 0))
    bone("torso", (0, stand, 0), "hips")
    bone("head", (0, stand + s["neck"], 0), "torso")
    for tag, side in (("A", -1), ("B", 1)):
        x = side * s["hx"]
        # (Bent a touch at rest, so the solver knows which way a knee and an elbow go.)
        bent = lambda long: math.sqrt(long**2 - 0.006**2)
        knee = stand - bent(s["thigh"])
        bone("thigh" + tag, (x, stand, 0), "hips", (x, knee, 0.006))
        bone("shin" + tag, (x, knee, 0.006), "thigh" + tag, (x, knee - bent(s["shin"]), 0))
        bone("foot" + tag, (x, s["ankle"], 0), None, deform=False)
        bone("kneeAim" + tag, (x, stand - s["thigh"], 0.5), "hips", deform=False)
        sx, sy = side * s["sx"], stand + s["sy"]
        elbow = sy - bent(UPPER)
        bone("upper" + tag, (sx, sy, 0), "torso", (sx, elbow, -0.006))
        bone("fore" + tag, (sx, elbow, -0.006), "upper" + tag, (sx, elbow - bent(FORE), 0))
        bone("hand" + tag, (sx, sy, 0), "torso", deform=False)
        bone("elbowAim" + tag, (sx, sy, 0), "torso", deform=False)
    bpy.ops.object.mode_set(mode="POSE")
    pb = rig.pose.bones
    for b in pb:
        b.rotation_mode = "ZYX" if b.name in ("torso",) else "YXZ" if b.name == "head" else "XYZ"
    pb["head"].rotation_mode = "ZYX"
    for tag in "AB":
        for low, goal, aim in (("shin", "foot", "kneeAim"), ("fore", "hand", "elbowAim")):
            c = pb[low + tag].constraints.new("IK")
            c.target, c.subtarget = rig, goal + tag
            c.pole_target, c.pole_subtarget = rig, aim + tag
            c.chain_count = 2
            c.iterations = 200
    # Which way round the solver has each pole is the bone's roll's doing: found by trying.
    for tag in "AB":
        set_hand(pb, tag, (0, -0.15, 0.06), (0.03 * (-1 if tag == "A" else 1), -0.06, -0.4))
        pb["hips"].location = (0, -0.03 * U, 0)
        for low, up, aim in (("shin", "thigh", "kneeAim"), ("fore", "upper", "elbowAim")):
            c = pb[low + tag].constraints[0]
            best = None
            for a in range(0, 360, 90):
                c.pole_angle = math.radians(a if a <= 180 else a - 360)
                bpy.context.view_layer.update()
                miss = (pb[low + tag].head - pb[aim + tag].head).length
                if best is None or miss < best[0]:
                    best = (miss, c.pole_angle)
            c.pole_angle = best[1]
    pb["hips"].location = (0, 0, 0)
    bpy.ops.object.mode_set(mode="OBJECT")
    return rig


def set_hand(pb, tag, at, aim):
    pb["hand" + tag].location = Vector(at) * U
    pb["elbowAim" + tag].location = Vector(aim) * U


# ---- Keys -----------------------------------------------------------------------------------------

class Clip:
    """One action. `t` runs 0 to 1 over the clip, which loops: the last key is the first again."""

    def __init__(self, rig, style, name, frames, fps):
        self.rig, self.style, self.s, self.name, self.frames, self.fps = rig, style, STYLES[style], name, frames, fps
        self.curves = {}
        self.shins = None
        self.miss = {"foot": 0, "hand": 0}

    def key(self, bone, channel, index, points):
        self.curves[(bone, channel, index)] = points

    def all(self, bone, channel, points):  # points: { t: (x, y, z) }
        for i in range(3):
            self.key(bone, channel, i, {t: v[i] for t, v in points.items()})

    def hand(self, side, points):  # { t: (hand from the shoulder, which way the elbow points) }
        tag = "A" if side < 0 else "B"
        self.all("hand" + tag, "location", {t: Vector(p[0]) * U for t, p in points.items()})
        self.all("elbowAim" + tag, "location", {t: (Vector(p[0]) / 2 + Vector(p[1]).normalized() * 0.4) * U for t, p in points.items()})

    def bake(self):
        action = bpy.data.actions.new(f"{self.style}.{self.name}")
        self.rig.animation_data_create()
        self.rig.animation_data.action = action
        for b in self.rig.pose.bones:
            b.location = (0, 0, 0)
            b.rotation_euler = (0, 0, 0)
        for (bone, channel, index), points in self.curves.items():
            path = f'pose.bones["{bone}"].{channel}'
            fc = action.fcurve_ensure_for_datablock(self.rig, path, index=index)
            pts = sorted(points.items())
            if pts[-1][0] < 1:
                pts.append((pts[0][0] + 1, pts[0][1]))
            # (A clip's ends join: a key either side of the loop gives its curve the right slope there.)
            n = len(pts) - 1
            span = [(t - 1, v) for t, v in pts[:n]] + pts[:n] + [(t + 1, v) for t, v in pts[:n]]
            fc.keyframe_points.add(len(span))
            for k, (t, v) in zip(fc.keyframe_points, span):
                k.co = (t * self.frames, v)
                k.interpolation = "BEZIER"
                k.handle_left_type = k.handle_right_type = "AUTO_CLAMPED"
            fc.update()
        rows = []
        scene = bpy.context.scene
        for f in range(self.frames):
            scene.frame_set(f)
            rows.append(self.read())
            if self.shins:
                t = f / self.frames
                for i, tag in enumerate("AB"):
                    tuck = ease_keys({k: v[i] for k, v in self.shins.items()}, t)
                    at = CHANNELS.index("swing" + tag)
                    rows[-1][at:at + 4] = [-1.54, 1.54 + tuck, 0.05, max(0, tuck) * 0.9]
            self.check(rows[-1])
        for col in range(len(CHANNELS)):  # (no jumps of a whole turn between samples)
            if CHANNELS[col] in ("sway", "hip"):
                continue
            for i in range(1, len(rows)):
                while rows[i][col] - rows[i - 1][col] > PI:
                    rows[i][col] -= 2 * PI
                while rows[i][col] - rows[i - 1][col] < -PI:
                    rows[i][col] += 2 * PI
        return rows

    def check(self, row):
        """How far off the game's own sums put each ankle and hand from where they were keyed."""
        s, pb = self.s, self.rig.evaluated_get(bpy.context.evaluated_depsgraph_get()).pose.bones
        v = dict(zip(CHANNELS, row))
        rot = lambda x, y, z, order="ZYX": Euler((x, y, z), order).to_matrix()
        for tag, side in (("A", -1), ("B", 1)):
            thigh = rot(0, 0, side * v["spread" + tag]) @ rot(v["swing" + tag], 0, 0)
            ankle = Vector((v["sway"] + side * s["hx"], v["hip"], 0)) + thigh @ (Vector((0, -s["thigh"], 0)) + rot(v["knee" + tag], 0, 0) @ Vector((0, -s["shin"], 0)))
            if not self.shins:
                self.miss["foot"] = max(self.miss["foot"], (ankle - to_figure(pb["foot" + tag].head)).length)
            torso = rot(v["lean"], v["twist"], v["roll"])
            arm = rot(0, 0, side * v["out" + tag]) @ rot(v["arm" + tag], 0, 0) @ rot(0, -side * v["turn" + tag], 0)
            hand = Vector((side * s["sx"], s["sy"], 0)) + arm @ (Vector((0, -UPPER, 0)) + rot(-v["elbow" + tag], 0, 0) @ Vector((0, -FORE, 0)))
            hand = Vector((v["sway"], v["hip"], 0)) + torso @ hand
            self.miss["hand"] = max(self.miss["hand"], (hand - to_figure(pb["hand" + tag].head)).length)

    def read(self):
        rig = self.rig.evaluated_get(bpy.context.evaluated_depsgraph_get())
        pb = rig.pose.bones
        hips = to_figure(pb["hips"].head)
        torso = pb["torso"].rotation_euler
        head = pb["head"].rotation_euler
        out = [hips.x, hips.y, torso.x, torso.y, torso.z, head.x, head.y, head.z]
        for tag in "AB":
            side = -1 if tag == "A" else 1
            up = (to_figure(pb["thigh" + tag].tail) - to_figure(pb["thigh" + tag].head)).normalized()
            low = (to_figure(pb["shin" + tag].tail) - to_figure(pb["shin" + tag].head)).normalized()
            swing = math.asin(max(-1, min(1, -up.z)))
            spread = math.atan2(up.x, -up.y)
            # (The game bends a knee in the plane the thigh swings in.)
            flat = Euler((0, 0, -spread)).to_matrix() @ low
            knee = math.atan2(-flat.z, -flat.y) - swing
            out += [swing, knee, side * spread, pb["foot" + tag].rotation_euler.x]
        turn = Euler((torso.x, torso.y, torso.z), "ZYX").to_matrix().inverted()
        for tag in "AB":
            side = -1 if tag == "A" else 1
            up = turn @ (to_figure(pb["upper" + tag].tail) - to_figure(pb["upper" + tag].head)).normalized()
            low = turn @ (to_figure(pb["fore" + tag].tail) - to_figure(pb["fore" + tag].head)).normalized()
            pitch = math.asin(max(-1, min(1, -up.z)))
            roll = math.atan2(up.x, -up.y)
            f = Euler((-pitch, 0, 0)).to_matrix() @ (Euler((0, 0, -roll)).to_matrix() @ low)
            bend = math.acos(max(-1, min(1, -f.y)))
            twist = math.atan2(f.x, f.z) if bend > 0.02 else 0
            out += [pitch, side * roll, -side * twist, bend]
        return out


# ---- Walking and jogging --------------------------------------------------------------------------

def gait(c, stride, stance, lift, strike, push, bounce, crouch, sway, width):
    """Feet that hold the ground. One loop is two steps; side A's heel lands at t = 0, B's at 0.5.
    stride: how far a loop carries them. stance: how much of it a foot is down. lift: how high the
    ankle comes through. strike, push: the shoe's tilt as it lands (toe up) and leaves (heel up)."""
    s = c.s
    n = c.frames
    reach = (s["thigh"] + s["shin"]) * 0.992

    def ankle(pitch, contact):  # the ankle over a shoe tilted about its heel (toe up) or its ball
        pivot = s["heel"] if pitch < 0 else s["ball"]
        y, z = s["ankle"], -pivot
        return (y * math.cos(pitch) - z * math.sin(pitch), contact + pivot + y * math.sin(pitch) + z * math.cos(pitch))

    def smooth(x):
        x = max(0, min(1, x))
        return x * x * (3 - 2 * x)

    def down(u):  # on the ground, u 0 to 1: heel first, flat, then rolling off the ball
        land, leave = 0.16, 0.58
        pitch = -strike * (1 - smooth(u / land)) if u < land else push * smooth((u - leave) / (1 - leave)) if u > leave else 0
        y, z = ankle(pitch, stride * stance * (0.5 - u))
        return y, z, pitch

    def foot(t):
        t %= 1
        if t < stance:
            return down(t / stance)
        u = (t - stance) / (1 - stance)
        y0, z0, p0 = down(1)
        y1, z1, p1 = down(0)
        # Leaves and lands at the ground's own speed, so it neither kicks nor stabs.
        m = -stride * (1 - stance)
        h00, h10 = 2 * u**3 - 3 * u * u + 1, u**3 - 2 * u * u + u
        z = h00 * z0 + h10 * m + (1 - h00) * z1 + (u**3 - u * u) * m
        y = y0 + (y1 - y0) * smooth(u) + lift * math.sin(PI * u**0.8) ** 2 * (1 - 0.35 * u)
        return y, z, p0 + (p1 - p0) * smooth(min(1, u * 1.15))

    ts = [i / n for i in range(n)]
    # The hips as high as the legs on the ground allow, eased into one smooth rise and fall a step.
    top = []
    for t in ts:
        room = [s["thigh"] + s["shin"] + s["ankle"]]
        for o in (0, 0.5):
            y, z, _ = foot(t + o)
            room.append(y + math.sqrt(max(0, reach**2 - z * z)))
        top.append(min(room))
    low = min(top)
    mid = stance / 2 - (0 if stance > 0.5 else 0.25)  # (walking they're highest over a foot; jogging, between)
    hip = [low - crouch + bounce * (0.5 + 0.5 * math.cos(4 * PI * (t - mid))) for t in ts]
    over = max(0, max(h - k for h, k in zip(hip, top)))
    hip = [h - over for h in hip]
    stand = s["thigh"] + s["shin"] + s["ankle"]
    c.all("hips", "location", {t: (-sway * math.sin(2 * PI * (t + 0.02)) * U, (h - stand) * U, 0) for t, h in zip(ts, hip)})
    for tag, side, o in (("A", -1, 0), ("B", 1, 0.5)):
        path = [foot(t + o) for t in ts]
        c.all("foot" + tag, "location", {t: (side * width * U, (y - s["ankle"]) * U, z * U) for t, (y, z, _) in zip(ts, path)})
        c.key("foot" + tag, "rotation_euler", 0, {t: p for t, (_, _, p) in zip(ts, path)})


def arm_at(side, pitch, out, bend, turn=0.0):
    """Where the hand and elbow go for an arm hung at these angles (for swings, which are angles)."""
    m = Euler((0, 0, side * out)).to_matrix() @ Euler((pitch, 0, 0)).to_matrix() @ Euler((0, -side * turn, 0)).to_matrix()
    elbow = m @ Vector((0, -UPPER, 0))
    hand = elbow + m @ (Euler((-bend, 0, 0)).to_matrix() @ Vector((0, -FORE, 0)))
    away = elbow - hand / 2
    if away.length < 1e-4:
        away = m @ Vector((0, 0, -1))
    return hand, away


def swing_arms(c, amount, middle, out, bend, more, turn, late):
    """Arms against the legs; the forearm trails the upper arm by `late`, folding as it comes up."""
    ts = [i / 16 for i in range(16)]
    for side, o in ((-1, 0), (1, 0.5)):
        c.hand(side, {t: arm_at(side, middle + amount * math.cos(2 * PI * (t + o - 0.03)), out,
                                bend + more * (0.5 - 0.5 * math.cos(2 * PI * (t + o - 0.03 - late))), turn) for t in ts})


def walk(c):
    human = c.style == "human"
    gait(c, stride=2 * PI / 14, stance=0.57, lift=0.022 if human else 0.012, strike=0.34 if human else 0.26, push=0.8 if human else 0.5, bounce=0.02, crouch=0.002, sway=0.0075 if human else 0.009, width=-0.008 if human else -0.004)
    c.all("torso", "rotation_euler", {
        0: (0.05, -0.13, 0), 0.25: (0.03, 0.02, 0.028), 0.5: (0.05, 0.13, 0), 0.75: (0.03, -0.02, -0.028)})
    c.all("head", "rotation_euler", {
        0: (-0.02, 0.1, 0), 0.25: (-0.035, -0.015, -0.022), 0.5: (-0.02, -0.1, 0), 0.75: (-0.035, 0.015, 0.022)})
    swing_arms(c, 0.44, -0.03, 0.1 if human else 0.05, 0.2, 0.4, 0.25, 0.06)


def jog(c):
    human = c.style == "human"
    gait(c, stride=2 * PI / 10, stance=0.36, lift=0.1 if human else 0.055, strike=0.12, push=0.95 if human else 0.7, bounce=0.03, crouch=0.004, sway=0.004, width=-0.012 if human else -0.004)
    c.all("torso", "rotation_euler", {
        0: (0.15, -0.2, 0), 0.25: (0.12, 0.03, 0.02), 0.5: (0.15, 0.2, 0), 0.75: (0.12, -0.03, -0.02)})
    c.all("head", "rotation_euler", {
        0: (-0.1, 0.17, 0), 0.25: (-0.08, -0.03, -0.02), 0.5: (-0.1, -0.17, 0), 0.75: (-0.08, 0.03, 0.02)})
    swing_arms(c, 0.68 if human else 0.58, 0.1 if human else 0.16, 0.16 if human else 0.07, 1.35 if human else 1.1, 0.5 if human else 0.35, 0.4 if human else 0.2, 0.05)


# ---- Standing -------------------------------------------------------------------------------------
# Every standing clip starts and ends in the same easy stance, so any can follow any other.

def rest_arm(c, side):
    return arm_at(side, 0.0, 0.1 if c.style == "human" else 0.045, 0.24, 0.3)


def stand(c, weight, head, breath=4, torso=None):
    """weight: { t: -1 to 1 } which foot they lean on. The feet stay put; the hips go over them."""
    s = c.s
    full = s["thigh"] + s["shin"] + s["ankle"]
    c.all("hips", "location", {t: (w * 0.022 * U, (-0.004 - 0.0035 * abs(w)) * U, 0) for t, w in weight.items()})
    for tag, side in (("A", -1), ("B", 1)):
        c.all("foot" + tag, "location", {0: (side * 0.012 * U, 0, side * 0.006 * U)})
    # The shoulders tip back over the hips, so they stand rather than lean.
    keys = {}
    if torso:
        keys = torso
    else:
        for t, w in weight.items():
            keys[t] = (0.0, 0.05 * w, 0.055 * w)
    c.all("torso", "rotation_euler", keys)
    # Breathing rides on the lean: a few slow breaths a loop.
    base = {t: v[0] for t, v in keys.items()}
    c.key("torso", "rotation_euler", 0, {i / (breath * 2): lerp_keys(base, i / (breath * 2)) + (-0.014 if i % 2 else 0.004) for i in range(breath * 2)})
    c.all("head", "rotation_euler", head)


def ease_keys(keys, t):
    pts = sorted(keys.items())
    pts = [(pts[-1][0] - 1, pts[-1][1])] + pts + [(pts[0][0] + 1, pts[0][1])]
    for (a, va), (b, vb) in zip(pts, pts[1:]):
        if a <= t <= b and b > a:
            u = (t - a) / (b - a)
            return va + (vb - va) * u * u * (3 - 2 * u)
    return pts[-1][1]


def lerp_keys(keys, t):
    pts = sorted(keys.items())
    pts = [(pts[-1][0] - 1, pts[-1][1])] + pts + [(pts[0][0] + 1, pts[0][1])]
    for (a, va), (b, vb) in zip(pts, pts[1:]):
        if a <= t <= b:
            return va + (vb - va) * ((t - a) / (b - a) if b > a else 0)
    return pts[-1][1]


def shift(c):  # weight from one foot to the other, a look each way
    stand(c, {0: 0, 0.12: 0.9, 0.42: 1, 0.56: -0.8, 0.86: -0.9},
          {0: (0.02, 0, 0), 0.12: (0.03, 0.08, -0.05), 0.24: (0.0, 0.5, -0.04), 0.4: (0.02, 0.46, -0.05), 0.56: (0.05, -0.1, 0.04), 0.7: (0, -0.42, 0.04), 0.86: (0.03, -0.3, 0.05)})
    for side in (-1, 1):
        r = rest_arm(c, side)
        c.hand(side, {0: r, 0.2: arm_at(side, 0.05, 0.1 if c.style == "human" else 0.05, 0.3, 0.35), 0.6: arm_at(side, -0.07, 0.12 if c.style == "human" else 0.06, 0.2, 0.3), 0.9: r})


def on_hip(c, side):
    s = c.s
    return ((side * (s["half"] + 0.018 - s["sx"]), 0.055 - s["sy"], 0.012), (side * 1, 0.1, -0.55))


def hips_(c):  # hands to hips, a look about, and down again
    stand(c, {0: 0, 0.16: 0.5, 0.5: 0.7, 0.8: -0.2},
          {0: (0.02, 0, 0), 0.14: (-0.04, 0.05, 0), 0.32: (-0.07, 0.42, 0), 0.46: (-0.05, 0.36, 0), 0.6: (-0.06, -0.38, 0), 0.74: (-0.03, -0.3, 0), 0.9: (0.02, 0, 0)})
    for side, d in ((-1, 0), (1, 0.025)):
        h = on_hip(c, side)
        mid = arm_at(side, 0.05, 0.42, 0.9, 0.2)
        c.hand(side, {0: rest_arm(c, side), 0.05 + d: rest_arm(c, side), 0.1 + d: mid, 0.16 + d: h, 0.78 + d: h, 0.84 + d: mid, 0.9 + d: rest_arm(c, side)})


def folded(c):  # arms crossed
    s = c.s
    stand(c, {0: 0, 0.18: -0.6, 0.5: -0.7, 0.62: 0.6, 0.84: 0.4},
          {0: (0.02, 0, 0), 0.16: (0.06, -0.06, 0), 0.34: (0.0, -0.35, 0.03), 0.5: (0.02, -0.3, 0.03), 0.66: (0.0, 0.3, -0.03), 0.8: (0.03, 0.2, -0.02), 0.92: (0.02, 0, 0)})
    for side, up, out in ((-1, 0.148, 0.026), (1, 0.128, 0.046)):
        # (A blocky body's arms are too short to cross: its hands meet in front instead.)
        over = 0.034 if c.style == "human" else -0.035
        front = ((-side * (s["sx"] + over), up - s["sy"], s["deep"] + out), (side * 0.8, -0.8, 0.2))
        mid = ((-side * 0.03, -0.155, 0.105), (side * 1, -0.35, -0.2))
        r = rest_arm(c, side)
        c.hand(side, {0: r, 0.05: r, 0.11: mid, 0.18: front, 0.76: front, 0.83: mid, 0.9: r})


def watch(c):  # a glance at the wrist
    s = c.s
    stand(c, {0: 0, 0.2: 0.6, 0.6: 0.5},
          {0: (0.02, 0, 0), 0.22: (0.0, 0.3, 0), 0.34: (0.05, 0.1, 0), 0.42: (0.34, -0.22, 0.04), 0.6: (0.36, -0.2, 0.05), 0.7: (0, 0.05, 0), 0.82: (-0.02, 0.34, 0), 0.94: (0.02, 0, 0)})
    for side in (-1, 1):
        r = rest_arm(c, side)
        if side == 1:
            c.hand(side, {0: r, 0.5: arm_at(side, 0.04, 0.1, 0.28, 0.3)})
        else:
            up = ((0.075, 0.13 - s["sy"], s["deep"] + 0.075), (side * 1, -0.7, 0))
            mid = arm_at(side, -0.25, 0.16, 0.9, 0.3)
            c.hand(side, {0: r, 0.3: r, 0.36: mid, 0.42: up, 0.6: up, 0.67: mid, 0.74: r})


def think(c):  # a hand to the chin, the other arm across under it
    s = c.s
    stand(c, {0: 0, 0.2: -0.7, 0.75: -0.6},
          {0: (0.02, 0, 0), 0.2: (0.08, -0.1, 0.05), 0.36: (-0.06, -0.3, 0.07), 0.52: (0.02, -0.2, 0.05), 0.66: (0.1, 0.12, 0.03), 0.8: (0.03, 0.05, 0), 0.92: (0.02, 0, 0)})
    chin = s["neck"] - (0.022 if c.style == "human" else 0.105)
    deep = 0.094 if c.style == "human" else 0.125
    for side in (-1, 1):
        r = rest_arm(c, side)
        if side == 1:
            up = ((0.018 - s["sx"], chin - s["sy"], deep), (0.45, -1, 0.35))
            mid = ((-0.03, -0.09, 0.12), (0.6, -1, 0))
        else:
            up = (((0.055 if c.style == "human" else -0.02) + s["sx"], 0.13 - s["sy"], s["deep"] + 0.03), (-0.8, -0.8, 0.1))
            mid = ((0.04, -0.15, 0.1), (-1, -0.4, -0.2))
        c.hand(side, {0: r, 0.06: r, 0.13: mid, 0.2: up, 0.74: up, 0.81: mid, 0.89: r})


def talk(c):  # telling someone something: open hands, nods
    stand(c, {0: 0, 0.15: 0.5, 0.45: 0.7, 0.6: -0.4, 0.85: -0.3},
          {0: (0.02, 0, 0), 0.1: (-0.04, 0.1, 0.03), 0.18: (0.07, 0.08, 0.03), 0.26: (-0.03, 0.12, 0.0), 0.4: (0.06, 0, -0.05), 0.5: (-0.04, -0.1, -0.05), 0.6: (0.08, -0.08, 0), 0.68: (-0.02, -0.05, 0.03), 0.8: (0.05, 0, 0.02)})
    for side in (-1, 1):
        r = rest_arm(c, side)
        low = arm_at(side, -0.18, 0.13, 1.15, 0.0)
        open_ = arm_at(side, -0.32, 0.26, 1.35, -0.45)
        if side == 1:
            c.hand(side, {0: r, 0.06: r, 0.13: low, 0.19: open_, 0.26: low, 0.36: open_, 0.44: low, 0.52: r, 0.9: r})
        else:
            c.hand(side, {0: r, 0.3: r, 0.37: low, 0.44: open_, 0.52: low, 0.6: open_, 0.68: low, 0.76: r, 0.9: r})


def wave(c):  # one hand up beside the head, side to side from the elbow
    r = rest_arm(c, 1)
    stand(c, {0: 0, 0.2: -0.7, 0.8: -0.6},
          {0: (0.02, 0, 0), 0.16: (-0.08, 0.05, -0.07), 0.8: (-0.07, 0.05, -0.06), 0.95: (0.02, 0, 0)}, breath=2)
    out = 0.115 if c.style == "human" else 0.11
    keys = {0: r, 0.04: arm_at(1, -0.15, 0.3, 0.7, -0.2), 0.11: ((0.13, 0.0, 0.055), (0.7, -1, -0.1))}
    for i in range(7):
        t = 0.19 + i * 0.095
        keys[t] = ((out + (0.05 if i % 2 == 0 else -0.03), 0.105, 0.035), (0.75, -1, -0.15))
    keys[0.85] = ((0.13, 0.0, 0.055), (0.7, -1, -0.1))
    keys[0.95] = arm_at(1, -0.1, 0.22, 0.5, 0)
    c.hand(1, keys)
    c.hand(-1, {0: rest_arm(c, -1)})


# ---- Sitting ---------------------------------------------------------------------------------------
# On a seat: the game says how high it is. Thighs lie level on it and the shins hang, which the feet's
# IK can't hold (a level thigh's spread is any angle at all), so a seated leg is keyed as angles.

def seat(c, torso, head, breath=4, shins=None):
    s = c.s
    down = s["shin"] + s["ankle"]  # (hips at knee height, thighs level)
    stand_ = s["thigh"] + s["shin"] + s["ankle"]
    c.all("hips", "location", {0: (0, (down - stand_) * U, 0)})
    # shins: { t: (A's, B's) }, how far each is drawn in under the seat (or put out in front, below 0).
    c.shins = shins or {0: (0, 0)}
    c.all("torso", "rotation_euler", torso)
    base = {t: v[0] for t, v in torso.items()}
    c.key("torso", "rotation_euler", 0, {i / (breath * 2): lerp_keys(base, i / (breath * 2)) + (-0.016 if i % 2 else 0.004) for i in range(breath * 2)})
    c.all("head", "rotation_euler", head)


def lap(c, side, lean=0.0):  # a hand resting on the thigh (which a leaning body brings nearer)
    s = c.s
    out, top, along = (0.045, 0.08, 0.6) if c.style == "blocky" else (0.012, 0.056, 0.62)
    knee = Vector((side * (s["hx"] + out), top, s["thigh"] * along))
    at = Euler((-lean, 0, 0)).to_matrix() @ knee - Vector((side * s["sx"], s["sy"], 0))
    return (at, (side * 0.9, -0.25, -1))


def sit(c):  # hands on the lap, looking about
    seat(c, {0: (-0.05, 0, 0), 0.3: (-0.05, 0.06, 0.02), 0.7: (-0.05, -0.06, -0.02)},
         {0: (0.04, 0, 0), 0.14: (0.03, 0.1, 0), 0.26: (0.0, 0.52, 0), 0.42: (0.02, 0.46, 0), 0.56: (0.1, -0.02, 0), 0.68: (0.01, -0.45, 0), 0.86: (0.02, -0.38, 0)},
         shins={0: (0, 0), 0.1: (0, 0), 0.22: (0, -0.3), 0.78: (0, -0.3), 0.9: (0, 0)})
    for side in (-1, 1):
        c.hand(side, {0: lap(c, side, -0.05)})


def sit_forward(c):  # elbows down towards the knees for a while, then back up
    lean = 0.42
    seat(c, {0: (-0.05, 0, 0), 0.08: (-0.05, 0, 0), 0.22: (lean, 0.03, 0), 0.7: (lean, -0.03, 0), 0.84: (-0.05, 0, 0)},
         {0: (0.04, 0, 0), 0.22: (-0.22, 0.05, 0), 0.38: (-0.24, 0.38, 0), 0.52: (-0.12, 0.0, 0), 0.64: (-0.24, -0.34, 0), 0.84: (0.04, 0, 0)},
         shins={0: (0, 0), 0.08: (0, 0), 0.2: (0.3, 0.3), 0.72: (0.3, 0.3), 0.86: (0, 0)})
    s = c.s
    for side in (-1, 1):
        together = Euler((-lean, 0, 0)).to_matrix() @ Vector((side * 0.018, 0.075, s["thigh"] * 1.02)) - Vector((side * s["sx"], s["sy"], 0))
        l = lap(c, side, -0.05)
        f = (together, (side * 1, -0.5, -0.5))
        c.hand(side, {0: l, 0.08: l, 0.22: f, 0.7: f, 0.84: l})


def sit_talk(c):  # chatting: one hand up and open, nodding
    seat(c, {0: (-0.05, 0, 0), 0.2: (0.0, 0.1, 0.02), 0.5: (-0.02, 0.12, 0.02), 0.75: (-0.05, 0.02, 0)},
         {0: (0.04, 0, 0), 0.12: (-0.02, 0.35, 0.04), 0.2: (0.08, 0.36, 0.04), 0.28: (-0.03, 0.38, 0), 0.4: (0.07, 0.34, -0.04), 0.52: (-0.02, 0.36, 0), 0.62: (0.06, 0.32, 0.03), 0.8: (0.04, 0.05, 0)})
    l = lap(c, 1, -0.05)
    low, open_ = arm_at(1, -0.25, 0.14, 1.3, 0.1), arm_at(1, -0.38, 0.3, 1.45, -0.4)
    c.hand(1, {0: l, 0.08: l, 0.15: low, 0.22: open_, 0.3: low, 0.4: open_, 0.48: low, 0.56: open_, 0.66: l})
    c.hand(-1, {0: lap(c, -1, -0.05)})


# name: (how to make it, samples, samples a second; a gait's speed is its owner's: 0)
CLIPS = {
    "walk": (walk, 32, 0),
    "jog": (jog, 32, 0),
    "shift": (shift, 72, 8),
    "hips": (hips_, 80, 10),
    "folded": (folded, 90, 10),
    "watch": (watch, 80, 10),
    "think": (think, 90, 10),
    "talk": (talk, 90, 12),
    "wave": (wave, 60, 16),
    "sit": (sit, 72, 8),
    "sitForward": (sit_forward, 100, 10),
    "sitTalk": (sit_talk, 90, 12),
}


def number(v):
    t = re.sub(r"\.?0+$", "", f"{v:.4f}")
    return "0" if t in ("-0", "") else re.sub(r"^(-?)0\.", r"\1.", t)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    lines = ["--!strict", "-- GENERATED by tools/anim/people.py (made in Blender). Don't edit by hand.",
             "-- The townspeople's moves, for each body style: a clip's `n` samples, `fps` a second (0: a gait,",
             "-- run by how far they've gone), and each channel's values, or its one value if it never moves.",
             "-- client/PeopleMotion plays them.", "export type Clip = { n: number, fps: number, ch: { any } }", "local M: { [string]: { [string]: Clip } } = {}"]
    for style, s in STYLES.items():
        rig = build_rig(style, s)
        lines.append(f"M.{style} = {{}}")
        for name, (make, frames, fps) in CLIPS.items():
            c = Clip(rig, style, name, frames, fps)
            make(c)
            rows = c.bake()
            lines.append(f"M.{style}.{name} = {{ n = {frames}, fps = {fps}, ch = {{")
            for i, _ in enumerate(CHANNELS):
                col = [r[i] for r in rows]
                if max(col) - min(col) < 0.0008:
                    lines.append(f"\t{number(sum(col) / len(col))},")
                else:
                    lines.append("\t{" + ",".join(number(v) for v in col) + "},")
            lines.append("} }")
            wild = [f"{CHANNELS[i]} {min(r[i] for r in rows):.2f}..{max(r[i] for r in rows):.2f}" for i in range(len(CHANNELS)) if i > 7]
            jump = max((abs(rows[(k + 1) % frames][i] - rows[k][i]), CHANNELS[i], k) for k in range(frames) for i in range(len(CHANNELS)))
            print(f"{style}.{name}: biggest step {jump[0]:.2f} ({jump[1]} at {jump[2]}), off by foot {c.miss['foot']:.4f} hand {c.miss['hand']:.4f}", *(wild if os.environ.get("RANGES") else []))
    lines += ["return M", ""]
    with open(OUT, "w") as f:
        f.write("\n".join(lines))
    print("wrote", OUT, f"{os.path.getsize(OUT) / 1024:.0f} KB")
    if os.environ.get("BLEND"):
        bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(os.environ["BLEND"]))


if __name__ == "__main__":
    main()
