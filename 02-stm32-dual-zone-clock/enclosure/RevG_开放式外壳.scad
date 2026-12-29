// Rev G carrier, 100 x 100 mm. Dimensions in mm.
// PCB enters from the open side, USB is on the positive Y edge.
$fn = 64;

pcb_size = 100;
edge_clearance = 1;
wall = 3;
floor_height = 3;
standoff_height = 5;
height = 14;
corner = 5;
mount_hole = 3.4;
boss_diameter = 9;
mount_inset = 5;
usb_opening = 22;
usb_center_from_pcb_left = 58;

inside = pcb_size + 2 * edge_clearance;
outside = inside + 2 * wall;
pcb_inset = wall + edge_clearance;

module rounded_square(width, radius) {
    translate([radius, radius]) offset(r = radius) square([width - 2 * radius, width - 2 * radius]);
}

module screw_positions() {
    for (x = [pcb_inset + mount_inset, pcb_inset + pcb_size - mount_inset])
        for (y = [pcb_inset + mount_inset, pcb_inset + pcb_size - mount_inset])
            translate([x,y,0]) children();
}

difference() {
    union() {
        linear_extrude(height = height) difference() {
            rounded_square(outside, corner);
            translate([wall, wall]) square([inside,inside]);
        }
        linear_extrude(height = floor_height) rounded_square(outside, corner);
        screw_positions() translate([0,0,floor_height - 0.1])
            cylinder(d = boss_diameter, h = standoff_height + 0.1);
    }

    // Pass-through M3 holes. Screw and nut preserve serviceability.
    screw_positions() translate([0,0,-0.1]) cylinder(d = mount_hole, h = floor_height + standoff_height + 0.3);

    // Open-top USB relief and right-side sensor lead exits.
    translate([pcb_inset + usb_center_from_pcb_left - usb_opening/2, outside-wall-0.4, 6])
        cube([usb_opening, wall+0.8, height]);
    for (y = [74, 79, 84])
        translate([outside-wall-0.4,y,7]) cube([wall+0.8,2.8,height]);
}
