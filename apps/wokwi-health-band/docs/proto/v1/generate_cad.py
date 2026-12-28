import cadquery as cq
from cadquery import exporters
from pathlib import Path
import trimesh, numpy as np
from PIL import Image, ImageDraw, ImageFont

root=Path('/mnt/data/smart_health_wristband')
step=root/'step'; stl=root/'stl'; preview=root/'preview'; docs=root/'docs'
step.mkdir(exist_ok=True); preview.mkdir(exist_ok=True)

# STEP solids, matching the nominal OpenSCAD envelope.
def rounded_prism(x,y,z,r,z0=0):
    return cq.Workplane('XY').workplane(offset=z0).rect(x,y).extrude(z).edges('|Z').fillet(r)

# Base shell with hollow interior and sensor aperture
base=rounded_prism(82,48,20,8)
inner=rounded_prism(77.6,43.6,18.0,6.0,z0=2.4)
base=base.cut(inner)
# Sensor aperture and shallow underside recess
ap= cq.Workplane('XY').workplane(offset=-0.5).center(-27,0).rect(13.5,13.5).extrude(3.5).edges('|Z').fillet(2.0)
recess=cq.Workplane('XY').workplane(offset=-0.01).center(-27,0).rect(18.5,18.5).extrude(1.3).edges('|Z').fillet(3.0)
base=base.cut(ap).cut(recess)
# Battery rails under the ESP32 board: nominal 40 x 30 mm slim LiPo pocket.
for yy in (-15,15):
    rail=cq.Workplane('XY').workplane(offset=2.4).center(5,yy).box(40,2,5.5,centered=(True,True,False))
    base=base.union(rail)
# Strap clevis lugs; pin axis is across strap width (Y).
for sx in (-1,1):
  for yy in (-7.5,7.5):
    x0 = sx*38.5
    lug=cq.Solid.makeCylinder(3.5,5.0,cq.Vector(x0,yy-2.5,4.4),cq.Vector(0,1,0))
    bore=cq.Solid.makeCylinder(1.6,5.2,cq.Vector(x0,yy-2.6,4.4),cq.Vector(0,1,0))
    base=base.union(cq.Workplane('XY').newObject([lug.cut(bore)]))
# ESP32 mounting standoffs, add within cavity floor
for x in (-24,24):
  for y in (-10.5,10.5):
    post=cq.Workplane('XY').workplane(offset=2.4).center(x,y).circle(2.9).extrude(6.2)
    bore=cq.Workplane('XY').workplane(offset=2.3).center(x,y).circle(1.1).extrude(6.5)
    base=base.union(post.cut(bore))
# Side ports: USB access and SOS button
usb=cq.Workplane('YZ').workplane(offset=39.0).center(0,9).rect(11,9).extrude(5)
sos=cq.Workplane('YZ').workplane(offset=-42).center(0,10.5).circle(3.1).extrude(5)
base=base.cut(usb).cut(sos)
# Lid plate with screw holes and locator rim
lid=rounded_prism(82,48,2.2,8,z0=0)
# locating lip downward from lid plane
lip_outer=rounded_prism(76.6,42.6,1.0,5.5,z0=-1.0)
lip_inner=rounded_prism(72.2,38.2,1.2,4.0,z0=-1.1)
lid=lid.union(lip_outer.cut(lip_inner))
for x in (-34,34):
  for y in (-17,17):
    hole=cq.Workplane('XY').workplane(offset=-1.2).center(x,y).circle(1.2).extrude(3.6)
    lid=lid.cut(hole)
# sensor bezel ring
bezel=rounded_prism(18.5,18.5,1.6,3.0).cut(rounded_prism(13.8,13.8,1.8,2.0,z0=-0.1))
# TPU straps, simple printable bands with attachment pin bore and sizing holes
# long strap
long=rounded_prism(151,20,3.2,3.0).translate((61.5,0,0))
for x in range(42,133,5):
  h=cq.Workplane('XY').workplane(offset=-0.2).center(x,0).circle(1.6).extrude(3.6)
  long=long.cut(h)
