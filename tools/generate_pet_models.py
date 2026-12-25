#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Pawmi 程序化 3D 宠物模型生成器。

一次性生成（无需美术 GLB 到位即可替换海报）：
- flutter-app/assets/models/{species}.glb        8 个物种（内嵌签名饰品、18~25 个部件节点）
- flutter-app/assets/models/accessories/{code}.glb 24 个可穿戴/道具饰品模型
- flutter-app/assets/pets/{species}.jpg          8 张统一风格平面海报（兜底/选种圆头像）

每个物种 GLB 含与 PetAnim 枚举同名的动画剪辑：
idle_breath / idle_tail / interact_nuzzle / interact_wag / interact_tilt /
interact_roll / sleep / happy_jump / gift_present / eat_cake /
wave_hello / happy_dance / play_pounce / stretch

运行：python3 tools/generate_pet_models.py
"""
import json
import math
import os
import struct

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS_DIR = os.path.join(HERE, "..", "flutter-app", "assets", "models")
PETS_DIR = os.path.join(HERE, "..", "flutter-app", "assets", "pets")


# ----------------------------------------------------------------- 工具函数
def _lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def COL(hexstr):
    h = hexstr.lstrip("#")
    r, g, b = (int(h[i : i + 2], 16) / 255 for i in (0, 2, 4))
    return [_lin(r), _lin(g), _lin(b), 1.0]


def qmul(a, b):
    ax, ay, az, aw = a
    bx, by, bz, bw = b
    return [
        aw * bx + ax * bw + ay * bz - az * by,
        aw * by - ax * bz + ay * bw + az * bx,
        aw * bz + ax * by - ay * bx + az * bw,
        aw * bw - ax * bx - ay * by - az * bz,
    ]


def quat_axis(axis, ang):
    s = math.sin(ang / 2)
    return [axis[0] * s, axis[1] * s, axis[2] * s, math.cos(ang / 2)]


def quat_euler(x, y, z):
    """欧拉角（弧度）→ 四元数，R = Rz * Ry * Rx。"""
    qx = quat_axis((1, 0, 0), x)
    qy = quat_axis((0, 1, 0), y)
    qz = quat_axis((0, 0, 1), z)
    return qmul(qz, qmul(qy, qx))


# ----------------------------------------------------------------- 几何体
def geo_sphere(seg=20, rings=14):
    pos, nor, idx = [], [], []
    for j in range(rings + 1):
        phi = math.pi * j / rings
        y, r = math.cos(phi), math.sin(phi)
        for i in range(seg + 1):
            th = 2 * math.pi * i / seg
            x, z = r * math.sin(th), r * math.cos(th)
            pos += [x, y, z]
            nor += [x, y, z]
    for j in range(rings):
        for i in range(seg):
            a = j * (seg + 1) + i
            b = a + seg + 1
            idx += [a, b, a + 1, b, b + 1, a + 1]
    return pos, nor, idx


def geo_cone(seg=18):
    """圆锥：尖朝上 +Y，底面半径 1、高 1（y∈[-0.5, 0.5]）。"""
    pos, nor, idx = [], [], []
    s = 0.7071
    for i in range(seg + 1):
        th = 2 * math.pi * i / seg
        x, z = math.cos(th), math.sin(th)
        pos += [0, 0.5, 0]
        nor += [x * s, s, z * s]
        pos += [x, -0.5, z]
        nor += [x * s, s, z * s]
    base_start = len(pos) // 3  # 顶点下标（勿用浮点数个数）
    pos += [0, -0.5, 0]
    nor += [0, -1, 0]
    for i in range(seg + 1):
        th = 2 * math.pi * i / seg
        pos += [math.cos(th), -0.5, math.sin(th)]
        nor += [0, -1, 0]
    for i in range(seg):
        a = 2 * i
        idx += [a, a + 1, a + 2, a + 1, a + 3, a + 2]
        c = base_start
        idx += [c, c + 1 + i + 1, c + 1 + i]
    return pos, nor, idx


def geo_cylinder(seg=20, r_top=1.0, r_bot=1.0):
    pos, nor, idx = [], [], []
    for i in range(seg + 1):
        th = 2 * math.pi * i / seg
        x, z = math.cos(th), math.sin(th)
        pos += [x * r_top, 0.5, z * r_top]
        nor += [x, 0, z]
        pos += [x * r_bot, -0.5, z * r_bot]
        nor += [x, 0, z]
    top_start = len(pos) // 3  # 顶点下标（勿用浮点数个数）
    pos += [0, 0.5, 0]
    nor += [0, 1, 0]
    for i in range(seg + 1):
        th = 2 * math.pi * i / seg
        pos += [math.cos(th) * r_top, 0.5, math.sin(th) * r_top]
        nor += [0, 1, 0]
    bot_start = len(pos) // 3
    pos += [0, -0.5, 0]
    nor += [0, -1, 0]
    for i in range(seg + 1):
        th = 2 * math.pi * i / seg
        pos += [math.cos(th) * r_bot, -0.5, math.sin(th) * r_bot]
        nor += [0, -1, 0]
    for i in range(seg):
        a = 2 * i
        idx += [a, a + 1, a + 2, a + 1, a + 3, a + 2]
        idx += [top_start, top_start + 1 + i, top_start + 1 + i + 1]
        idx += [bot_start, bot_start + 1 + i + 1, bot_start + 1 + i]
    return pos, nor, idx


def geo_torus(ring=1.0, tube=0.28, seg=28, tseg=12):
    """圆环躺 XZ 平面（轴心 Y，项圈默认朝向）。"""
    pos, nor, idx = [], [], []
    for j in range(tseg + 1):
        v = 2 * math.pi * j / tseg
        for i in range(seg + 1):
            u = 2 * math.pi * i / seg
            cu, su = math.cos(u), math.sin(u)
            cv, sv = math.cos(v), math.sin(v)
            px = (ring + tube * cv) * cu
            py = tube * sv
            pz = (ring + tube * cv) * su
            pos += [px, py, pz]
            nor += [cv * cu, sv, cv * su]
    for j in range(tseg):
        for i in range(seg):
            a = j * (seg + 1) + i
            b = a + seg + 1
            idx += [a, b, a + 1, b, b + 1, a + 1]
    return pos, nor, idx


def geo_box():
    faces = [
        ((1, 0, 0), [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)]),
        ((-1, 0, 0), [(-1, -1, 1), (-1, 1, 1), (-1, 1, -1), (-1, -1, -1)]),
        ((0, 1, 0), [(-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)]),
        ((0, -1, 0), [(-1, -1, 1), (-1, -1, -1), (1, -1, -1), (1, -1, 1)]),
        ((0, 0, 1), [(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)]),
        ((0, 0, -1), [(1, -1, -1), (-1, -1, -1), (-1, 1, -1), (1, 1, -1)]),
    ]
    pos, nor, idx = [], [], []
    for n, quad in faces:
        base = len(pos) // 3
        for v in quad:
            pos += [v[0] * 0.5, v[1] * 0.5, v[2] * 0.5]
            nor += list(n)
        idx += [base, base + 1, base + 2, base, base + 2, base + 3]
    return pos, nor, idx


def geo_star(points=5, r_out=1.0, r_in=0.48, depth=0.35):
    outline = []
    for i in range(points * 2):
        r = r_out if i % 2 == 0 else r_in
        a = math.pi / 2 + i * math.pi / points
        outline.append((r * math.cos(a), r * math.sin(a)))
    pos, nor, idx = [], [], []
    n = len(outline)
    for zz, nz in ((-depth / 2, -1), (depth / 2, 1)):
        c = len(pos) // 3
        pos += [0, 0, zz]
        nor += [0, 0, nz]
        ring = len(pos) // 3
        for (x, y) in outline:
            pos += [x, y, zz]
            nor += [0, 0, nz]
        for i in range(n):
            i2 = (i + 1) % n
            if nz > 0:
                idx += [c, ring + i, ring + i2]
            else:
                idx += [c, ring + i2, ring + i]
    front = 0
    back = (n + 1) * 1
    for i in range(n):
        i2 = (i + 1) % n
        f0, f1 = front + 1 + i, front + 1 + i2
        b0, b1 = back + 1 + i, back + 1 + i2
        idx += [f0, b0, f1, f1, b0, b1]
    return pos, nor, idx


GEOS = {
    "sphere": geo_sphere(),
    "cone": geo_cone(),
    "cyl": geo_cylinder(),
    "cyl_taper": geo_cylinder(r_top=0.45, r_bot=1.0),
    "cyl_taper_up": geo_cylinder(r_top=1.0, r_bot=0.55),
    "torus": geo_torus(),
    "torus_thin": geo_torus(tube=0.14),
    "box": geo_box(),
    "star": geo_star(),
}


# ----------------------------------------------------------------- GLB 构建器
class Builder:
    def __init__(self):
        self.nodes = []
        self.meshes = []
        self.materials = []
        self.accessors = []
        self.buffer_views = []
        self.buf = bytearray()
        self.animations = []
        self._mat_cache = {}
        self._mesh_cache = {}
        self._geo_acc = {}
        self.named = {}

    # ---- 二进制/访问器 ----
    def _add_data(self, data, comp, count, typ, minmax=None):
        pad = (-len(self.buf)) % 4
        if pad:
            self.buf += b"\x00" * pad
        off = len(self.buf)
        self.buf += data
        self.buffer_views.append({"buffer": 0, "byteOffset": off, "byteLength": len(data)})
        acc = {
            "bufferView": len(self.buffer_views) - 1,
            "componentType": comp,
            "count": count,
            "type": typ,
        }
        if minmax:
            acc["min"], acc["max"] = minmax
        self.accessors.append(acc)
        return len(self.accessors) - 1

    def _geo_accessors(self, geo):
        if geo in self._geo_acc:
            return self._geo_acc[geo]
        pos, nor, idx = GEOS[geo]
        mins = [min(pos[i::3]) for i in range(3)]
        maxs = [max(pos[i::3]) for i in range(3)]
        pa = self._add_data(struct.pack("<%df" % len(pos), *pos), 5126, len(pos) // 3, "VEC3", (mins, maxs))
        na = self._add_data(struct.pack("<%df" % len(nor), *nor), 5126, len(nor) // 3, "VEC3")
        ia = self._add_data(struct.pack("<%dI" % len(idx), *idx), 5125, len(idx), "SCALAR")
        self._geo_acc[geo] = (pa, na, ia)
        return pa, na, ia

    # ---- 材质/网格/节点 ----
    def material(self, hexcol, rough=0.55, emissive=None, alpha=1.0):
        key = (hexcol, rough, emissive, alpha)
        if key in self._mat_cache:
            return self._mat_cache[key]
        col = COL(hexcol)
        if alpha < 1.0:
            col[3] = alpha
        m = {
            "name": hexcol,
            "pbrMetallicRoughness": {
                "baseColorFactor": col,
                "roughness": rough,
                "metallic": 0.0,
            },
            "doubleSided": True,
        }
        if alpha < 1.0:
            m["alphaMode"] = "BLEND"
        if emissive:
            m["emissiveFactor"] = COL(emissive)[:3]
        self.materials.append(m)
        idx = len(self.materials) - 1
        self._mat_cache[key] = idx
        return idx

    def mesh(self, geo, mat_idx):
        key = (geo, mat_idx)
        if key in self._mesh_cache:
            return self._mesh_cache[key]
        pa, na, ia = self._geo_accessors(geo)
        self.meshes.append(
            {"primitives": [{"attributes": {"POSITION": pa, "NORMAL": na}, "indices": ia, "material": mat_idx}]}
        )
        idx = len(self.meshes) - 1
        self._mesh_cache[key] = idx
        return idx

    def node(self, name=None, mesh=None, t=None, e=None, s=None, children=None):
        nd = {}
        if name:
            nd["name"] = name
        if mesh is not None:
            nd["mesh"] = mesh
        if t is not None and any(abs(v) > 1e-9 for v in t):
            nd["translation"] = [float(v) for v in t]
        if e is not None and any(abs(v) > 1e-9 for v in e):
            nd["rotation"] = quat_euler(*e)
        if s is not None and tuple(s) != (1, 1, 1):
            nd["scale"] = [float(v) for v in s]
        if children:
            nd["children"] = children
        self.nodes.append(nd)
        idx = len(self.nodes) - 1
        if name:
            self.named[name] = idx
        return idx

    def part(self, siblings, geo, color, t=(0, 0, 0), e=None, s=(1, 1, 1), name=None, rough=0.55, emissive=None, alpha=1.0):
        mi = self.material(color, rough, emissive, alpha)
        mesh_idx = self.mesh(geo, mi)
        idx = self.node(name=name, mesh=mesh_idx, t=t, e=e, s=s)
        if siblings is not None:
            siblings.append(idx)
        return idx

    # ---- 动画 ----
    def animation(self, name, tracks):
        samplers, channels = [], []
        for node_idx, path, times, vals, typ in tracks:
            ta = self._add_data(
                struct.pack("<%df" % len(times), *times), 5126, len(times), "SCALAR",
                ([min(times)], [max(times)]),
            )
            ncomp = 4 if typ == "VEC4" else 3
            va = self._add_data(struct.pack("<%df" % len(vals), *vals), 5126, len(vals) // ncomp, typ)
            samplers.append({"input": ta, "interpolation": "LINEAR", "output": va})
            channels.append({"sampler": len(samplers) - 1, "target": {"node": node_idx, "path": path}})
        self.animations.append({"name": name, "samplers": samplers, "channels": channels})

    def save(self, path):
        gltf = {
            "asset": {"version": "2.0", "generator": "Pawmi procedural pet generator"},
            "scene": 0,
            "scenes": [{"nodes": [self.root]}],
            "nodes": self.nodes,
            "meshes": self.meshes,
            "materials": self.materials,
            "accessors": self.accessors,
            "bufferViews": self.buffer_views,
            "buffers": [{"byteLength": len(self.buf)}],
        }
        if self.animations:
            gltf["animations"] = self.animations
        js = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
        js += b" " * ((-len(js)) % 4)
        binb = bytes(self.buf) + b"\x00" * ((-len(self.buf)) % 4)
        total = 12 + 8 + len(js) + 8 + len(binb)
        with open(path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total))
            f.write(struct.pack("<II", len(js), 0x4E4F534A))
            f.write(js)
            f.write(struct.pack("<II", len(binb), 0x004E4942))
            f.write(binb)
        return os.path.getsize(path)


def sampled(duration, fn, steps=25):
    times = [duration * i / (steps - 1) for i in range(steps)]
    vals = [fn(t) for t in times]
    return times, vals


def flat(vals):
    return [float(x) for v in vals for x in (v if isinstance(v, (list, tuple)) else (v,))]


# ----------------------------------------------------------------- 宠物配置
# palette: body/belly/muzzle/ear/earInner/nose/tail；ear: point/flop/long/round/none/gill；tail: long/short/ball/nub/big/fin/none
SPECIES = {
    "cat": dict(
        body="#F6A85C", belly="#FFE8CE", muzzle="#FFE8CE", earI="#FFB3C1", nose="#E2607E",
        ear="point", tail="long", tailC="#F6A85C", tailTip="#FFE8CE", sig="bow",
        bodyS=(0.34, 0.30, 0.30), bellyS=(0.24, 0.22, 0.10),
    ),
    "dog": dict(
        body="#E9B47F", belly="#FFF1DE", muzzle="#FFF1DE", earI="#B07B4F", nose="#5B3A29",
        ear="flop", tail="short", tailC="#E9B47F", tailTip=None, sig="collar_bell",
        bodyS=(0.34, 0.30, 0.31), bellyS=(0.24, 0.22, 0.10), snout=1.25,
    ),
    "rabbit": dict(
        body="#F4F1EC", belly="#FFFFFF", muzzle="#FFFFFF", earI="#FFC2D1", nose="#F08CA8",
        ear="long", tail="ball", tailC="#FFFFFF", tailTip=None, sig="flower",
        bodyS=(0.32, 0.30, 0.29), bellyS=(0.23, 0.22, 0.10), teeth=True, whiskers=True,
    ),
    "hamster": dict(
        body="#EFC39A", belly="#FFF3E0", muzzle="#FFF3E0", earI="#FFC9B0", nose="#7A4A2B",
        ear="round", tail="nub", tailC="#EFC39A", tailTip=None, sig="seed",
        bodyS=(0.33, 0.29, 0.30), bellyS=(0.24, 0.21, 0.10), snout=1.3, cheeks=True,
    ),
    "fox": dict(
        body="#F08A4B", belly="#FFF6EC", muzzle="#FFF6EC", earI="#FFD9B0", nose="#5B3A29",
        ear="point", tail="big", tailC="#F08A4B", tailTip="#FFF6EC", sig="scarf",
        bodyS=(0.33, 0.30, 0.30), bellyS=(0.23, 0.22, 0.10), whiskers=True, chest=True,
    ),
    "penguin": dict(
        body="#46536B", belly="#FFFFFF", muzzle="#FFFFFF", earI=None, nose="#F5A623",
        ear="none", tail="none", tailC="#46536B", tailTip=None, sig="bowtie",
        bodyS=(0.30, 0.36, 0.28), bellyS=(0.21, 0.27, 0.10), beak=True, wings=True,
        feet="#F5A623", facePlate=True,
    ),
    "panda": dict(
        body="#F7F3EC", belly="#FFFFFF", muzzle="#FFFFFF", earI="#3B3B44", nose="#3B3B44",
        ear="panda", tail="nub", tailC="#F7F3EC", tailTip=None, sig="leaf",
        bodyS=(0.35, 0.31, 0.31), bellyS=(0.25, 0.23, 0.10), eyePatches=True,
        armC="#3B3B44", feetC="#3B3B44",
    ),
    "axolotl": dict(
        body="#F6C6D8", belly="#FFE9F2", muzzle="#FFE9F2", earI=None, nose="#D96E9B",
        ear="gill", tail="fin", tailC="#F2A9C6", tailTip=None, sig="starclip",
        bodyS=(0.32, 0.29, 0.29), bellyS=(0.23, 0.21, 0.10),
    ),
}

EYE = "#2B2118"
BLUSH = "#FFB3C1"


def build_tail(b, sig_tail, cfg, depth=0):
    """返回尾巴节点 index（链式嵌套，动画友好）。"""
    names = ["tail1", "tail2", "tail3"]
    specs = {
        "long": ([cfg["tailC"]] * 3, [(0.055, 0.055, 0.17), (0.05, 0.05, 0.15), (0.045, 0.045, 0.13)], [0.45, 0.25, 0.2]),
        "short": ([cfg["tailC"]] * 3, [(0.05, 0.05, 0.10), (0.045, 0.045, 0.09), (0.04, 0.04, 0.08)], [0.85, 0.15, 0.1]),
        "big": ([cfg["tailC"], cfg["tailC"], cfg["tailTip"]], [(0.11, 0.11, 0.20), (0.13, 0.13, 0.20), (0.10, 0.10, 0.17)], [0.35, 0.2, 0.15]),
        "fin": ([cfg["tailC"]] * 3, [(0.02, 0.10, 0.18), (0.018, 0.09, 0.16), (0.016, 0.08, 0.14)], [0.05, 0.05, 0.05]),
        "ball": (["#FFFFFF"], [(0.095, 0.095, 0.095)], [0.1]),
        "nub": ([cfg["tailC"]], [(0.055, 0.055, 0.055)], [0.1]),
        "none": ([cfg["tailC"]], [(0.05, 0.03, 0.05)], [0.0]),
    }
    colors, scales, tilts = specs[sig_tail]
    # 递归构建：从链尾开始
    node_idx = None
    for level in range(len(colors) - 1, -1, -1):
        children = []
        sx, sy, sz = scales[level]
        b.part(children, "sphere", colors[level], t=(0, 0, -sz * 0.52), s=(sx, sy, sz))
        if node_idx is not None:
            children.append(node_idx)
        if level == len(colors) - 1 and sig_tail == "ball":
            pass
        t = (0, 0.02 - level * 0.01, -0.26) if level == 0 else (0, 0, -scales[level - 1][2] * 0.92)
        node_idx = b.node(name=names[level], t=t, e=(tilts[level], 0, 0), children=children)
    # 补齐 tail2/tail3 命名（短尾物种用极小件藏进模型内部，保证动画通道一致）
    for level in (1, 2):
        nm = names[level]
        if nm not in b.named:
            b.part(None, "sphere", cfg["tailC"], t=(0, -10, 0), s=(0.001, 0.001, 0.001), name=nm)
            # 上面的 part 已注册命名节点；把它的位置重置到尾根（动画会覆盖，静止时藏在地下看不见）
            b.nodes[b.named[nm]]["translation"] = [0, -10, 0]
    if "tail1" not in b.named:
        b.part(None, "sphere", cfg["tailC"], t=(0, -10, 0), s=(0.001, 0.001, 0.001), name="tail1")
    return node_idx


def signature_parts(b, head_children, body_children, cfg):
    sig = cfg["sig"]
    if sig == "bow":  # 粉蝴蝶结（猫）
        pink = "#FF7FA5"
        b.part(head_children, "sphere", pink, t=(0.19, 0.23, 0.17), s=(0.035, 0.035, 0.03))
        b.part(head_children, "sphere", pink, t=(0.12, 0.24, 0.17), e=(0, 0, 0.9), s=(0.085, 0.05, 0.03))
        b.part(head_children, "sphere", pink, t=(0.26, 0.24, 0.17), e=(0, 0, -0.9), s=(0.085, 0.05, 0.03))
    elif sig == "collar_bell":  # 红项圈+金铃铛（狗）
        b.part(body_children, "torus_thin", "#E05252", t=(0, 0.10, -0.02), s=(0.30, 0.30, 0.30))
        b.part(body_children, "sphere", "#F5C445", t=(0, 0.05, 0.28), s=(0.05, 0.055, 0.05), rough=0.3)
    elif sig == "flower":  # 雏菊（兔子）
        cx, cy, cz = -0.17, 0.23, 0.12
        for k in range(6):
            a = k * math.pi / 3
            b.part(head_children, "sphere", "#FFFFFF",
                   t=(cx + 0.055 * math.cos(a), cy + 0.055 * math.sin(a), cz),
                   e=(0, 0, a), s=(0.045, 0.025, 0.015))
        b.part(head_children, "sphere", "#FFD23F", t=(cx, cy, cz + 0.01), s=(0.032, 0.032, 0.03))
    elif sig == "seed":  # 瓜子（仓鼠抱在怀里）
        b.part(body_children, "sphere", "#9A6A3D", t=(0, -0.06, 0.30), e=(0.4, 0, 0.2), s=(0.042, 0.068, 0.04))
    elif sig == "scarf":  # 青围巾（狐狸）
        b.part(body_children, "torus_thin", "#3FA9A0", t=(0, 0.10, -0.02), s=(0.30, 0.30, 0.30))
        b.part(body_children, "box", "#3FA9A0", t=(0.13, 0.0, 0.30), e=(0.2, 0, -0.25), s=(0.075, 0.16, 0.025))
    elif sig == "bowtie":  # 红领结（企鹅）
        red = "#E05252"
        b.part(body_children, "cone", red, t=(-0.065, 0.06, 0.30), e=(0, 0, -math.pi / 2), s=(0.05, 0.10, 0.035))
        b.part(body_children, "cone", red, t=(0.065, 0.06, 0.30), e=(0, 0, math.pi / 2), s=(0.05, 0.10, 0.035))
        b.part(body_children, "sphere", "#B83A3A", t=(0, 0.06, 0.31), s=(0.032, 0.032, 0.03))
    elif sig == "leaf":  # 竹叶（熊猫）
        b.part(head_children, "sphere", "#7FB069", t=(0.18, 0.27, 0.05), e=(0.2, 0, -0.7), s=(0.05, 0.11, 0.018))
    elif sig == "starclip":  # 星星发夹（美西螈）
        b.part(head_children, "star", "#FFD23F", t=(0.16, 0.23, 0.11), e=(0.3, 0.2, 0.3), s=(0.06, 0.06, 0.06), rough=0.35, emissive="#8A6D1F")


def build_pet(code, cfg):
    b = Builder()
    _bs = cfg["bodyS"]
    body_s = (_bs[0] * 1.15, _bs[1] * 0.9, _bs[2])  # 海报对齐：身体更宽更扁
    body_y = 0.36 if code == "penguin" else 0.32
    body_children = []

    # 脚
    feet_c = cfg.get("feetC", cfg.get("feet", cfg["body"]))
    for side in (-1, 1):
        b.part(body_children, "sphere", feet_c, t=(0.21 * side, -body_y + 0.05, 0.09), s=(0.11, 0.05, 0.14))
    # 身体与肚皮
    b.part(body_children, "sphere", cfg["body"], t=(0, 0, 0), s=body_s)
    belly_z = body_s[2] * 0.66
    _bl = cfg["bellyS"]
    b.part(body_children, "sphere", cfg["belly"], t=(0, -0.07, belly_z), s=(_bl[0] * 1.12, _bl[1] * 1.15, _bl[2] * 1.2))
    if cfg.get("chest"):  # 狐狸白色胸毛
        b.part(body_children, "sphere", cfg["belly"], t=(0, 0.15, 0.18), s=(0.19, 0.18, 0.12))

    # 手臂（动画节点：gift/eat 会抬起）
    arm_c = cfg.get("armC", cfg["body"])
    arm_bases = {}
    for side, nm in ((-1, "armL"), (1, "armR")):
        achildren = []
        if cfg.get("wings"):
            b.part(achildren, "sphere", cfg["body"], t=(0, -0.10, 0), s=(0.055, 0.22, 0.12))
            base_e = (0, 0, side * -0.35) if side < 0 else (0, 0, side * -0.35)
            base_e = (0, 0, -0.35) if side < 0 else (0, 0, 0.35)
        else:
            b.part(achildren, "sphere", arm_c, t=(0, -0.10, 0.03), s=(0.085, 0.14, 0.085))
            base_e = (0, 0, -0.18) if side < 0 else (0, 0, 0.18)
        arm_bases[nm] = base_e
        idx = b.node(name=nm, t=(0.34 * side, 0.10, 0.05), e=base_e, children=achildren)
        body_children.append(idx)

    # 头
    head_children = []
    head_s = (0.33, 0.30, 0.28)  # 海报大头比例
    b.part(head_children, "sphere", cfg["body"], t=(0, 0, 0), s=head_s)
    if cfg.get("facePlate"):  # 企鹅白脸盘
        b.part(head_children, "sphere", "#FFFFFF", t=(0, -0.03, 0.16), s=(0.245, 0.23, 0.15))
    snout = cfg.get("snout", 1.0)
    b.part(head_children, "sphere", cfg["muzzle"], t=(0, -0.085, 0.215), s=(0.155 * snout, 0.095, 0.07))
    # 眼睛 + 高光
    for side in (-1, 1):
        ez = 0.252 if cfg.get("eyePatches") else (0.262 if cfg.get("facePlate") else 0.245)
        if cfg.get("eyePatches"):
            b.part(head_children, "sphere", "#3B3B44", t=(0.12 * side, 0.02, 0.24), e=(0, 0, side * -0.35), s=(0.07, 0.09, 0.032))
        b.part(head_children, "sphere", EYE, t=(0.115 * side, 0.025, ez), s=(0.048, 0.068, 0.028), rough=0.25)
        b.part(head_children, "sphere", "#FFFFFF", t=(0.115 * side - 0.016, 0.058, ez + 0.024), s=(0.018, 0.018, 0.012), rough=0.2)
        # 腮红（海报宽椭圆）
        _bz = 0.225 if cfg.get("facePlate") else 0.19
        b.part(head_children, "sphere", BLUSH, t=(0.205 * side, -0.075, _bz), e=(0, side * 0.55, 0), s=(0.065, 0.038, 0.016))
    # 鼻子
    if cfg.get("beak"):
        b.part(head_children, "cone", cfg["nose"], t=(0, -0.045, 0.30), e=(0.25, 0, math.pi), s=(0.062, 0.095, 0.038))  # 海报款扁三角喙（尖朝下）
    else:
        b.part(head_children, "sphere", cfg["nose"], t=(0, -0.045, 0.278), s=(0.042, 0.027, 0.022), rough=0.35)
    # 嘴（海报 ω 双弧：两枚小环半嵌嘴部椭圆；企鹅单环小弧）
    if cfg.get("beak"):
        b.part(head_children, "torus", "#7A4A3A", t=(0, -0.125, 0.29), e=(math.pi / 2 - 0.35, 0, 0), s=(0.024, 0.02, 0.024))
    else:
        for _sx in (-1, 1):
            b.part(head_children, "torus", "#7A4A3A", t=(0.026 * _sx, -0.125, 0.258), e=(math.pi / 2 - 0.35, 0, 0), s=(0.022, 0.018, 0.022))
    if cfg.get("teeth"):
        b.part(head_children, "box", "#FFFFFF", t=(0, -0.15, 0.26), s=(0.04, 0.032, 0.012))
    if cfg.get("cheeks"):  # 仓鼠腮帮子
        for side in (-1, 1):
            b.part(head_children, "sphere", cfg["belly"], t=(0.20 * side, -0.06, 0.12), s=(0.115, 0.09, 0.09))
    if cfg.get("whiskers"):
        for side in (-1, 1):
            for k, dz in enumerate((-0.12, 0.0, 0.12)):
                b.part(head_children, "cyl", "#FFFFFF",
                       t=(0.26 * side, -0.04 + dz * 0.25, 0.19),
                       e=(0, 0, side * (math.pi / 2 - 0.18) + dz * 0.6),
                       s=(0.006, 0.19, 0.006), rough=0.4)

    # 耳朵（按物种；earL/earR 为动画节点）
    ear_bases = {}
    ear_type = cfg["ear"]
    if ear_type == "point":
        for side, nm in ((-1, "earL"), (1, "earR")):
            ech = []
            tilt = 0.26 if side < 0 else -0.26
            _es = (0.11, 0.27, 0.055) if code == "fox" else (0.10, 0.19, 0.05)
            b.part(ech, "cone", cfg["body"], t=(0, 0.02, 0), s=_es)
            b.part(ech, "cone", cfg["earI"], t=(0, 0.0, 0.032), s=(_es[0] * 0.55, _es[1] * 0.62, 0.018))
            idx = b.node(name=nm, t=(0.18 * side, 0.22, -0.01), e=(0, 0, tilt), children=ech)
            head_children.append(idx)
            ear_bases[nm] = (0, 0, tilt)
    elif ear_type == "flop":
        for side, nm in ((-1, "earL"), (1, "earR")):
            ech = []
            tilt = -0.30 if side < 0 else 0.30
            b.part(ech, "sphere", cfg["earI"], t=(0, -0.11, 0), s=(0.09, 0.24, 0.05))
            idx = b.node(name=nm, t=(0.28 * side, 0.10, 0), e=(0, 0, tilt), children=ech)
            head_children.append(idx)
            ear_bases[nm] = (0, 0, tilt)
    elif ear_type == "long":
        for side, nm in ((-1, "earL"), (1, "earR")):
            ech = []
            tilt = (0.14 if side < 0 else -0.05)
            b.part(ech, "sphere", cfg["body"], t=(0, 0.17, 0), s=(0.058, 0.33, 0.034))
            b.part(ech, "sphere", cfg["earI"], t=(0, 0.16, 0.027), s=(0.034, 0.24, 0.015))
            idx = b.node(name=nm, t=(0.13 * side, 0.22, -0.01), e=(0, 0, tilt), children=ech)
            head_children.append(idx)
            ear_bases[nm] = (0, 0, tilt)
    elif ear_type == "round":
        for side in (-1, 1):
            b.part(head_children, "sphere", cfg["body"], t=(0.215 * side, 0.215, -0.02), s=(0.088, 0.088, 0.045))
            b.part(head_children, "sphere", cfg["earI"], t=(0.215 * side, 0.215, 0.018), s=(0.05, 0.05, 0.022))
    elif ear_type == "panda":
        for side in (-1, 1):
            b.part(head_children, "sphere", "#3B3B44", t=(0.22 * side, 0.21, -0.02), s=(0.105, 0.105, 0.055))
            b.part(head_children, "sphere", "#5A5A66", t=(0.22 * side, 0.21, 0.025), s=(0.055, 0.055, 0.022))
    elif ear_type == "gill":
        for side in (-1, 1):
            for k in range(3):
                b.part(head_children, "sphere", "#EE7FAE",
                       t=(0.31 * side, 0.07 - k * 0.075, -0.03),
                       e=(0, 0, side * (-0.45 - k * 0.32)), s=(0.165, 0.045, 0.045))

    signature_parts(b, head_children, body_children, cfg)

    head_t = (0, 0.30, 0.01)
    head_idx = b.node(name="head", t=head_t, children=head_children)
    body_children.append(head_idx)

    tail_idx = build_tail(b, cfg["tail"], cfg)
    body_children.append(tail_idx)

    body_idx = b.node(name="body", t=(0, body_y, 0), children=body_children)
    root_idx = b.node(name="root", children=[body_idx])
    b.root = root_idx

    build_clips(b, code, cfg, head_t, arm_bases, ear_bases, body_y)
    return b


def _track_rot(b, clip_tracks, node_name, times, eulers):
    vals = []
    for e in eulers:
        vals += quat_euler(*e)
    clip_tracks.append((b.named[node_name], "rotation", times, vals, "VEC4"))


def _track_trs(b, clip_tracks, node_name, path, times, vecs):
    clip_tracks.append((b.named[node_name], path, times, flat(vecs), "VEC3"))


def build_clips(b, code, cfg, head_t, arm_bases, ear_bases, body_y):
    hx, hy, hz = head_t
    # 尾巴基础倾角（与 build_tail 的 tilts 对应；按物种近似取首节倾角即可，动画里叠加摆动）
    tail_base = {"long": 0.45, "short": 0.85, "big": 0.35, "fin": 0.05, "ball": 0.1, "nub": 0.1, "none": 0.0}[cfg["tail"]]

    def clips():
        # idle_breath：呼吸（身体缩放+头部微浮+尾巴轻摆）
        tr = []
        t, v = sampled(3.0, lambda t: (1, 1 + 0.045 * math.sin(2 * math.pi * t / 3), 1 + 0.015 * math.sin(2 * math.pi * t / 3)), 25)
        _track_trs(b, tr, "body", "scale", t, v)
        t, v = sampled(3.0, lambda t: (hx, hy + 0.02 * math.sin(2 * math.pi * t / 3), hz), 25)
        _track_trs(b, tr, "head", "translation", t, v)
        t, v = sampled(3.0, lambda t: (tail_base + 0.10 * math.sin(2 * math.pi * t / 3), 0.09 * math.sin(2 * math.pi * t / 3), 0), 25)
        _track_rot(b, tr, "tail1", t, v)
        b.animation("idle_breath", tr)

        # idle_tail：摇尾巴待机
        tr = []
        for nm, ph, amp in (("tail1", 0.0, 0.22), ("tail2", 0.6, 0.3), ("tail3", 1.2, 0.38)):
            if nm in b.named:
                t, v = sampled(2.0, lambda t, ph=ph, amp=amp: (tail_base, amp * math.sin(2 * math.pi * 2 * t / 2.0 + ph), 0), 33)
                _track_rot(b, tr, nm, t, v)
        b.animation("idle_tail", tr)

        # interact_nuzzle：蹭蹭（歪头前倾+耳朵小抖）
        tr = []
        D = 1.4
        t, v = sampled(D, lambda t: (0.28 * math.sin(math.pi * t / D), 0, 0.30 * math.sin(math.pi * t / D)), 25)
        _track_rot(b, tr, "head", t, v)
        t, v = sampled(D, lambda t: (hx, hy - 0.02 * math.sin(math.pi * t / D), hz + 0.06 * math.sin(math.pi * t / D)), 25)
        _track_trs(b, tr, "head", "translation", t, v)
        for nm, base in ear_bases.items():
            t, v = sampled(D, lambda t, base=base: (base[0], base[1], base[2] + 0.22 * math.sin(4 * math.pi * t / D) * (1 - t / D * 0.5)), 25)
            _track_rot(b, tr, nm, t, v)
        b.animation("interact_nuzzle", tr)

        # interact_wag：快速摇尾+身体轻摆
        tr = []
        for nm, ph, amp in (("tail1", 0.0, 0.4), ("tail2", 0.7, 0.55), ("tail3", 1.4, 0.7)):
            if nm in b.named:
                t, v = sampled(1.2, lambda t, ph=ph, amp=amp: (tail_base, amp * math.sin(2 * math.pi * 4 * t / 1.2 + ph), 0), 33)
                _track_rot(b, tr, nm, t, v)
        t, v = sampled(1.2, lambda t: (0, 0.10 * math.sin(2 * math.pi * 4 * t / 1.2), 0), 33)
        _track_rot(b, tr, "body", t, v)
        b.animation("interact_wag", tr)

        # interact_tilt：好奇歪头（左右各一次）
        tr = []
        t, v = sampled(1.8, lambda t: (-0.08 * math.sin(2 * math.pi * t / 1.8), 0, 0.30 * math.sin(2 * math.pi * t / 1.8)), 29)
        _track_rot(b, tr, "head", t, v)
        b.animation("interact_tilt", tr)

        # interact_roll：打滚
        tr = []
        D = 1.5

        def roll(t):
            u = t / D
            e = u * u * (3 - 2 * u)
            return (0, 0, 2 * math.pi * e)

        t, v = sampled(D, roll, 33)
        _track_rot(b, tr, "root", t, v)
        t, v = sampled(D, lambda t: (0, 0.07 * math.sin(math.pi * t / D), 0), 33)
        _track_trs(b, tr, "root", "translation", t, v)
        b.animation("interact_roll", tr)

        # sleep：趴下睡觉（慢呼吸+垂头）
        tr = []
        D = 4.0
        t, v = sampled(D, lambda t: (1, 0.93 + 0.015 * math.sin(2 * math.pi * t / D), 0.97), 25)
        _track_trs(b, tr, "body", "scale", t, v)
        t, v = sampled(D, lambda t: (0, body_y - 0.035, 0), 5)
        _track_trs(b, tr, "body", "translation", t, v)
        t, v = sampled(D, lambda t: (0.34 + 0.03 * math.sin(2 * math.pi * t / D), 0, 0.12), 25)
        _track_rot(b, tr, "head", t, v)
        b.animation("sleep", tr)

        # happy_jump：双跳
        tr = []
        D = 1.0
        t, v = sampled(D, lambda t: (0, 0.16 * abs(math.sin(2 * math.pi * t / D)), 0), 29)
        _track_trs(b, tr, "root", "translation", t, v)
        for nm, base in ear_bases.items():
            t, v = sampled(D, lambda t, base=base: (base[0] - 0.25 * abs(math.sin(2 * math.pi * t / D)), base[1], base[2]), 29)
            _track_rot(b, tr, nm, t, v)
        b.animation("happy_jump", tr)

        # gift_present：举起小手送上礼物
        tr = []
        D = 2.2
        for nm, base in arm_bases.items():
            t, v = sampled(D, lambda t, base=base: (-2.1 * math.sin(math.pi * t / D), base[1], base[2]), 29)
            _track_rot(b, tr, nm, t, v)
        t, v = sampled(D, lambda t: (0.16 * math.sin(math.pi * t / D), 0, 0.08 * math.sin(2 * math.pi * t / D)), 29)
        _track_rot(b, tr, "head", t, v)
        b.animation("gift_present", tr)

        # eat_cake：开心吃蛋糕（三口）
        tr = []
        D = 2.4
        t, v = sampled(D, lambda t: (0.38 * max(0.0, math.sin(2 * math.pi * 3 * t / D)), 0, 0), 37)
        _track_rot(b, tr, "head", t, v)
        for nm, base in arm_bases.items():
            t, v = sampled(D, lambda t, base=base: (-1.05 + 0.28 * math.sin(2 * math.pi * 3 * t / D), base[1], base[2]), 37)
            _track_rot(b, tr, nm, t, v)
        b.animation("eat_cake", tr)

        # wave_hello：挥手打招呼（右臂抬起摆动 + 歪头）
        tr = []
        D = 2.0
        base_r = arm_bases.get("armR", (0, 0, 0.18))
        t, v = sampled(D, lambda t: (-1.9 * math.sin(math.pi * t / D), base_r[1], base_r[2] + 0.5 * math.sin(6 * math.pi * t / D) * math.sin(math.pi * t / D)), 33)
        _track_rot(b, tr, "armR", t, v)
        t, v = sampled(D, lambda t: (0.05 * math.sin(math.pi * t / D), 0, 0.22 * math.sin(math.pi * t / D)), 33)
        _track_rot(b, tr, "head", t, v)
        b.animation("wave_hello", tr)

        # happy_dance：开心跳舞（弹跳 + 身体摇摆 + 双臂交替摆动 + 歪头点拍）
        tr = []
        D = 2.8
        t, v = sampled(D, lambda t: (0, 0.09 * abs(math.sin(math.pi * 4 * t / D)), 0), 41)
        _track_trs(b, tr, "root", "translation", t, v)
        t, v = sampled(D, lambda t: (0, 0.35 * math.sin(2 * math.pi * 2 * t / D), 0.12 * math.sin(2 * math.pi * 4 * t / D)), 41)
        _track_rot(b, tr, "body", t, v)
        for nm, base in arm_bases.items():
            ph = 0.0 if nm == "armL" else math.pi
            sgn = -1 if nm == "armL" else 1
            t, v = sampled(D, lambda t, base=base, ph=ph, sgn=sgn: (-0.9 + 0.5 * math.sin(2 * math.pi * 4 * t / D + ph), base[1], base[2] + sgn * 0.35 * math.sin(2 * math.pi * 2 * t / D)), 41)
            _track_rot(b, tr, nm, t, v)
        t, v = sampled(D, lambda t: (0, 0, 0.18 * math.sin(2 * math.pi * 4 * t / D)), 41)
        _track_rot(b, tr, "head", t, v)
        b.animation("happy_dance", tr)

        # play_pounce：扑玩球（蹲伏蓄力 → 腾空前扑 → 落地，最后轻轻回正）
        tr = []
        D = 1.4

        def ph_y(t):
            u = t / D
            if u < 0.3:
                return -0.04 * (u / 0.3)
            if u < 0.65:
                return -0.04 + 0.30 * math.sin(math.pi * (u - 0.3) / 0.35)
            return 0.26 * (1 - (u - 0.65) / 0.35)

        def ph_z(t):
            u = t / D
            if u < 0.3:
                return 0.0
            if u < 0.8:
                return 0.38 * min(1.0, (u - 0.3) / 0.35)
            return 0.38 * (1 - (u - 0.8) / 0.2)

        def ph_pitch(t):
            u = t / D
            if u < 0.3:
                return 0.25 * (u / 0.3)
            if u < 0.65:
                return 0.25 - 0.85 * ((u - 0.3) / 0.35)
            return -0.6 * (1 - (u - 0.65) / 0.35)

        t, v = sampled(D, lambda t: (0, ph_y(t), ph_z(t)), 33)
        _track_trs(b, tr, "root", "translation", t, v)
        t, v = sampled(D, lambda t: (ph_pitch(t), 0, 0), 33)
        _track_rot(b, tr, "body", t, v)
        for nm, base in ear_bases.items():
            t, v = sampled(D, lambda t, base=base: (base[0] - 0.45 * max(0.0, math.sin(math.pi * min(1.0, max(0.0, (t / D - 0.25) / 0.5)))), base[1], base[2]), 33)
            _track_rot(b, tr, nm, t, v)
        b.animation("play_pounce", tr)

        # stretch：伸懒腰（身体前倾 + 头低 + 双臂前伸 + 尾巴上翘）
        tr = []
        D = 2.2
        t, v = sampled(D, lambda t: (0.5 * math.sin(math.pi * t / D), 0, 0), 29)
        _track_rot(b, tr, "body", t, v)
        t, v = sampled(D, lambda t: (0.3 * math.sin(math.pi * t / D), 0, 0), 29)
        _track_rot(b, tr, "head", t, v)
        for nm, base in arm_bases.items():
            t, v = sampled(D, lambda t, base=base: (base[0] - 0.8 * math.sin(math.pi * t / D), base[1], base[2]), 29)
            _track_rot(b, tr, nm, t, v)
        t, v = sampled(D, lambda t: (tail_base + 0.35 * math.sin(math.pi * t / D), 0, 0), 29)
        _track_rot(b, tr, "tail1", t, v)
        b.animation("stretch", tr)

    clips()


# ----------------------------------------------------------------- 饰品独立模型
# 饰品穿戴缩放：生成时按部位烘焙到根节点（宠物身体半径约 0.34、头半径约 0.30）
ACC_SCALE = {}
for _c in ("bow_pink", "strawberry_clip", "xmas_hat", "bear_ears", "star_clip", "crown"):
    ACC_SCALE[_c] = 1.35   # 头饰
for _c in ("bell_collar", "star_necklace", "bow_tie", "pearl_necklace"):
    ACC_SCALE[_c] = 1.9    # 项圈/领结
for _c in ("sweater_cream", "qipao_red", "sailor", "berry_dress", "star_cape"):
    ACC_SCALE[_c] = 1.8    # 外衣（须盖住身体）
for _c in ("mini_cake", "daisy", "sunflower", "bubble_tea", "fish_cookie",
           "balloon", "bamboo_snack", "carrot", "seed_pouch"):
    ACC_SCALE[_c] = 1.15   # 手持道具


def _acc_root(b, children, code):
    f = ACC_SCALE.get(code, 1.0)
    inner = b.node(children=children)
    b.root = b.node(name="root", s=(f, f, f), children=[inner])
    return b.root


def build_accessory(code):
    b = Builder()
    ch = []
    if code == "bow_pink":
        b.part(ch, "sphere", "#FF7FA5", t=(0, 0, 0), s=(0.05, 0.05, 0.045))
        b.part(ch, "sphere", "#FF7FA5", t=(-0.12, 0.02, 0), e=(0, 0, 0.45), s=(0.14, 0.085, 0.05))
        b.part(ch, "sphere", "#FF7FA5", t=(0.12, 0.02, 0), e=(0, 0, -0.45), s=(0.14, 0.085, 0.05))
        b.part(ch, "box", "#FF7FA5", t=(-0.07, -0.10, 0), e=(0, 0, 0.4), s=(0.06, 0.14, 0.02))
        b.part(ch, "box", "#FF7FA5", t=(0.07, -0.10, 0), e=(0, 0, -0.4), s=(0.06, 0.14, 0.02))
    elif code == "strawberry_clip":
        b.part(ch, "sphere", "#E84B5A", t=(0, -0.02, 0), s=(0.11, 0.13, 0.055))
        for k, a in enumerate((-0.5, 0.0, 0.5)):
            b.part(ch, "cone", "#5FA85F", t=(0.06 * math.sin(a * 2), 0.10, 0), e=(0, 0, -a), s=(0.045, 0.11, 0.03))
        b.part(ch, "cyl", "#5FA85F", t=(0, 0.14, 0), e=(0, 0, 0.3), s=(0.015, 0.07, 0.015))
    elif code == "xmas_hat":
        b.part(ch, "cone", "#D93838", t=(0.02, 0.06, 0), e=(0, 0, -0.35), s=(0.17, 0.32, 0.17))
        b.part(ch, "torus_thin", "#FFFFFF", t=(0, -0.09, 0), s=(0.17, 0.17, 0.17))
        b.part(ch, "sphere", "#FFFFFF", t=(0.13, 0.16, 0), s=(0.055, 0.055, 0.055))
    elif code == "sweater_cream":
        b.part(ch, "sphere", "#F3E5CE", t=(0, 0, 0), s=(0.21, 0.18, 0.18))
        b.part(ch, "torus_thin", "#E8D3AC", t=(0, 0.13, 0), s=(0.13, 0.13, 0.13))
        b.part(ch, "torus_thin", "#E8D3AC", t=(0, -0.14, 0), s=(0.19, 0.19, 0.19))
    elif code == "qipao_red":
        b.part(ch, "cyl_taper", "#C93A4B", t=(0, 0, 0), s=(0.20, 0.36, 0.20))
        b.part(ch, "torus_thin", "#F5C445", t=(0, 0.17, 0), s=(0.10, 0.10, 0.10))
        b.part(ch, "torus_thin", "#F5C445", t=(0, -0.16, 0), s=(0.21, 0.21, 0.21))
        for y in (0.08, 0.0, -0.08):
            b.part(ch, "sphere", "#F5C445", t=(0, y, 0.17), s=(0.018, 0.018, 0.018))
    elif code == "sailor":
        b.part(ch, "cyl_taper", "#FFFFFF", t=(0, 0, 0), s=(0.21, 0.32, 0.21))
        b.part(ch, "cyl", "#3D63DD", t=(0, 0.12, 0), s=(0.20, 0.10, 0.20))
        b.part(ch, "cone", "#E05252", t=(0, 0.02, 0.16), e=(math.pi, 0, 0), s=(0.09, 0.14, 0.04))
    elif code == "berry_dress":
        b.part(ch, "cyl_taper", "#FF8FA3", t=(0, 0, 0), s=(0.22, 0.34, 0.22))
        b.part(ch, "torus_thin", "#FFFFFF", t=(0, 0.155, 0), s=(0.11, 0.11, 0.11))
        b.part(ch, "sphere", "#E84B5A", t=(0, 0.02, 0.17), s=(0.045, 0.055, 0.04))
        b.part(ch, "cone", "#5FA85F", t=(0, 0.075, 0.17), s=(0.035, 0.05, 0.03))
    elif code == "star_cape":
        b.part(ch, "cone", "#6C5CE7", t=(0, 0, 0), s=(0.26, 0.34, 0.13))
        b.part(ch, "star", "#FFD23F", t=(0, 0.10, 0.09), s=(0.05, 0.05, 0.03), rough=0.35)
        b.part(ch, "sphere", "#FFD23F", t=(0.08, -0.02, 0.08), s=(0.022, 0.022, 0.015))
        b.part(ch, "sphere", "#FFD23F", t=(-0.08, -0.06, 0.09), s=(0.018, 0.018, 0.012))
    elif code == "bell_collar":
        b.part(ch, "torus_thin", "#E05252", t=(0, 0.02, 0), s=(0.18, 0.18, 0.18))
        b.part(ch, "sphere", "#F5C445", t=(0, -0.05, 0.17), s=(0.052, 0.058, 0.052), rough=0.3)
    elif code == "star_necklace":
        b.part(ch, "torus_thin", "#F5C445", t=(0, 0.03, 0), e=(0.5, 0, 0), s=(0.16, 0.16, 0.16), rough=0.3)
        b.part(ch, "star", "#FFD23F", t=(0, -0.10, 0.12), e=(0.5, 0, 0), s=(0.07, 0.07, 0.03), rough=0.3)
    elif code == "pearl_necklace":
        for k in range(14):
            a = 2 * math.pi * k / 14
            b.part(ch, "sphere", "#FFFFFF", t=(0.155 * math.cos(a), 0.155 * math.sin(a), 0), s=(0.030, 0.030, 0.030), rough=0.22)
    elif code == "bow_tie":
        b.part(ch, "cone", "#2E3A8C", t=(-0.09, 0, 0), e=(0, 0, -math.pi / 2), s=(0.07, 0.14, 0.045))
        b.part(ch, "cone", "#2E3A8C", t=(0.09, 0, 0), e=(0, 0, math.pi / 2), s=(0.07, 0.14, 0.045))
        b.part(ch, "sphere", "#22306E", t=(0, 0, 0.01), s=(0.04, 0.04, 0.035))
    elif code == "mini_cake":
        b.part(ch, "cyl", "#FFFFFF", t=(0, -0.04, 0), s=(0.15, 0.10, 0.15))
        b.part(ch, "cyl", "#FFB3C1", t=(0, 0.02, 0), s=(0.155, 0.035, 0.155))
        b.part(ch, "sphere", "#E83A4B", t=(0, 0.065, 0), s=(0.038, 0.038, 0.038), rough=0.25)
        b.part(ch, "cyl", "#7FB069", t=(0.05, 0.07, 0), e=(0, 0, -0.4), s=(0.012, 0.05, 0.012))
    elif code == "daisy":
        for fx, fh, tilt in ((-0.08, 0.16, 0.35), (0.0, 0.22, 0.0), (0.08, 0.17, -0.35)):
            b.part(ch, "cyl", "#5FA85F", t=(fx * 0.5, fh / 2 - 0.08, 0), e=(0, 0, tilt), s=(0.014, fh, 0.014))
            cx, cy = fx, fh - 0.08
            for k in range(6):
                a = k * math.pi / 3
                b.part(ch, "sphere", "#FFFFFF", t=(cx + 0.045 * math.cos(a), cy + 0.045 * math.sin(a), 0.01), e=(0, 0, a), s=(0.038, 0.021, 0.012))
            b.part(ch, "sphere", "#FFD23F", t=(cx, cy, 0.02), s=(0.027, 0.027, 0.024))
        b.part(ch, "cone", "#D9C7A0", t=(0, -0.16, 0), e=(math.pi, 0, 0), s=(0.10, 0.20, 0.10))
    elif code == "bear_ears":
        b.part(ch, "torus_thin", "#A9713F", t=(0, -0.02, 0), s=(0.175, 0.175, 0.175))
        for side in (-1, 1):
            b.part(ch, "sphere", "#A9713F", t=(0.13 * side, 0.13, 0), s=(0.058, 0.058, 0.035))
            b.part(ch, "sphere", "#FFC9B0", t=(0.13 * side, 0.13, 0.03), s=(0.032, 0.032, 0.018))
    elif code == "star_clip":
        b.part(ch, "star", "#FFD23F", t=(0, 0.02, 0), e=(0, 0, 0.3), s=(0.10, 0.10, 0.04), rough=0.3)
        b.part(ch, "box", "#C9A227", t=(0, 0.02, -0.03), s=(0.05, 0.16, 0.015), rough=0.3)
    elif code == "sunflower":
        b.part(ch, "cyl", "#5FA85F", t=(0, -0.10, -0.02), e=(0.15, 0, 0.1), s=(0.016, 0.30, 0.016))
        b.part(ch, "sphere", "#5FA85F", t=(0.07, -0.13, 0), e=(0, 0, -0.6), s=(0.06, 0.03, 0.015))
        for k in range(10):
            a = 2 * math.pi * k / 10
            b.part(ch, "sphere", "#FFC93F", t=(0.105 * math.cos(a), 0.12 + 0.105 * math.sin(a), 0), e=(0, 0, a), s=(0.055, 0.028, 0.014))
        b.part(ch, "cyl", "#7A4A2B", t=(0, 0.12, 0.005), e=(math.pi / 2, 0, 0), s=(0.082, 0.03, 0.082))
    elif code == "crown":
        b.part(ch, "cyl_taper_up", "#F5C445", t=(0, 0, 0), s=(0.155, 0.10, 0.155), rough=0.3)
        for k in range(5):
            a = 2 * math.pi * k / 5
            b.part(ch, "cone", "#F5C445", t=(0.135 * math.cos(a), 0.09, 0.135 * math.sin(a)), s=(0.042, 0.10, 0.042), rough=0.3)
            b.part(ch, "sphere", "#F5C445", t=(0.135 * math.cos(a), 0.145, 0.135 * math.sin(a)), s=(0.02, 0.02, 0.02), rough=0.3)
        b.part(ch, "sphere", "#E83A4B", t=(0, 0.01, 0.145), s=(0.026, 0.026, 0.02), rough=0.2)
        b.part(ch, "sphere", "#3D63DD", t=(0.09, 0.01, 0.115), s=(0.02, 0.02, 0.016), rough=0.2)
        b.part(ch, "sphere", "#3D63DD", t=(-0.09, 0.01, 0.115), s=(0.02, 0.02, 0.016), rough=0.2)
    elif code == "bubble_tea":
        b.part(ch, "cyl_taper", "#E3B77E", t=(0, 0, 0), s=(0.115, 0.26, 0.115), rough=0.3, alpha=0.75)
        for k in range(5):
            a = k * 1.26
            b.part(ch, "sphere", "#5B3A29", t=(0.05 * math.cos(a), -0.10, 0.05 * math.sin(a)), s=(0.026, 0.026, 0.026), rough=0.35)
        b.part(ch, "cyl", "#FFFFFF", t=(0, 0.135, 0), s=(0.12, 0.018, 0.12))
        b.part(ch, "cyl", "#FF8FA3", t=(0.05, 0.20, 0), e=(0, 0, -0.35), s=(0.016, 0.16, 0.016))
    elif code == "fish_cookie":
        b.part(ch, "sphere", "#D9A05B", t=(0, 0, 0), s=(0.14, 0.095, 0.04))
        b.part(ch, "cone", "#D9A05B", t=(-0.16, 0, 0), e=(0, 0, math.pi / 2), s=(0.09, 0.12, 0.035))
        b.part(ch, "cone", "#C98A45", t=(0.02, 0.09, 0), s=(0.05, 0.07, 0.03))
        b.part(ch, "sphere", "#5B3A29", t=(0.08, 0.03, 0.035), s=(0.014, 0.014, 0.01))
    elif code == "balloon":
        b.part(ch, "sphere", "#E05252", t=(0, 0.12, 0), s=(0.135, 0.155, 0.135), rough=0.22)
        b.part(ch, "cone", "#C93A4B", t=(0, -0.045, 0), e=(math.pi, 0, 0), s=(0.03, 0.05, 0.03))
        b.part(ch, "cyl", "#8A7B63", t=(0.03, -0.20, 0), e=(0, 0, 0.15), s=(0.006, 0.28, 0.006))
    elif code == "bamboo_snack":
        for dx, h, tilt in ((-0.055, 0.24, 0.12), (0.0, 0.32, 0.0), (0.055, 0.27, -0.12)):
            b.part(ch, "cyl", "#8FC97F", t=(dx, h / 2 - 0.14, 0), e=(0, 0, tilt), s=(0.030, h, 0.030))
        b.part(ch, "sphere", "#5FA85F", t=(0.05, 0.20, 0), e=(0, 0, -0.8), s=(0.09, 0.028, 0.014))
        b.part(ch, "sphere", "#5FA85F", t=(-0.04, 0.24, 0), e=(0, 0, 0.7), s=(0.08, 0.025, 0.014))
    elif code == "carrot":
        b.part(ch, "cone", "#F08A4B", t=(0, -0.02, 0), e=(math.pi, 0, 0), s=(0.095, 0.28, 0.095))
        b.part(ch, "cyl", "#F5A65B", t=(0, 0.12, 0), s=(0.095, 0.03, 0.095))
        for a in (-0.45, 0.0, 0.45):
            b.part(ch, "cone", "#5FA85F", t=(0.05 * math.sin(a * 2), 0.22, 0), e=(0, 0, -a), s=(0.032, 0.13, 0.032))
    elif code == "seed_pouch":
        b.part(ch, "sphere", "#B08954", t=(0, -0.02, 0), s=(0.115, 0.125, 0.095))
        b.part(ch, "torus_thin", "#8A5A33", t=(0, 0.09, 0), s=(0.075, 0.075, 0.075))
        for dx, dy in ((-0.04, -0.04), (0.03, -0.07), (0.0, 0.0)):
            b.part(ch, "sphere", "#6E4525", t=(dx, dy, 0.085), e=(0.3, 0, 0.4), s=(0.02, 0.032, 0.018))
    else:
        raise ValueError(f"unknown accessory {code}")
    _acc_root(b, ch, code)
    return b


ACCESSORIES = [
    "bow_pink", "strawberry_clip", "xmas_hat", "sweater_cream", "qipao_red",
    "bell_collar", "star_necklace", "mini_cake", "daisy",
    "bear_ears", "star_clip", "sunflower", "crown",
    "sailor", "berry_dress", "star_cape", "bow_tie", "pearl_necklace",
    "bubble_tea", "fish_cookie", "balloon", "bamboo_snack", "carrot", "seed_pouch",
]


# ----------------------------------------------------------------- 海报（PIL 平面风）
def draw_posters():
    from PIL import Image, ImageDraw

    S = 720
    SS = 2  # 超采样

    def vgrad(w, h, top, bottom):
        base = Image.new("RGB", (1, h))
        for y in range(h):
            t = y / max(h - 1, 1)
            c = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
            base.putpixel((0, y), c)
        return base.resize((w, h))

    def erot(d, cx, cy, rx, ry, ang, fill, outline=None, ow=3):
        pts = []
        for i in range(41):
            t = 2 * math.pi * i / 40
            x, y = rx * math.cos(t), ry * math.sin(t)
            pts.append((cx + x * math.cos(ang) - y * math.sin(ang),
                        cy + x * math.sin(ang) + y * math.cos(ang)))
        d.polygon(pts, fill=fill, outline=outline, width=ow if outline else 1)

    def hex2rgb(h):
        h = h.lstrip("#")
        return tuple(int(h[i:i+2], 16) for i in (0, 2, 4))

    bgs = {
        "cat": ((255, 243, 226), (255, 222, 196)),
        "dog": ((255, 244, 230), (255, 228, 200)),
        "rabbit": ((248, 243, 240), (238, 225, 225)),
        "hamster": ((255, 246, 232), (255, 232, 200)),
        "fox": ((255, 238, 224), (255, 216, 188)),
        "penguin": ((232, 240, 250), (208, 224, 244)),
        "panda": ((244, 246, 240), (226, 234, 220)),
        "axolotl": ((253, 238, 244), (250, 222, 236)),
    }

    for code, cfg in SPECIES.items():
        W = S * SS
        img = vgrad(W, W, bgs[code][0], bgs[code][1]).convert("RGBA")
        d = ImageDraw.Draw(img)
        body = hex2rgb(cfg["body"])
        belly = hex2rgb(cfg["belly"])
        inner = hex2rgb(cfg["earI"]) if cfg.get("earI") else body
        cx, cy = W // 2, int(W * 0.52)
        # 光晕
        pass  # 无光晕，干净渐变背景
        # 地面影子
        d.ellipse([cx - W*0.24, int(W*0.80), cx + W*0.24, int(W*0.88)], fill=(0, 0, 0, 36))
        # 尾巴（侧后）
        tail_c = hex2rgb(cfg["tailC"])
        if cfg["tail"] in ("long", "big", "fin", "short"):
            erot(d, cx + W*0.27, int(W*0.70), W*0.06, W*0.16, -0.6, tail_c)
            if cfg.get("tailTip"):
                erot(d, cx + W*0.315, int(W*0.615), W*0.05, W*0.075, -0.6, hex2rgb(cfg["tailTip"]))
        elif cfg["tail"] == "ball":
            d.ellipse([cx + W*0.16, int(W*0.68), cx + W*0.26, int(W*0.78)], fill=tail_c)
        # 身体
        bw = W * (0.30 if code == "penguin" else 0.32)
        bh = W * (0.34 if code == "penguin" else 0.30)
        d.ellipse([cx - bw, cy, cx + bw, cy + bh * 2 * 0.72], fill=body)
        # 肚皮
        d.ellipse([cx - bw*0.62, cy + bh*0.42, cx + bw*0.62, cy + bh*1.28], fill=belly)
        # 脚
        foot_c = hex2rgb(cfg.get("feetC", cfg.get("feet", cfg["body"])))
        for sgn in (-1, 1):
            d.ellipse([cx + sgn*bw*0.78 - W*0.075, int(W*0.79), cx + sgn*bw*0.78 + W*0.075, int(W*0.845)], fill=foot_c)
        # 手臂/翅膀
        arm_c = hex2rgb(cfg.get("armC", cfg["body"]))
        for sgn in (-1, 1):
            erot(d, cx + sgn*bw*0.92, cy + bh*0.72, W*0.045, W*0.13, sgn*0.35, arm_c)
        # 头
        hx, hy = cx, int(W * (0.425 if code == "rabbit" else 0.34))
        hrx, hry = W*0.27, W*0.24
        # 耳朵（头之后先画耳再画头，会被头覆盖根部）
        ear = cfg["ear"]
        if ear == "point":
            for sgn in (-1, 1):
                tipx, tipy = hx + sgn*W*0.17, hy - W*0.26
                d.polygon([(hx + sgn*W*0.23, hy - W*0.08), (tipx, tipy), (hx + sgn*W*0.07, hy - W*0.10)], fill=body)
                d.polygon([(hx + sgn*W*0.19, hy - W*0.10), (tipx, tipy + W*0.05), (hx + sgn*W*0.10, hy - W*0.11)], fill=inner)
        elif ear == "flop":
            for sgn in (-1, 1):
                erot(d, hx + sgn*W*0.25, hy + W*0.06, W*0.065, W*0.17, sgn*0.25, hex2rgb(cfg["earI"]))
        elif ear == "long":
            for sgn, tilt in ((-1, 0.14), (1, -0.05)):
                erot(d, hx + sgn*W*0.11, hy - W*0.25, W*0.055, W*0.175, tilt, body, outline=(228, 210, 210), ow=max(2, W // 200))
                erot(d, hx + sgn*W*0.11, hy - W*0.24, W*0.030, W*0.125, tilt, inner)
        elif ear == "round":
            for sgn in (-1, 1):
                d.ellipse([hx + sgn*W*0.20 - W*0.065, hy - W*0.22, hx + sgn*W*0.20 + W*0.065, hy - W*0.09], fill=body)
                d.ellipse([hx + sgn*W*0.20 - W*0.035, hy - W*0.19, hx + sgn*W*0.20 + W*0.035, hy - W*0.12], fill=inner)
        elif ear == "panda":
            for sgn in (-1, 1):
                d.ellipse([hx + sgn*W*0.20 - W*0.075, hy - W*0.23, hx + sgn*W*0.20 + W*0.075, hy - W*0.08], fill=(59, 59, 68))
        elif ear == "gill":
            for sgn in (-1, 1):
                for k in range(3):
                    erot(d, hx + sgn*W*0.27, hy - W*0.03 + k*W*0.06, W*0.10, W*0.033, sgn*(0.25 + k*0.3), (242, 139, 180))
        # 头主体
        d.ellipse([hx - hrx, hy - hry, hx + hrx, hy + hry], fill=body)
        if cfg.get("facePlate"):
            d.ellipse([hx - hrx*0.72, hy - hry*0.62, hx + hrx*0.72, hy + hry*0.72], fill=(255, 255, 255))
        # 腮帮子（仓鼠）
        if cfg.get("cheeks"):
            for sgn in (-1, 1):
                d.ellipse([hx + sgn*W*0.16 - W*0.09, hy + W*0.05, hx + sgn*W*0.16 + W*0.09, hy + W*0.17], fill=belly)
        # 熊猫眼斑
        if cfg.get("eyePatches"):
            for sgn in (-1, 1):
                erot(d, hx + sgn*W*0.105, hy - W*0.01, W*0.048, W*0.065, sgn*-0.4, (59, 59, 68))
        # 嘴鼻区
        d.ellipse([hx - W*0.11, hy + W*0.05, hx + W*0.11, hy + W*0.16], fill=belly if not cfg.get("facePlate") else (255, 255, 255))
        # 眼睛
        for sgn in (-1, 1):
            ex, ey = hx + sgn*W*0.105, hy - W*0.015
            d.ellipse([ex - W*0.028, ey - W*0.042, ex + W*0.028, ey + W*0.042], fill=(43, 33, 24))
            d.ellipse([ex - W*0.010, ey - W*0.022, ex + W*0.008, ey - W*0.004], fill=(255, 255, 255))
        # 腮红
        blush_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
        bd = ImageDraw.Draw(blush_layer)
        for sgn in (-1, 1):
            bd.ellipse([hx + sgn*W*0.17 - W*0.045, hy + W*0.055, hx + sgn*W*0.17 + W*0.045, hy + W*0.095], fill=(255, 150, 170, 150))
        img = Image.alpha_composite(img, blush_layer)
        d = ImageDraw.Draw(img)
        # 鼻子/嘴
        nose_c = hex2rgb(cfg["nose"])
        if cfg.get("beak"):
            d.polygon([(hx - W*0.035, hy + W*0.045), (hx + W*0.035, hy + W*0.045), (hx, hy + W*0.10)], fill=nose_c)
            d.arc([hx - W*0.03, hy + W*0.10, hx + W*0.03, hy + W*0.15], 20, 160, fill=(180, 110, 80), width=max(2, W//240))
        else:
            d.ellipse([hx - W*0.028, hy + W*0.045, hx + W*0.028, hy + W*0.075], fill=nose_c)
            d.arc([hx - W*0.045, hy + W*0.07, hx, hy + W*0.125], 10, 170, fill=(150, 90, 70), width=max(2, W//240))
            d.arc([hx, hy + W*0.07, hx + W*0.045, hy + W*0.125], 10, 170, fill=(150, 90, 70), width=max(2, W//240))
            if cfg.get("teeth"):
                d.rectangle([hx - W*0.016, hy + W*0.115, hx + W*0.016, hy + W*0.15], fill=(255, 255, 255), outline=(210, 200, 190))
        # 胡须
        if cfg.get("whiskers"):
            for sgn in (-1, 1):
                for k, dy in enumerate((-0.02, 0.015, 0.05)):
                    d.line([(hx + sgn*W*0.13, hy + W*0.075 + dy*W), (hx + sgn*W*0.26, hy + W*0.045 + dy*W*1.6)], fill=(255, 255, 255), width=max(2, W//300))
        # 签名饰品（小版）
        sig = cfg["sig"]
        if sig == "bow":
            bx, by = hx + W*0.17, hy - W*0.19
            d.polygon([(bx, by), (bx - W*0.075, by - W*0.035), (bx - W*0.075, by + W*0.035)], fill=(255, 127, 165))
            d.polygon([(bx, by), (bx + W*0.075, by - W*0.035), (bx + W*0.075, by + W*0.035)], fill=(255, 127, 165))
            d.ellipse([bx - W*0.02, by - W*0.02, bx + W*0.02, by + W*0.02], fill=(240, 90, 140))
        elif sig == "flower":
            fx, fy = hx - W*0.12, hy - W*0.17
            for k in range(6):
                a = k * math.pi / 3
                d.ellipse([fx + W*0.045*math.cos(a) - W*0.026, fy + W*0.045*math.sin(a) - W*0.026,
                           fx + W*0.045*math.cos(a) + W*0.026, fy + W*0.045*math.sin(a) + W*0.026], fill=(255, 255, 255))
            d.ellipse([fx - W*0.02, fy - W*0.02, fx + W*0.02, fy + W*0.02], fill=(255, 210, 63))
        elif sig == "seed":
            erot(d, cx, cy + bh*0.75, W*0.04, W*0.065, 0.4, (138, 90, 51))
        elif sig == "scarf":
            sc_cy = cy + bh*0.30
            band = []
            for k in range(17):
                tt = math.pi * k / 16
                band.append((cx + bw*0.50*math.cos(tt), sc_cy + bh*0.34*math.sin(tt)))
            for k in range(16, -1, -1):
                tt = math.pi * k / 16
                band.append((cx + bw*0.43*math.cos(tt), sc_cy + bh*0.26*math.sin(tt)))
            d.polygon(band, fill=(63, 169, 160))
            d.polygon([(cx + bw*0.16, sc_cy + bh*0.20), (cx + bw*0.32, sc_cy + bh*0.20),
                       (cx + bw*0.30, sc_cy + bh*0.48), (cx + bw*0.14, sc_cy + bh*0.48)], fill=(52, 150, 142))
        elif sig == "bowtie":
            bx, by = cx, cy + bh*0.34
            d.polygon([(bx, by), (bx - W*0.07, by - W*0.032), (bx - W*0.07, by + W*0.032)], fill=(224, 82, 82))
            d.polygon([(bx, by), (bx + W*0.07, by - W*0.032), (bx + W*0.07, by + W*0.032)], fill=(224, 82, 82))
            d.ellipse([bx - W*0.018, by - W*0.018, bx + W*0.018, by + W*0.018], fill=(184, 58, 58))
        elif sig == "leaf":
            erot(d, hx + W*0.15, hy - W*0.22, W*0.035, W*0.085, -0.7, (127, 176, 105))
        elif sig == "starclip":
            sx, sy = hx + W*0.15, hy - W*0.20
            pts = []
            for i in range(10):
                r = W*0.05 if i % 2 == 0 else W*0.022
                a = math.pi/2 + i*math.pi/5 + 0.3
                pts.append((sx + r*math.cos(a), sy - r*math.sin(a)))
            d.polygon(pts, fill=(255, 210, 63))
        elif sig == "collar_bell":
            d.arc([cx - bw*0.52, cy + bh*0.10, cx + bw*0.52, cy + bh*0.60], 25, 155, fill=(224, 82, 82), width=int(W*0.04))
            d.ellipse([cx - W*0.035, cy + bh*0.52, cx + W*0.035, cy + bh*0.66], fill=(245, 196, 69))
        img = img.convert("RGB").resize((S, S), Image.LANCZOS)
        out = os.path.join(PETS_DIR, f"{code}.jpg")
        img.save(out, quality=90)
        print("poster:", out)


# ----------------------------------------------------------------- 主流程
def main():
    os.makedirs(MODELS_DIR, exist_ok=True)
    acc_dir = os.path.join(MODELS_DIR, "accessories")
    os.makedirs(acc_dir, exist_ok=True)
    os.makedirs(PETS_DIR, exist_ok=True)
    for code, cfg in SPECIES.items():
        b = build_pet(code, cfg)
        path = os.path.join(MODELS_DIR, f"{code}.glb")
        size = b.save(path)
        anims = [a["name"] for a in b.animations]
        print(f"pet {code}: {size/1024:.0f} KB, nodes={len(b.nodes)}, anims={anims}")
    for code in ACCESSORIES:
        b = build_accessory(code)
        path = os.path.join(acc_dir, f"{code}.glb")
        size = b.save(path)
        print(f"acc {code}: {size/1024:.0f} KB")
    # 海报已替换为写实毛茸风格图（4 张用户提供 + 4 张按同风格生成），不再自动生成以免覆盖，见 docs/06
    # draw_posters()
    print("DONE")


if __name__ == "__main__":
    main()
