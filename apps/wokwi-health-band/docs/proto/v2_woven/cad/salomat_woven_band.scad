// SALOMAT woven magnetic sensor wristband - parametric concept model
// Units: mm. Generic 20 mm woven elastic strap; not an Apple-compatible connector.
$fn=64;
PART = "assembly"; // assembly, pod_base, pod_lid, sensor_retainer, strap_adapter, clasp_slider, strap
// Main parameters
strap_w=22; strap_t=2.8; strap_len=180;
pod_x=48; pod_y=30; pod_z=12;
optical_d=14; window_recess=0.8;
clearance=0.25;

module rr2d(x,y,r){ offset(r=r) square([x-2*r,y-2*r],center=true); }
module rounded_box(x,y,z,r){ linear_extrude(height=z) rr2d(x,y,r); }
module pod_base(){
 difference(){
  union(){
   translate([0,0,0]) rounded_box(pod_x,pod_y,pod_z,5);
   // strap attachment ears at both ends, with 20 mm transverse spring-bar channel
   for(s=[-1,1]) translate([s*(pod_x/2+5),0,3]) cube([12,strap_w+5,6],center=true);
  }
  // hollow cavity, leaves 2 mm floor and 2 mm walls
  translate([0,0,2]) rounded_box(pod_x-4,pod_y-4,pod_z,4);
  // sensor optical port on skin side
  translate([0,0,-0.1]) cylinder(d=optical_d,h=2.5);
  // recessed clear-window seat
  translate([0,0,1.2]) cylinder(d=optical_d+2,h=0.9);
  // screw holes for lid
  for(x=[-18,18],y=[-9,9]) translate([x,y,0]) cylinder(d=2.1,h=pod_z+1);
  // side USB-C service slot
  translate([0,pod_y/2-0.1,7]) cube([10,4,4],center=true);
  // strap springbar bores
  for(s=[-1,1]) translate([s*(pod_x/2+5),0,3]) rotate([90,0,0]) cylinder(d=2.1,h=strap_w+7,center=true);
 }
}
module pod_lid(){
 difference(){
  rounded_box(pod_x-0.5,pod_y-0.5,2,4.5);
  for(x=[-18,18],y=[-9,9]) translate([x,y,-0.1]) cylinder(d=2.2,h=2.3);
 }
}
module sensor_retainer(){
 difference(){
  cylinder(d=optical_d+5,h=1.8);
  translate([0,0,-0.1]) cylinder(d=optical_d+0.3,h=2.1);
 }
}
module strap_adapter(){
 // Generic printable end adapter: 22 mm strap clamp + 20 mm watch-style springbar fork
 difference(){
  union(){
   rounded_box(26,strap_w+4,3,2);
   for(y=[-9,9]) translate([15,y,1.5]) hull(){
    translate([0,0,0]) cylinder(d=5,h=3);
    translate([8,0,0]) cylinder(d=4,h=3);
   }
  }
  // textile strap tunnel
  translate([-1,0,1.5]) cube([18,strap_w+0.5,3.2],center=true);
  // two clamp screw holes
  for(y=[-7,7]) translate([-8,y,-0.1]) cylinder(d=2,h=3.3);
 }
}
module clasp_slider(){
 // sliding keeper / magnetic clasp carrier; magnet pockets are for 8x2 mm magnets
 difference(){
  rounded_box(30,strap_w+5,5,4);
  translate([0,0,1]) cube([21,strap_w+0.8,4.2],center=true);
  for(x=[-9,9]) translate([x,0,2.8]) cylinder(d=8.3,h=2.4);
 }
}
module strap(){
 // Visual strap blank; use a purchased woven elastic strap for actual comfort.
 rounded_box(strap_len,strap_w,strap_t,strap_w/2);
}
module weave_preview(){
 // Low-profile diagonal ribs suggest the woven textile appearance in the reference.
 color([0.015,0.16,0.19]) strap();
 for(i=[-82:5:82]){
  translate([i,0,strap_t]) rotate([0,0,35]) cube([2.1,34,0.65],center=true);
  translate([i+2.5,0,strap_t+0.1]) rotate([0,0,-35]) cube([2.1,34,0.65],center=true);
 }
}
module assembly(){
 // Main pod centered; band extends left/right. Exploded-style clearances are avoided.
 color([0.08,0.09,0.10]) translate([0,0,3]) pod_base();
 color([0.02,0.025,0.03]) translate([0,0,15]) pod_lid();
 // Transparent optical window represented by a clear disc below pod
 color([0.45,0.75,0.82,0.65]) translate([0,0,1.1]) cylinder(d=optical_d,h=0.7);
 color([0.01,0.12,0.15]) translate([-(pod_x/2+strap_len/2-4),0,7]) weave_preview();
 color([0.01,0.12,0.15]) translate([(pod_x/2+strap_len/2-4),0,7]) mirror([1,0,0]) weave_preview();
 for(s=[-1,1]) color([0.05,0.22,0.25]) translate([s*(pod_x/2+5),0,4]) strap_adapter();
 color([0.03,0.035,0.04]) translate([0,0,18]) clasp_slider();
}
if(PART=="assembly") assembly();
else if(PART=="pod_base") pod_base();
else if(PART=="pod_lid") pod_lid();
else if(PART=="sensor_retainer") sensor_retainer();
else if(PART=="strap_adapter") strap_adapter();
else if(PART=="clasp_slider") clasp_slider();
else if(PART=="strap") strap();
