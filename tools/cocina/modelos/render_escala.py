import sys, os, math
import bpy
from mathutils import Vector
OUT='/home/claude/cocina/out7'
TIPO=os.environ.get('TIPO','Tamales')
bpy.ops.wm.read_factory_settings(use_empty=True)
sc=bpy.context.scene; col=sc.collection
TIPOS=['Tamales','Atole','Caldo','Guisado','Tacos','Elotes','AguaChia','AguaTuna']
def cargar(ruta, dx, tipo):
    antes=set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=ruta)
    nuevos=[o for o in bpy.data.objects if o not in antes]
    for o in nuevos:
        base=o.name.split('.')[0]
        otro=[t for t in TIPOS if base.endswith('_'+t) and t!=tipo]
        if otro or o.type!='MESH':
            if o.type=='MESH': bpy.data.objects.remove(o)
            continue
    bpy.context.view_layer.update()
    ms=[o for o in bpy.data.objects if o not in antes and o.type=='MESH']
    bb=[o.matrix_world@Vector(c) for o in ms for c in o.bound_box]
    cx=(min(v.x for v in bb)+max(v.x for v in bb))/2
    for o in ms:
        mw=o.matrix_world.copy(); o.parent=None; o.matrix_world=mw; o.location.x+=dx-cx
    bpy.context.view_layer.update()
    return min(v.y for v in bb)
def persona(x,y,nombre):
    m=bpy.data.materials.new(nombre); m.use_nodes=True
    m.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.15,0.35,0.85,1)
    # Roblox R15 ~5.2 studs
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,0.0+1.0)); p=bpy.context.object; p.scale=(1.0,0.5,2.0); p.data.materials.append(m)
    bpy.ops.mesh.primitive_cube_add(size=1,location=(x,y,2.0+1.0)); t=bpy.context.object; t.scale=(2.0,1.0,2.0); t.data.materials.append(m)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.6,location=(x,y,4.6)); h=bpy.context.object; h.data.materials.append(m)
piso=bpy.data.materials.new('Piso'); piso.use_nodes=True
piso.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value=(0.36,0.3,0.22,1)
bpy.ops.mesh.primitive_plane_add(size=600,location=(0,0,0)); bpy.context.object.data.materials.append(piso)
w=bpy.data.worlds.new('W'); sc.world=w; w.use_nodes=True
w.node_tree.nodes['Background'].inputs['Color'].default_value=(0.55,0.62,0.75,1); w.node_tree.nodes['Background'].inputs['Strength'].default_value=0.7
sun=bpy.data.objects.new('Sol',bpy.data.lights.new('Sol','SUN')); col.objects.link(sun)
sun.data.energy=3.0; sun.rotation_euler=(math.radians(40),0,math.radians(-35))
sc.render.engine='CYCLES'; sc.cycles.device='CPU'; sc.cycles.samples=16; sc.cycles.use_denoising=True
sc.view_settings.view_transform='AgX'
cam=bpy.data.objects.new('Cam',bpy.data.cameras.new('Cam')); col.objects.link(cam); sc.camera=cam
chico=TIPO in ('AguaChia','AguaTuna')
g='Puesto_Chico.glb' if chico else 'Puesto_Comida.glb'
v_antes='/mnt/project-files/cocina/v6/'+g if chico else '/mnt/project-files/cocina/v5/'+g
sep=10 if chico else 17
ya=cargar(v_antes,-sep,TIPO); yb=cargar('/home/claude/cocina/glb7/'+g,sep,TIPO)
# personas bajo el toldo del comedor (frente = -Y en blender tras importar? glTF -Z roblox -> +Y blender)
xs=[o for o in bpy.data.objects if o.type=='MESH' and o.name.startswith('Estructura')]
for o in xs:
    bb=[o.matrix_world@Vector(c) for c in o.bound_box]
    print('BB',o.name,min(v.x for v in bb),max(v.x for v in bb),min(v.y for v in bb),max(v.y for v in bb),max(v.z for v in bb))
fy=float(os.environ.get('FY','6'))
persona(-sep+1,ya+fy,'P1'); persona(sep+1,yb+fy*1.3,'P2')
sc.render.resolution_x,sc.render.resolution_y=1400,720
d=float(os.environ.get('D','70'))
cam.location=(0,-d*0.9,d*0.3); cam.data.lens=35
look=Vector((0,0,6)); cam.rotation_euler=(look-cam.location).to_track_quat('-Z','Y').to_euler()
sc.render.filepath=f'{OUT}/escala_{TIPO}.png'; bpy.ops.render.render(write_still=True)