# attachment pin bore through the width at the case end
long=long.cut(cq.Solid.makeCylinder(1.6,22,cq.Vector(0,-11,1.6),cq.Vector(0,1,0)))
# short strap + buckle frame simplified
short=rounded_prism(98,20,3.2,3.0).translate((-35,0,0))
frame=rounded_prism(18,20,3.2,3.0).translate((-75,0,0))
window=cq.Workplane('XY').workplane(offset=-0.2).center(-75,0).rect(12,13).extrude(3.6)
short=short.union(frame).cut(window)
short=short.cut(cq.Solid.makeCylinder(1.6,22,cq.Vector(0,-11,1.6),cq.Vector(0,1,0)))
# keeper ring
keeper=rounded_prism(24,21,3.0,3.0).cut(rounded_prism(20,19.5,3.2,2.0,z0=-0.1))
# test coupon
coupon=rounded_prism(30,24,2.0,3.0)
coupon=coupon.cut(cq.Workplane('XY').workplane(offset=-0.1).center(-7,0).circle(6.75).extrude(2.2))
coupon=coupon.cut(cq.Workplane('XY').workplane(offset=-0.1).center(8,0).circle(1.6).extrude(2.2))

solids={'base':base,'lid':lid,'sensor_bezel':bezel,'strap_long':long,'strap_short':short,'keeper':keeper,'test_coupon':coupon}
for name,obj in solids.items():
    exporters.export(obj, str(step/f'{name}.step'))
    # ensure STEP solid also has matching STL, replace earlier SCAD STL with CQ mesh for STEP parity
    exporters.export(obj, str(stl/f'{name}_stepmesh.stl'), tolerance=0.12, angularTolerance=0.12)

# create a GLB assembly scene from meshes positioned in an exploded layout
scene=trimesh.Scene()
placements={
 'base':(0,0,0), 'lid':(0,0,29), 'sensor_bezel':(-27,0,-4),
 'strap_long':(75,0,7), 'strap_short':(-75,0,7), 'keeper':(0,34,8), 'test_coupon':(0,-38,5)
}
palette={'base':'#344b55','lid':'#9aaeb5','sensor_bezel':'#151b1e','strap_long':'#668078','strap_short':'#668078','keeper':'#a9b9b1','test_coupon':'#d4a45b'}
for name,obj in solids.items():
    mesh=trimesh.load(stl/f'{name}_stepmesh.stl',force='mesh')
    mesh.apply_translation(placements[name])
    scene.add_geometry(mesh, node_name=name, geom_name=name)
scene.export(preview/'exploded_assembly.glb')
scene.export(preview/'exploded_assembly.obj')

