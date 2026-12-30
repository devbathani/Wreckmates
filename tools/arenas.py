"""Build original combat arenas. XZ metres. Geometry and collision data share one definition."""
import math
import pathlib
import random
import json
import struct
import bpy
import bmesh
import numpy as np
from mathutils import Vector
from collections import defaultdict
root=pathlib.Path(__file__).resolve().parents[1]
out=root/'game/assets'
themes=[('de4232','749351','335443','54844f','819696'),('ed6c22','dd9c57','ae5132','74392a','aa6352'),('00dbe5','263046','343855','202839','5c5275')]
def share_pavement(path):
    """Use a single relative JPEG for all GLBs. Keep the GLB geometry self-contained."""
    raw = path.read_bytes()
    length = struct.unpack_from("<I", raw, 12)[0]
    doc = json.loads(raw[20:20+length])
    assert len(doc["images"]) == 1
    image = doc["images"][0]
    image_index = image.pop("bufferView")
    view = doc["bufferViews"].pop(image_index)
    buffer = raw[28+length:]
    offset = view["byteOffset"]
    assert offset % 4 == 0
    # Blender may append new scenery after the embedded JPEG. Excise its
    # four-byte-aligned range and rebase subsequent geometry and accessors.
    image_end = offset + ((view["byteLength"] + 3) & ~3)
    assert image_end <= len(buffer)
    for accessor in doc["accessors"]:
        assert "sparse" not in accessor and accessor["bufferView"] != image_index
        if accessor["bufferView"] > image_index:
            accessor["bufferView"] -= 1
    for chunk in doc["bufferViews"]:
        if chunk.get("byteOffset", 0) >= image_end:
            chunk["byteOffset"] -= image_end - offset
    image["uri"] = "pavement.jpg"
    (path.parent / image["uri"]).write_bytes(buffer[offset:offset+view["byteLength"]])
    buffer = buffer[:offset] + buffer[image_end:]
    doc["buffers"][0]["byteLength"] = len(buffer)
    data = json.dumps(doc, separators=(",", ":")).encode()
    data += b" " * (-len(data) % 4)
    header = struct.pack("<4sIII4s", b"glTF", 2, 28+len(data)+len(buffer), len(data), b"JSON")
    path.write_bytes(header + data + struct.pack("<II", len(buffer), 0x004e4942) + buffer)


def bake_contacts(index, X, Z, obstacles):
    """Static ambient occlusion at cover and walls. One texture fetch at runtime."""
    size = 1024
    x = ((np.arange(size)+.5) * (2*X/size) - X)[None,:]
    z = ((np.arange(size)+.5) * (2*Z/size) - Z)[:,None]
    gap = np.minimum(X-np.abs(x), Z-np.abs(z))
    for u,v,w,d,_ in obstacles:
        dx = np.maximum(0,np.abs(x-u)-w/2)
        dz = np.maximum(0,np.abs(z-v)-d/2)
        gap = np.minimum(gap,np.hypot(dx,dz))
    shade = 1 - .62*np.exp(-gap/.92) - .15*np.exp(-gap/3.6)
    rgba = np.ones((size,size,4),dtype=np.float32)
    # Pack rubber, patch repairs and debris with contact shadows. The shader
    # samples all three from one mipmapped texture, also on Low.
    rng = np.random.default_rng(721+index)
    def noise(n):
        samples = rng.random((n,n))
        t = np.linspace(0,n-1,size)
        rows = np.array([np.interp(t,np.arange(n),line) for line in samples])
        return np.array([np.interp(t,np.arange(n),line) for line in rows.T])
    weather = noise(13)*.5 + noise(46)*.3 + noise(190)*.2
    wear = .68 + weather*.28
    for _ in range(28):
        cx,cz = rng.uniform(-X,X),rng.uniform(-Z,Z)
        w,d = rng.uniform(1,7,2)
        patch = (np.abs(x-cx) < w) & (np.abs(z-cz) < d)
        wear[patch] *= rng.uniform(.69,.95)
    for _ in range(32):
        cx,cz = rng.uniform(-X,X),rng.uniform(-Z,Z)
        angle = rng.uniform(0,math.tau)
        radius = rng.uniform(6,22)
        radial = np.abs(np.hypot(x-cx,z-cz)-radius)
        along = ((x-cx)*math.sin(angle)+(z-cz)*math.cos(angle))/radius
        fade = np.clip((along-.55)*2.3,0,1)
        wear -= np.clip(1-np.abs(radial-.75)*4.8,0,1)*fade*.28
    drift = np.clip(np.exp(-gap/3.2)*(weather*2.4-.26),0,1)
    rgba[:,:,0] = shade[::-1]
    rgba[:,:,1] = np.clip(wear[::-1],0,1)
    rgba[:,:,2] = drift[::-1]
    image = bpy.data.images.new("contacts",width=size,height=size,alpha=False)
    image.colorspace_settings.name="Non-Color"
    image.pixels.foreach_set(rgba.ravel())
    image.file_format="PNG"
    image.save(filepath=str(out/f"contact{index}.png"))


