"""Small modelling kit for Blender: every model of the 3D town is written down in numbers.
Metres; +X is forward for vehicles, -Y is the front of a building, Z is up. A material's name says what it is:
   "brick#C08060"  a texture of assets/3d/tex with a tint        "paint", "glass", "lamp_red" ...  see scripts/world3d/mats.gd"""
import bpy, bmesh, math, os, sys
from mathutils import Vector, Matrix, Euler

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/3d")
_mats = {}


def mat(name):
    if name not in _mats:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        if name.startswith(("leaf_", "feather")):              # the exporter only writes vertex colours that a material uses
            c = m.node_tree.nodes.new("ShaderNodeVertexColor"); c.layer_name = "Col"
            m.node_tree.links.new(c.outputs["Color"], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
        _mats[name] = m
    return _mats[name]


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _mats.clear(); _done.clear()


class Model:
    """Collects parts; done() makes one object of them."""

    def __init__(self, name, at=(0, 0, 0)):
        self.name, self.parts, self.at = name, [], at
        self.m = Matrix.Identity(4)

    # --- plumbing
    def _add(self, bm, material, bevel=0.0, seg=2, smooth=30, uv=True):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0:
            es = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.6]
            bmesh.ops.bevel(bm, geom=es, offset=bevel, offset_type="OFFSET", segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
            smooth = max(smooth, 50)
        me = bpy.data.meshes.new("p")
        bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new("p", me)
        me.materials.append(mat(material))
        return self._finish(ob, smooth, uv)

    def _finish(self, ob, smooth, uv):
        sharpen(ob.data, smooth)
        if uv:
            box_uv(ob.data)
        ob.matrix_world = self.m.copy()
        self.parts.append(ob)
        return ob

    def at_(self, x=0, y=0, z=0, rx=0, ry=0, rz=0):
        """Everything added from now on is placed like this (degrees)."""
        self.m = Matrix.Translation((x, y, z)) @ Euler((math.radians(rx), math.radians(ry), math.radians(rz))).to_matrix().to_4x4()
        return self

    # --- shapes
    def box(self, x, y, z, sx, sy, sz, material, bevel=0.0, seg=1, rot=None, taper=None):
        """Centre in x and y, z = underside."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            k = 1.0
            if taper and v.co.z > 0:
                v.co.x *= taper[0]; v.co.y *= taper[1]
            v.co = Vector((v.co.x * sx, v.co.y * sy, (v.co.z + 0.5) * sz))
        if rot:
            bmesh.ops.rotate(bm, cent=(0, 0, sz / 2), matrix=Euler([math.radians(a) for a in rot]).to_matrix(), verts=bm.verts)
        bmesh.ops.translate(bm, vec=(x, y, z), verts=bm.verts)
        return self._add(bm, material, bevel, seg)

    def cyl(self, x, y, z, r, h, material, axis="z", seg=16, r2=None, bevel=0.0, smooth=40):
        """Centre of the cylinder at x y z; for axis z, z is the underside."""
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r if r2 is None else r2, depth=h)
        if axis == "x":
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler((0, math.pi / 2, 0)).to_matrix(), verts=bm.verts)
        elif axis == "y":
            bmesh.ops.rotate(bm, cent=(0, 0, 0), matrix=Euler((math.pi / 2, 0, 0)).to_matrix(), verts=bm.verts)
        else:
            z += h / 2
        bmesh.ops.translate(bm, vec=(x, y, z), verts=bm.verts)
        return self._add(bm, material, bevel, 2, smooth)

    def ball(self, x, y, z, r, material, sx=1, sy=1, sz=1, sub=2):
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
        for v in bm.verts:
            v.co = Vector((v.co.x * sx + x, v.co.y * sy + y, v.co.z * sz + z))
        return self._add(bm, material, smooth=180)

    def bar(self, a, b, w, material, h=None, round_=False, seg=8):
        """A beam (or pipe) from a to b."""
        a, b = Vector(a), Vector(b)
        d = b - a
        bm = bmesh.new()
        if round_:
            bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=w / 2, radius2=w / 2, depth=d.length)
        else:
            bmesh.ops.create_cube(bm, size=1.0)
            for v in bm.verts:
                v.co = Vector((v.co.x * w, v.co.y * (h or w), v.co.z * d.length))
        q = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        bmesh.ops.transform(bm, matrix=Matrix.Translation((a + b) / 2) @ q, verts=bm.verts)
        return self._add(bm, material, smooth=40 if round_ else 1)

    def poly(self, pts, material, bevel=0.0, thick=None, axis="z", at=0.0, seg=2, smooth=30):
        """A flat outline (2D points) given a thickness. axis y: pts are (x, z), axis x: pts are (y, z), axis z: (x, y)."""
        bm = bmesh.new()
        t = thick or 0.0

        def P(p, k):
            return {"z": (p[0], p[1], k), "y": (p[0], k, p[1]), "x": (k, p[0], p[1])}[axis]
        lo = [bm.verts.new(P(p, at)) for p in pts]
        if t:
            hi = [bm.verts.new(P(p, at + t)) for p in pts]
            bm.faces.new(lo); bm.faces.new(hi[::-1])
            for i in range(len(pts)):
                j = (i + 1) % len(pts)
                bm.faces.new([lo[i], hi[i], hi[j], lo[j]])
        else:
            bm.faces.new(lo)
        return self._add(bm, material, bevel, seg, smooth)

    def mesh(self, verts, faces, material, bevel=0.0, seg=2, smooth=30, sub=0, uvs=None):
        bm = bmesh.new()
        vs = [bm.verts.new(v) for v in verts]
        for f in faces:
            try:
                bm.faces.new([vs[i] for i in f])
            except ValueError:
                pass
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if not sub:
            return self._add(bm, material, bevel, seg, smooth)
        me = bpy.data.meshes.new("p"); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new("p", me); me.materials.append(mat(material))
        q = ob.modifiers.new("s", "SUBSURF"); q.levels = sub; q.render_levels = sub
        ob.data = evaluated(ob); ob.modifiers.clear()
        return self._finish(ob, smooth, True)

    def lathe(self, x, y, z, prof, material, seg=20, smooth=40):
        """prof: [(radius, height), ...]"""
        vs, fs = [], []
        for r, h in prof:
            for k in range(seg):
                a = 2 * math.pi * k / seg
                vs.append((x + math.cos(a) * r, y + math.sin(a) * r, z + h))
        for i in range(len(prof) - 1):
            for k in range(seg):
                j = (k + 1) % seg
                fs.append((i * seg + k, i * seg + j, (i + 1) * seg + j, (i + 1) * seg + k))
        fs.append(tuple(range(seg))[::-1]); fs.append(tuple((len(prof) - 1) * seg + k for k in range(seg)))
        return self.mesh(vs, fs, material, smooth=smooth)

    def cut(self, ob, *tools):
        """Cuts the shapes `tools` (already added) out of ob."""
        for t in tools:
            m = ob.modifiers.new("c", "BOOLEAN"); m.operation = "DIFFERENCE"; m.object = t; m.solver = "EXACT"
        me = evaluated(ob, tools); ob.modifiers.clear(); ob.data = me
        for t in tools:
            self.parts.remove(t); bpy.data.objects.remove(t)
        sharpen(me, 40); box_uv(me)

    def mirror_y(self, fn):
        """Calls fn(+1) and fn(-1)."""
        fn(1); fn(-1)

    def done(self):
        sc = bpy.context.scene.collection
        soft = [o for o in self.parts if o.get("cards")]
        hard = [o for o in self.parts if not o.get("cards")]
        for o in self.parts:
            sc.objects.link(o)
        ob = join(hard) if hard else None
        if ob:
            ob.data.use_auto_smooth = True; ob.data.auto_smooth_angle = math.pi
            w = ob.modifiers.new("w", "WEIGHTED_NORMAL"); w.keep_sharp = True; w.weight = 100
            me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); ob.modifiers.clear(); ob.data = me
        ob = join(([ob] if ob else []) + soft)
        ob.name = self.name; ob.data.name = self.name
        if ob.data.color_attributes:                           # after a join none is chosen, and only the chosen one is exported
            ob.data.color_attributes.render_color_index = 0; ob.data.color_attributes.active_color_index = 0
        ob.location = self.at
        sc.objects.unlink(ob); _done.append(ob)
        return ob


_done = []


def join(obs):
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obs[0].select_set(False)
    return obs[0]


def evaluated(ob, with_=()):
    sc = bpy.context.scene.collection
    for o in (ob, *with_):
        sc.objects.link(o)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    for o in (ob, *with_):
        sc.objects.unlink(o)
    return me


def sharpen(me, angle):
    """Edges steeper than `angle` stay sharp; the weighted normals of done() do the rest."""
    bm = bmesh.new(); bm.from_mesh(me)
    a = math.radians(angle)
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        e.smooth = len(e.link_faces) == 2 and e.calc_face_angle(0) <= a
    bm.to_mesh(me); bm.free()
    me.use_auto_smooth = True; me.auto_smooth_angle = math.pi


def box_uv(me):
    """Texture coordinates in metres, projected from the side a face looks to."""
    uv = me.uv_layers.new(name="uv") if not me.uv_layers else me.uv_layers[0]
    for p in me.polygons:
        n = p.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            if az >= ax and az >= ay and az > 0.9:
                q = (c.x, c.y)
            elif ax > ay:
                q = (c.y, c.z / max(0.3, math.sqrt(1 - az * az)))       # sloping faces keep their scale (roofs)
            else:
                q = (c.x, c.z / max(0.3, math.sqrt(1 - az * az)))
            uv.data[li].uv = q


def export(file):
    os.makedirs(OUT, exist_ok=True)
    for o in _done:
        bpy.context.scene.collection.objects.link(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, file), export_format="GLB", export_yup=True, export_apply=False, export_animations=False, export_cameras=False, export_lights=False,
                              export_texcoords=True, export_normals=True, export_tangents=False, export_materials="EXPORT", export_image_format="NONE")
    tris = {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in bpy.data.objects if o.type == "MESH"}
    print("EXPORT", file, len(tris), "models", sum(tris.values()), "triangles; largest", sorted(tris.items(), key=lambda t: -t[1])[:6])
