import bpy, pathlib, mathutils, collections
root=pathlib.Path(__file__).resolve().parents[2]/'RacingGameAssets'
for path in ['RacingGame_AssetPreview.blend','asphalt_05_1k.blend/asphalt_05_1k.blend','race-track-23mb-glb/source/track.glb','carglb/source/car_glb.glb']:
    if path.endswith('.blend'):
        bpy.ops.wm.open_mainfile(filepath=str(root/path),load_ui=False)
    else:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=str(root/path))
    scene=bpy.context.scene
    bpy.context.view_layer.update()
    meshes=[o for o in scene.objects if o.type=='MESH']
    print('FILE', path, scene.unit_settings.system,scene.unit_settings.scale_length,len(meshes),sum(len(o.data.loop_triangles) for o in meshes))
    print('materials',[(m.name, [n.image.name for n in m.node_tree.nodes if n.type=='TEX_IMAGE' and n.image] if m.node_tree else []) for m in bpy.data.materials])
    print('images',[(i.name,i.size[:], bool(i.packed_file)) for i in bpy.data.images])
    for o in sorted(meshes,key=lambda o:-len(o.data.loop_triangles))[:180]:
        bb=[o.matrix_world@mathutils.Vector(v) for v in o.bound_box]
        print(o.name,len(o.data.loop_triangles), ' '.join(m.name for m in o.data.materials if m), 'bounds',*(tuple(round(f(x),3) for f in (min,max)) for x in zip(*bb)), 'UV',len(o.data.uv_layers),'pivot',tuple(round(v,3) for v in o.matrix_world.translation),'scale',tuple(round(v,3) for v in o.matrix_world.to_scale()),'normals',o.data.has_custom_normals)