def face(color,points,uv=None):
    v,f,u=batches[color]
    f.append(tuple(range(len(v),len(v)+len(points))))
    v.extend((p.x,-p.y,z) for p,z in points)
    if uv:u.extend(uv)
def ring(center,rad,h,top,col,n=6,r2=0,aspect=1,angle=0):
    vec=[Vector((math.cos(i*math.tau/n+angle)*aspect,math.sin(i*math.tau/n+angle))) for i in range(n)]
    a=[(center+v*rad,h) for v in vec]
    b=[(center+v*r2,top) for v in vec]
    for j in range(n):
        face(col,[a[j],a[j-1],b[j-1]]+([b[j]] if r2 else []))
    if r2:face(col,b[::-1])
# Boxes use centre x,z, width, depth, height. All dimensions in metres.
plans=[
(68,60,[(-29,-20,22,7,4),(29,20,22,7,4),(-30,20,7,21,5),(30,-20,7,21,5),
 (-5,28,16,6,3),(5,-28,16,6,3),(-48,0,7,11,3),(48,0,7,11,3)]),
(86,55,[(0,0,20,18,9),(-42,-14,12,33,7),(42,14,12,33,7),
 (-24,28,21,9,6),(24,-28,21,9,6),(-64,17,11,14,8),(64,-17,11,14,8)]),
(74,72,[(-47,-20,6,33,5),(47,20,6,33,5),(-16,-39,39,6,5),(16,39,39,6,5),
 (16,-14,6,28,5),(-16,14,6,28,5),(-37,20,16,6,3),(37,-20,16,6,3),
 (-42,47,20,6,4),(42,-47,20,6,4),(0,0,6,10,3)])]
def quad(x,z,w,d,h,c,uv=None):
    face(c,[(Vector((x+i*w*.5,z+j*d*.5)),h) for i,j in [(-1,1),(1,1),(1,-1),(-1,-1)]],uv)
def box(x,z,w,d,y,h,c):
    poly=[Vector((x+i*w*.5,z+j*d*.5)) for i,j in [(-1,1),(1,1),(1,-1),(-1,-1)]]
    for i in range(4):
        a,b=poly[i-1],poly[i]
        face(c,[(a,y),(b,y),(b,h),(a,h)])
    quad(x,z,w,d,h,c)

