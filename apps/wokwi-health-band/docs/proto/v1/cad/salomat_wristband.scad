/*
 SALOMAT - sensor-only smart health wristband prototype
 Parametric OpenSCAD source. Units: mm.
 Prototype envelope is sized around a typical ESP32 DevKit V1 (approx. 55 x 28 mm),
 GY-521 MPU6050 (approx. 21 x 16 mm), MAX30102 breakout (approx. 16 x 16 mm),
 and a slim 40 x 30 mm LiPo cell. Verify your exact modules before printing.
*/
$fn = 48;
part = "assembly"; // assembly, base, lid, sensor_bezel, strap_long, strap_short, keeper, test_coupon

// Main enclosure
case_x = 82;
case_y = 48;
case_z = 20;
corner_r = 8;
wall = 2.2;
floor_t = 2.4;
lid_t = 2.2;
inner_x = case_x - 2*wall;
inner_y = case_y - 2*wall;

// Sensor bay (underside)
sensor_x = -27;
sensor_y = 0;
sensor_window = 13.5;
sensor_pocket = 18.5;

// Board mounting: ESP32 footprint and mounting post locations
post_h = 6.2;
post_od = 5.8;
post_hole = 2.2; // pilot for M2 self-tapping screw
esp_posts = [[-24,-10.5],[-24,10.5],[24,-10.5],[24,10.5]];

// Strap attachment
strap_w = 20;
strap_th = 3.2;
bar_d = 3.2;
bar_y = strap_w;

module rounded_box(x,y,z,r) {
    hull() for (sx=[-1,1], sy=[-1,1])
        translate([sx*(x/2-r), sy*(y/2-r), 0]) cylinder(h=z, r=r);
}

module strap_lugs() {
    // Two integrated clevis lugs at each end, with transverse pin holes.
    for (sx=[-1,1]) {
      for (yy=[-7.5,7.5]) {
        translate([sx*(case_x/2-1.0), yy, 4.4])
          rotate([90,0,0]) difference() {
            cylinder(h=5.0, d=7.0, center=true);
            cylinder(h=6.0, d=bar_d, center=true);
          }
      }
    }
}

module base() {
  difference() {
    union() {
      rounded_box(case_x,case_y,case_z,corner_r);
      // Battery rails: nominal 40 x 30 mm slim LiPo sits below the ESP32 board.
      for (yy=[-15,15]) translate([5,yy,floor_t]) cube([40,2,5.5],center=true);
      // Board standoffs; ESP32 board mounts to these using M2 screws.
      for (p=esp_posts)
        translate([p[0],p[1],floor_t]) difference() {
          cylinder(h=post_h,d=post_od);
          translate([0,0,-0.1]) cylinder(h=post_h+0.2,d=post_hole);
        }
      // Sensor board support ring on the underside, projecting 0.8 mm.
      translate([sensor_x,sensor_y,-0.8]) difference() {
        rounded_box(sensor_pocket,sensor_pocket,1.0,3.0);
        translate([0,0,-0.1]) rounded_box(sensor_window+1.0,sensor_window+1.0,1.3,2.0);
      }
      strap_lugs();
    }
    // Main electronics cavity from top, leaving a continuous bottom skin.
    translate([0,0,floor_t]) rounded_box(inner_x,inner_y,case_z-floor_t+0.2,6.0);
    // Lid locating recess around perimeter.
    translate([0,0,case_z-1.0]) rounded_box(inner_x-1.0,inner_y-1.0,1.2,5.5);
    // MAX30102 optical aperture through underside.
    translate([sensor_x,sensor_y,-1.0]) rounded_box(sensor_window,sensor_window,floor_t+2.0,2.0);
    // Sensor module pocket, underside recess.
    translate([sensor_x,sensor_y,-0.01]) rounded_box(sensor_pocket,sensor_pocket,1.2,3.0);
    // USB-C access slot on right side (verify board connector position; enlarge if needed).
    translate([case_x/2-0.2,0,9.0]) rotate([0,90,0]) rounded_box(9.0,11.0,wall+2.0,2.0);
    // Side SOS button opening on left side.
    translate([-case_x/2-0.1,0,10.5]) rotate([0,90,0]) cylinder(h=wall+2.0,d=6.2);
    // Buzzer sound ports on top-side wall.
    for (yy=[-7,-2.5,2.5,7])
      translate([0,case_y/2+0.1,12.5+yy*0.15]) rotate([90,0,0]) cylinder(h=wall+1,d=1.8);
    // Lid screw holes at four corners.
    for (sx=[-1,1], sy=[-1,1])
      translate([sx*(case_x/2-7),sy*(case_y/2-7),case_z-2.8]) cylinder(h=3.2,d=2.0);
  }
}

