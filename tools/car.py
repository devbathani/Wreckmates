"""Blender 5.3. Rebuild from the supplied Datsun, keeping only a single paint surface.
Car derivative © Karol Miklas, CC BY-SA 4.0. See CREDITS.md."""
import bpy, bmesh, math, pathlib
from mathutils import Matrix, Vector
root=pathlib.Path(__file__).resolve().parents[1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=str(root.parent/'RacingGameAssets/carglb/source/car_glb.glb'))
palette={
 'paint':('ff4110',.38,.22),'chrome':('c3d1de',.82,.21),'glass':('20364a',.54,.12),
 'black_matte':('17191c',0,.6),'black_paint':('16171b',.36,.3),'tire':('151416',0,.85),
 'alloy':('ede3d0',.64,.28),'red_glass':('ee1006',.1,.24),'orange_glass':('ff8203',.2,.24),
 'headlights':('fff9ce',.4,.18),'license':('ffce4b',0,.48)}
mats={}
def material(k):
    if k not in mats:
        rgb,metal,rough=palette[k]
        m=bpy.data.materials.new('GT_'+k)
        m.diffuse_color=tuple((i/255)**2.2 for i in bytes.fromhex(rgb))+(1,)
        m.metallic=metal
        m.roughness=rough
        bs=m.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=m.diffuse_color
        bs.inputs['Metallic'].default_value=metal
        bs.inputs['Roughness'].default_value=rough
        mats[k]=m
    return mats[k]
def simplify(o,ratio):
    bpy.context.view_layer.objects.active=o
    if o.data.users>1:o.data=o.data.copy()
    mod=o.modifiers.new('Reduce','DECIMATE')
    mod.ratio=ratio
    bpy.ops.object.modifier_apply(modifier=mod.name)
body=[]
wheel=[]
for o in list(bpy.context.scene.objects):
    if o.type!='MESH':continue
    k=o.data.materials[0].name
    iswheel=o.name.startswith('Cylinder')
    if k not in palette or (iswheel and not o.name.startswith('Cylinder.012')):
        bpy.data.objects.remove(o,do_unlink=True)
        continue
    w=o.matrix_world.copy()
    o.parent=None
    o.matrix_world=Matrix.Identity(4)
    offset=-w.translation if iswheel else Vector((9.40965,3.8,10.933))
    o.data.transform(Matrix.Scale(1.1,4)@Matrix.Rotation(math.pi,4,'Z')@Matrix.Translation(offset)@w)
    o.data.materials.clear()
    o.data.materials.append(material(k))
    bm=bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm,verts=bm.verts[:],dist=.00005)
    bm.to_mesh(o.data)
    bm.free()
    if o.data.has_custom_normals:
        bpy.context.view_layer.objects.active=o
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    while o.data.uv_layers:o.data.uv_layers.remove(o.data.uv_layers[0])
    count=len(o.data.loop_triangles)
    ratio={'paint':.107,'glass':.19,'tire':.032,'alloy':.065,'black_paint':.029}.get(k,.026)
    if count>450:simplify(o,max(140/count,ratio))
    if k in ('paint','glass','tire'):
        for polygon in o.data.polygons:
            polygon.use_smooth=True
        o.data.set_sharp_from_angle(angle=math.radians(46))
    assert not o.data.validate(),o.name
    (wheel if iswheel else body).append(o)
def combine(objs,name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.join()
    o=objs[0]
    o.name=name
    o.data.name=name
    return o
base=combine(body,'Body')
rim=combine(wheel,'WheelFL')
parts=[base]
for side,x in [('L',-1),('R',1)]:
    for end,y in [('F',1.4),('R',-1.252)]:
        o=rim if side+end=='LF' else rim.copy()
        if o!=rim:bpy.context.collection.objects.link(o)
        o.name='Wheel'+end+side
        o.location=(x*.747,y,.327)
        o.rotation_euler.z=math.pi if x>0 else 0
        parts.append(o)
for level in range(2):
    if level:
        simplify(base,.34)
        simplify(rim,.28)
        for o in parts[2:]:o.data=rim.data
    bpy.ops.object.select_all(action='DESELECT')
    for o in parts:o.select_set(True)
    print('CAR',level,sum(len(o.data.loop_triangles) for o in parts),base.dimensions[:],rim.dimensions[:])
    bpy.ops.export_scene.gltf(filepath=str(root/f'game/assets/gt{level}.glb'),use_selection=True,export_yup=True)

# A low-cost independent shadow caster. The body hull is closed even where
# decorative trim and clear coat were stripped. Wheels use twelve-sided tyres.
bm=bmesh.new()
bm.from_mesh(base.data)
hull=bmesh.ops.convex_hull(bm,input=list(bm.verts),use_existing_faces=False)
faces=[f for f in hull["geom"] if isinstance(f,bmesh.types.BMFace)]
hull_verts=list({v for f in faces for v in f.verts})
indices={v:i for i,v in enumerate(hull_verts)}
mesh=bpy.data.meshes.new('Shadow')
mesh.from_pydata([v.co[:] for v in hull_verts],[],[[indices[v] for v in f.verts] for f in faces])
bm.free()
bm=bmesh.new()
bm.from_mesh(mesh)
for wheel in parts[1:]:
    matrix=Matrix.Translation(wheel.location) @ Matrix.Rotation(math.pi/2,4,'Y')
    bmesh.ops.create_cone(bm,cap_ends=True,segments=12,radius1=.326,radius2=.326,depth=.212,matrix=matrix)
bm.to_mesh(mesh)
bm.free()
shadow=bpy.data.objects.new("Shadow",mesh)
bpy.context.collection.objects.link(shadow)
bpy.ops.object.select_all(action='DESELECT')
shadow.select_set(True)
assert not mesh.validate()
print("SHADOW",len(mesh.loop_triangles))
bpy.ops.export_scene.gltf(filepath=str(root/"game/assets/gt_shadow.glb"),use_selection=True,export_yup=True)