def build(index):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    accent,ground,dark,light,far=themes[index]
    X,Z,obstacles=plans[index]
    ivory='fff1ce'
    black='202b38'
    rnd=random.Random(72+index)
    rand=rnd.uniform
    quad(0,0,X*2,Z*2,0,'road',[(0,0),(X/3,0),(X/3,Z/3),(0,Z/3)])
    quad(0,0,1200,1200,-.15,ground)
    # Chamfered, fractured sandstone volumes. Adjacent rings form chipped ledges.
    def rock(x,z,w,d,h):
        n=32
        boundary=[]
        col='b95128'
        for k in range(n):
            a=k*math.tau/n
            def bevel(t):return math.copysign(abs(t)**.32,t)
            boundary.append((bevel(math.cos(a)),bevel(math.sin(a)),rand(-.08,.021),rand(.81,1.16)))
        prev=[]
        for j,(level,scale) in enumerate([(-.05,1),(.12,1),(.22,.94),(.41,.95),(.44,.83),(.48,.86),(.71,.84),(.76,.78),(.93,.77),(1,.63)]):
            layer=[]
            for u,v,r,f in boundary:
                a=scale+r+rand(-.028,.028)
                height=(level+rand(-.012,.012))*h*(1+(f-1)*level)
                layer.append((Vector((x+w*.5*u*a,z+d*.5*v*a)),height))
            if prev:
                for k in range(n):
                    face(col,[prev[k],prev[k-1],layer[k-1]])
                    face(col,[prev[k],layer[k-1],layer[k]])
            prev=layer
        for k in range(n):face(col,[prev[k],prev[k-1],(Vector((x,z)),h*1.04)])
    # Scenic perimeter. Thin barriers, expansion joints, chain-link and light banks.
    for s in [-1,1]:
        for axis in [0,1]:
            a,b=(X,Z) if axis else (Z,X)
            def wall(t,offset,w,d,low,high,col):
                dims=(t,s*(b+offset),w,d) if axis else (s*(b+offset),t,d,w)
                if low==high:quad(*dims,high,col)
                else:box(*dims,low,high,col)
            wall(0,.52,a*2,.89,-.2,1.32,'30363c')
            wall(0,-1.25,a*2,.14,.012,.012,ivory)
            wall(0,.72,a*2,.06,1.42,3.51,'ababab')
            wall(0,.72,a*2,.085,3.52,3.59,'3d4854')
            for t in range(-a,a,4):
                wall(t+2,.5,3.94,1,0,1.46,'919191')
                wall(t+2,.45,3.96,1,.12,.36,'868686')
                wall(t+2,.44,3.92,.97,1.08,1.23,accent if (t+a)%12 else ivory)
                wall(t,.72,.095,.1,1.4,3.6,'374453')
                wall(t+2,-1.63,1.2,.09,.014,.014,'b7a588')
                if (t+a)%40==0 and abs(t)>6:
                    wall(t,.92,.23,.23,0,10.4,'46505b')
                    wall(t,.64,3.68,.5,9.15,10.48,'222732')
                    for k in range(5):
                        for m in range(2):
                            wall(t-1.39+.69*k,.36,.59,.15,9.26+m*.57,9.73+m*.57,'ffffed')
    for i,(x,z,w,d,h) in enumerate(obstacles):
        if index==0:
            # Offset bundles, steel tension straps and exposed spacers.
            sections=max(1,round(max(w,d)/7))
            width=max(w,d)/sections
            for j in range(sections):
                u=(j-(sections-1)*.5)*width
                height=h*rand(.82,1.15)
                for layer in range(4):
                    y=layer*height/4
                    gap=rand(.02,.4)
                    if w>d:box(x+u,z,width-gap,d,y+.06,y+height/4,'916544')
                    else:box(x,z+u,w,width-gap,y+.06,y+height/4,'916544')
                    for offset in [-.32,.32]:
                        if w>d:box(x+u+width*offset,z,.19,d-.21,y,y+.06,black)
                        else:box(x,z+u+width*offset,w-.21,.19,y,y+.06,black)
                for offset in [-.34,.34]:
                    if w>d:box(x+u+width*offset,z,.102,d+.07,0,height+.05,black)
                    else:box(x,z+u+width*offset,w+.07,.102,0,height+.05,black)
        elif index==1:
            rock(x,z,w,d,h)
            for j in range(23):
                r=rand(.09,.62)
                a=rand(-1,1)
                b=rnd.choice([-1,1])
                if j%2:a,b=b,a
                ring(Vector((x+a*w*.47,z+b*d*.47)),r,-.04,r*rand(.52,1.42),'b95128',8,r*.62)
        else:
            # ISO-style freight containers in staggered stacks.
            col=['ae3237','1b5473','cc7725','1c7169'][i%4]
            sections=max(1,round(max(w,d)/11))
            width=max(w,d)/sections
            for j in range(sections):
                u=(j-(sections-1)*.5)*width
                def cargo(t,v,wid,dep,a,b,c):
                    if w>d:box(x+u+t,z+v,wid,dep,a,b,c)
                    else:box(x+v,z+u+t,dep,wid,a,b,c)
                for k in range(2 if h>=4 else 1):
                    a=k*2.84
                    cargo(0,0,width-.12,min(w,d),a,a+2.8,col)
                    for s in [-1,1]:
                        cargo(s*(width/2-.14),0,.18,min(w,d)+.09,a,a+2.8,'283443')
                        for v in [-.36,-.17,.17,.36]:
                            cargo(s*(width/2-.05),v*min(w,d),.11,.067,a+.09,a+2.71,'a2acb1')
                        # End posts, corner castings, reflectors and safety placards.
                        for side in [-1,1]:
                            edge=side*(min(w,d)*.5+.07)
                            cargo(s*(width/2-.19),edge,.26,.10,a+.05,a+2.72,'283443')
                            for bottom in (a+.07,a+2.37):
                                cargo(s*(width/2-.19),edge+side*.06,.33,.05,bottom,bottom+.22,'a2acb1')
                            if s==1:
                                cargo(width/2-.79,edge,.69,.04,a+1.7,a+2.18,ivory)
                                cargo(width/2-.79,edge+side*.03,.48,.03,a+1.91,a+2.03,'283443')
                                cargo(width/2-1.43,edge,.34,.04,a+1.7,a+2.18,'ffb51d')
                    for y in [a+.02,a+2.66]:cargo(0,0,width-.07,min(w,d)+.07,y,y+.13,'293444')
                    cargo(0,0,width-.07,min(w,d)+.09,a+2.56,a+2.60,'58d6ed' if i%2 else 'ff9f69')
        if index==1:continue
        for side in [-1,1]:
            quad(x,z+side*(d/2+.9),w+1.8,.082,.015,'bbb5a7')
            quad(x+side*(w/2+.9),z,.082,d+1.8,.015,'bbb5a7')
    spawns=[(0,Z-8),(-X+10,-Z+10),(X-10,-Z+10),(0,-Z+8),(-X+10,Z-10),(X-10,Z-10),(-X+9,0),(X-9,0)]
    def clear(x,z,r):
        return all(abs(x-ox)>w/2+r or abs(z-oz)>d/2+r for ox,oz,w,d,h in obstacles)
    assert all(clear(x,z,3) for x,z in spawns)
    # Spawn and pickup positions are gameplay data only. Leave the asphalt clear.
    items=[]
    for x,z in spawns:
        p=Vector((x,z))
        q=p-p.normalized()*9
        if clear(*q,3):items.append(tuple(q))
    for x,z in [(0,0),(0,20),(0,-20),(-24,0),(24,0),(-52,32),(52,-32),(49,33),(-49,-33),(0,49),(0,-49)]:
        if clear(x,z,4) and all(math.hypot(x-a,z-b)>8 for a,b in items+spawns):items.append((x,z))
    if index==1:
        for j in range(15):
            t=j*math.tau/15
            rock(math.sin(t)*(X+46),math.cos(t)*(Z+46),rand(16,36),rand(16,36),rand(6,19))
    # High preset. Independent seed keeps collision, item positions and the
    # low mesh identical. Cluster jointed outcrops outside the driving lanes.
    stone=random.Random(409+index)
    sample=stone.uniform
    def outcrop(cx,cz,rx,rz,height,base=-.23):
        n=12
        bearing=sample(0,math.tau)
        slope=sample(-.23,.23)
        outline=[]
        for k in range(n):
            a=k*math.tau/n+sample(-.085,.085)
            r=sample(.78,1.02)
            outline.append((math.cos(a)*r,math.sin(a)*r))
        prior=[]
        for step,taper in [(0,1),(.32,.96),(.43,.8),(.51,.87),(.84,.71),(1,.47)]:
            band=[]
            for u,v in outline:
                scale=taper*sample(.89,1.075)
                dx,dz=u*rx*scale,v*rz*scale
                x=cx+math.cos(bearing)*dx-math.sin(bearing)*dz
                z=cz+math.sin(bearing)*dx+math.cos(bearing)*dz
                y=base+height*(step*(1+slope*u)+sample(-.028,.028))
                band.append((Vector((x,z)),y))
            if prior:
                for k in range(n):
                    face('rock_detail',[prior[k],prior[k-1],band[k-1]])
                    face('rock_detail',[prior[k],band[k-1],band[k]])
            prior=band
        for k in range(n):
            face('rock_detail',[prior[k],prior[k-1],(Vector((cx,cz)),base+height*1.04)])

    for side in [-1,1]:
        for axis in [0,1]:
            a,b=(X,Z) if axis else (Z,X)
            for j in range(5):
                origin=sample(-a,a)
                for k in range(5):
                    r=sample(1.4,4.1)
                    t=origin+sample(-6,6)
                    off=side*(b+2+r+sample(0,2))
                    x,z=(t,off) if axis else (off,t)
                    outcrop(x,z,r,r*.76,r*sample(.88,1.65)*[1.23,1.55,.79][index])
    if index==1:
        for x,z,w,d,h in obstacles:
            for k in range(10):
                radius=min(w,d)*sample(.093,.195)
                # Stagger the cap rock and fracture the silhouette of each mesa.
                px=x+w*sample(-.32,.32)
                pz=z+d*sample(-.32,.32)
                outcrop(px,pz,radius,radius*.69,h*sample(.34,.73),h*.56)
            for k in range(34):
                u,v=sample(-.95,.95),stone.choice([-1,1])
                if k%2:u,v=v,u
                r=sample(.14,.75)
                outcrop(x+u*w*.482,z+v*d*.482,r,r*.82,r*sample(.8,1.67),-.09)

    bake_contacts(index,X,Z,obstacles)
    # Weld the face soup within material batches. Small chamfers catch light on cover.
    for col,(verts,faces,uv) in batches.items():
        mesh=bpy.data.meshes.new(col)
        mesh.from_pydata(verts,[],faces)
        if not uv:
            bm=bmesh.new()
            bm.from_mesh(mesh)
            bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.0001)
            bmesh.ops.dissolve_degenerate(bm,edges=list(bm.edges),dist=.00001)
            if col in {"916544","ae3237","1b5473","cc7725","1c7169","919191"}:
                edges=[e for e in bm.edges if e.is_manifold and e.calc_face_angle(0)>.6]
                bmesh.ops.bevel(bm,geom=edges,offset=.036,segments=1,affect='EDGES',clamp_overlap=True)
            bm.normal_update()
            bm.to_mesh(mesh)
            bm.free()
        assert not mesh.validate(), col
        o=bpy.data.objects.new(col,mesh)
        bpy.context.collection.objects.link(o)
        m=bpy.data.materials.new(col)
        m.use_backface_culling=False
        if uv:
            layer=mesh.uv_layers.new()
            for j,pair in enumerate(uv):layer.data[j].uv=pair
            m.use_nodes=True
            tex=m.node_tree.nodes.new('ShaderNodeTexImage')
            tex.image=bpy.data.images.load(str(root.parent/'RacingGameAssets/asphalt_05_1k.blend/textures/asphalt_05_diff_1k.jpg'))
            m.node_tree.links.new(tex.outputs[0],m.node_tree.nodes.get('Principled BSDF').inputs['Base Color'])
        else:m.diffuse_color=tuple((i/255)**2.2 for i in bytes.fromhex("827869" if col=="rock_detail" else col))+(1,)
        bs=m.node_tree.nodes.get('Principled BSDF')
        if not uv:bs.inputs['Base Color'].default_value=m.diffuse_color
        bs.inputs['Roughness'].default_value=.85
        mesh.materials.append(m)
    bpy.ops.export_scene.gltf(filepath=str(out/f'arena{index}.glb'),export_yup=True)
    share_pavement(out/f'arena{index}.glb')
    return [X,Z,obstacles,spawns,items]
data=[]
for i in range(3):
    batches=defaultdict(lambda:([],[],[]))
    data.append(build(i))
(out/'maps.gd').write_text('# Generated by tools/arenas.py\nconst DATA = '+json.dumps(data)+'\n')
# Preserve linear OpenGL normals and roughness as unlabelled data channels.
for kind in ['nor_gl','rough']:
    src=root.parent/f'RacingGameAssets/asphalt_05_1k.blend/textures/asphalt_05_{kind}_1k.exr'
    image=bpy.data.images.load(str(src))
    image.colorspace_settings.name='Non-Color'
    assert image.size[0]==1024
    image.pixels[0]
    image.file_format='PNG'
    image.save(filepath=str(out/f"pavement_{kind}.png"))