module lid() {
  difference() {
    union() {
      rounded_box(case_x,case_y,lid_t,corner_r);
      // Inner locating lip
      translate([0,0,-1.0]) difference() {
        rounded_box(inner_x-1.0,inner_y-1.0,1.0,5.5);
        rounded_box(inner_x-1.0-2*wall,inner_y-1.0-2*wall,1.2,4.0);
      }
    }
    for (sx=[-1,1], sy=[-1,1])
      translate([sx*(case_x/2-7),sy*(case_y/2-7),-0.1]) cylinder(h=lid_t+0.2,d=2.4);
    // Small status light aperture (optional LED light pipe)
    translate([case_x/2-14,0,-0.1]) cylinder(h=lid_t+0.2,d=2.5);
  }
}

module sensor_bezel() {
  // Retaining bezel for a clear 13.5 mm optical window; print in black TPU/PETG.
  difference() {
    rounded_box(18.5,18.5,1.6,3.0);
    translate([0,0,-0.1]) rounded_box(13.8,13.8,1.8,2.0);
  }
}

module strap_long() {
  // Long adjustable strap with sizing holes; print flexible TPU.
  difference() {
    union() {
      // Tapered strap body
      hull() {
        translate([0,0,0]) rounded_box(28,strap_w,strap_th,4.0);
        translate([52,0,0]) rounded_box(24,strap_w,strap_th,3.0);
      }
      translate([99,0,0]) rounded_box(76,strap_w,strap_th,3.0);
    }
    // Adjustment holes, 5 mm pitch
    for (x=[42:5:132]) translate([x,0,-0.2]) cylinder(h=strap_th+0.4,d=3.2);
    // Attachment hinge pin hole
    translate([0,0,strap_th/2]) rotate([0,90,0]) cylinder(h=30,d=bar_d,center=true);
  }
}

module strap_short() {
  // Short strap with an integrated simple buckle frame and tang.
  difference() {
    union() {
      hull() {
        translate([0,0,0]) rounded_box(28,strap_w,strap_th,4.0);
        translate([-44,0,0]) rounded_box(52,strap_w,strap_th,3.0);
      }
      // Buckle side rails and crossbar, printed flat as a prototype clasp.
      translate([-75,0,strap_th/2]) cube([18,strap_w,strap_th],center=true);
      translate([-75,0,strap_th/2]) cube([18,3,strap_th],center=true);
    }
    // Buckle window
    translate([-75,0,-0.2]) cube([12,13,strap_th+0.4],center=true);
    // Hinge pin hole
    translate([0,0,strap_th/2]) rotate([0,90,0]) cylinder(h=30,d=bar_d,center=true);
  }
}

module keeper() {
  difference() {
    rounded_box(24,strap_w+1.0,3.0,3.0);
    translate([0,0,-0.1]) rounded_box(20,strap_w-0.5,3.2,2.0);
  }
}

module test_coupon() {
  // Fit-check gauge for the optical aperture and strap pin.
  difference() {
    rounded_box(30,24,2.0,3.0);
    translate([-7,0,-0.1]) cylinder(h=2.2,d=sensor_window);
    translate([8,0,-0.1]) cylinder(h=2.2,d=bar_d);
  }
}

module assembly() {
  color("#263238") base();
  color("#90A4AE") translate([0,0,case_z]) lid();
  color("#111111") translate([sensor_x,sensor_y,-2.4]) sensor_bezel();
  // Schematic strap placement (hinge bars are separate hardware, not printed)
  color("#455A64") translate([case_x/2+3,0,4.5]) rotate([0,0,180]) strap_long();
  color("#455A64") translate([-case_x/2-3,0,4.5]) strap_short();
}

if (part=="base") base();
else if (part=="lid") lid();
else if (part=="sensor_bezel") sensor_bezel();
else if (part=="strap_long") strap_long();
else if (part=="strap_short") strap_short();
else if (part=="keeper") keeper();
else if (part=="test_coupon") test_coupon();
else assembly();