# Isometric schematic preview using matplotlib (separate visual reference, not CAD source)
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d.art3d import Poly3DCollection
fig=plt.figure(figsize=(14,8),dpi=160)
ax=fig.add_subplot(111,projection='3d')
palette={'base':'#344b55','lid':'#9aaeb5','sensor_bezel':'#151b1e','strap_long':'#668078','strap_short':'#668078','keeper':'#a9b9b1','test_coupon':'#d4a45b'}
for name,obj in solids.items():
    mesh=trimesh.load(stl/f'{name}_stepmesh.stl',force='mesh')
    mesh.apply_translation(placements[name])
    # downsample faces for quick plotting
    faces=mesh.faces
    if len(faces)>3500: faces=faces[::max(1,len(faces)//3500)]
    poly=Poly3DCollection(mesh.vertices[faces],facecolors=palette[name],edgecolors='#263238',linewidths=0.025,alpha=1.0)
    ax.add_collection3d(poly)
ax.set_xlim(-230,230); ax.set_ylim(-75,75); ax.set_zlim(-12,52)
ax.set_box_aspect((460,150,64)); ax.view_init(elev=24,azim=-58)
ax.set_axis_off(); ax.set_title('SALOMAT | Sensor-only wristband — exploded prototype CAD',pad=18)
fig.tight_layout(); fig.savefig(preview/'exploded_assembly.png',bbox_inches='tight'); plt.close(fig)

# Simple dimensioned top-view drawing as SVG
svg='''<svg xmlns="http://www.w3.org/2000/svg" width="1100" height="700" viewBox="0 0 1100 700">
<rect width="100%" height="100%" fill="#f7f9fb"/><text x="50" y="55" font-family="Arial" font-size="28" font-weight="bold" fill="#18313b">SALOMAT — Sensor-only wristband / top view</text>
<rect x="330" y="170" width="440" height="258" rx="48" fill="#263b45" stroke="#10242d" stroke-width="5"/>
<rect x="425" y="255" width="250" height="88" rx="18" fill="#d9e4e8" stroke="#526b75" stroke-width="3"/><text x="550" y="305" text-anchor="middle" font-family="Arial" font-size="20" fill="#18313b">Internal electronics cavity</text>
<rect x="350" y="270" width="72" height="72" rx="12" fill="#10191d" stroke="#8ca4ad" stroke-width="3"/><text x="386" y="365" text-anchor="middle" font-family="Arial" font-size="15" fill="#18313b">Sensor</text>
<path d="M330 250 L235 250 L235 348 L330 348" fill="none" stroke="#263b45" stroke-width="20" stroke-linecap="round"/><path d="M770 250 L865 250 L865 348 L770 348" fill="none" stroke="#263b45" stroke-width="20" stroke-linecap="round"/>
<line x1="330" y1="470" x2="770" y2="470" stroke="#d14d4d" stroke-width="2"/><line x1="330" y1="458" x2="330" y2="482" stroke="#d14d4d" stroke-width="2"/><line x1="770" y1="458" x2="770" y2="482" stroke="#d14d4d" stroke-width="2"/><text x="550" y="500" text-anchor="middle" font-family="Arial" font-size="19" fill="#a33333">82 mm enclosure length</text>
<line x1="800" y1="170" x2="800" y2="428" stroke="#d14d4d" stroke-width="2"/><line x1="788" y1="170" x2="812" y2="170" stroke="#d14d4d" stroke-width="2"/><line x1="788" y1="428" x2="812" y2="428" stroke="#d14d4d" stroke-width="2"/><text x="830" y="305" font-family="Arial" font-size="19" fill="#a33333">48 mm</text>
<text x="50" y="590" font-family="Arial" font-size="17" fill="#405861">Prototype envelope: 82 × 48 × 18 mm • Strap width: 20 mm • No display</text><text x="50" y="625" font-family="Arial" font-size="15" fill="#687d85">Illustrative layout only. Confirm exact component and battery dimensions before final print.</text></svg>'''
(preview/'top_view_dimension.svg').write_text(svg)
print('STEP, STL mesh exports, GLB/OBJ, and preview generated.')
# Export an exploded assembly STEP and STL as convenient interchange files.
assy=cq.Assembly(name='SALOMAT_sensor_wristband_exploded')
for name,obj in solids.items():
    x,y,z=placements[name]
    assy.add(obj, name=name, loc=cq.Location(cq.Vector(x,y,z)))
assy.save(str(step/'exploded_assembly.step'))
all_mesh=[]
for name in solids:
    m=trimesh.load(stl/f'{name}_stepmesh.stl',force='mesh')
    m.apply_translation(placements[name]); all_mesh.append(m)
trimesh.util.concatenate(all_mesh).export(stl/'exploded_assembly.stl')
# Make the STEP-derived STL meshes the canonical individually named exports.
for name in solids:
    (stl/f'{name}_stepmesh.stl').replace(stl/f'{name}.stl')
