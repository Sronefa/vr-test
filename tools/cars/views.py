# views.py glb outprefix [names...] : renders sides with Cycles
import bpy,sys,math,time
from mathutils import Vector
a=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else sys.argv[1:]
glb,out=a[0],a[1]; want=a[2:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
s=bpy.context.scene
s.render.engine='CYCLES';s.cycles.samples=12;s.cycles.use_denoising=False;s.cycles.max_bounces=3
s.render.resolution_x,s.render.resolution_y=900,600
s.view_settings.view_transform='Standard'
s.render.film_transparent=False
w=bpy.data.worlds.new('w');s.world=w;w.use_nodes=True
w.node_tree.nodes['Background'].inputs[0].default_value=(1,1,1,1);w.node_tree.nodes['Background'].inputs[1].default_value=.75
sun=bpy.data.objects.new('s',bpy.data.lights.new('s','SUN'));sun.data.energy=1.6;sun.rotation_euler=(.6,.3,.5);s.collection.objects.link(sun)
cam=bpy.data.objects.new('c',bpy.data.cameras.new('c'));s.collection.objects.link(cam);s.camera=cam;cam.data.lens=60
pts=[o.matrix_world@Vector(b) for o in bpy.data.objects if o.type=='MESH' for b in o.bound_box]
lo=Vector([min(p[i] for p in pts) for i in range(3)]);hi=Vector([max(p[i] for p in pts) for i in range(3)])
c=(lo+hi)/2;L=max(hi-lo)
V={'px':(1,0,.12),'nx':(-1,0,.12),'py':(0,1,.12),'ny':(0,-1,.12),'top':(0.01,0,1),'q1':(1,1,.45),'q2':(1,-1,.45),'q3':(-1,1,.45),'q4':(-1,-1,.45),'under':(0.01,0,-1)}
for n in (want or V):
    d=Vector(V[n]).normalized();cam.location=c+d*L*2.15
    cam.rotation_euler=(c-cam.location).to_track_quat('-Z','Y').to_euler()
    s.render.filepath=f'{out}_{n}.png';bpy.ops.render.render(write_still=True)
