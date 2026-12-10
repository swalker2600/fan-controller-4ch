/*
	hdbox-utils.scad - helper modules/functions used by HDHingeBox.scad

	These were extracted from my general purpose library so the box builder
	works on its own.  Behaviour is unchanged from the original versions.

	copyright 2026 by steve walker
	released under the GNU GPL v3
*/

// ---------------------------------------------------------------
// functions
// ---------------------------------------------------------------

// distance between mounting holes for common fan sizes
function fanHoleSpacing(size) =
	(size == 140) ? 124.5 :
	(size == 120) ? 105 :
	(size == 100) ? 80 :
	(size == 92)  ? 82.5 :
	(size == 80)  ? 71.5 :
	(size == 60)  ? 50 :
	(size == 50)  ? 40 : 999;

// ---------------------------------------------------------------
// holes - 1, 2 or 4 holes in a width x depth rectangle pattern
//   width only      -> 2 holes side by side
//   depth only      -> 2 holes front to back
//   width and depth -> 4 holes
//   neither         -> 1 hole at the center
// ---------------------------------------------------------------
module holes(width=0, depth=0, height=100, size=3.5, countersunk=0,
             spin=0, rotatehole=0, fn=60, taper=false, center=true) {
	rotate([0,0,spin])
		for(x=(width) ? [-width/2, width/2] : [0])
		for(y=(depth) ? [-depth/2, depth/2] : [0])
			translate([x,y,0]) {
				rotate([0,0,rotatehole])
					if(!taper)
						cylinder(h=height,d=size,center=center,$fn=fn);
					else
						cylinder(h=height,d2=size,d1=size-taper,center=center,$fn=fn);

				if(countersunk > 0 && taper)
					translate([0,0,-height/2])
						cylinder(h=countersunk/2,d2=size,d1=size+countersunk,center=center,$fn=fn);

				if(countersunk > 0 && !taper) {
					translate([0,0,height/2])
						cylinder(h=countersunk,d=size+countersunk,center=center,$fn=fn);
					translate([0,0,-height/2])
						cylinder(h=countersunk,d=size+countersunk,center=center,$fn=fn);
				}
			}
}

// ---------------------------------------------------------------
// arch - extruded arc segment (elliptical if r1 != r2)
// ---------------------------------------------------------------
module arch(a=180,sa=0,r1,r2,h,t=2,flip=0,spin=0,center=false) {
	translate([0,0,(center) ? -h/2 : 0])
		rotate([0,0,spin])
			linear_extrude(h)
				mirror([0,(flip) ? 1 : 0,0])
					polygon(points=[
						for(theta=sa; theta<=a; theta=theta+$fa)
							[r1*cos(theta), r2*sin(theta)],
						for(theta=a; theta>=sa; theta=theta-$fa)
							[(r1-t)*cos(theta), (r2-t)*sin(theta)],
						[r1*cos(a), 0],
					]);
}

// ---------------------------------------------------------------
// roundedCube - cube with rounded vertical edges
// ---------------------------------------------------------------
module roundedCube(size,radius=1,center=true) {
	seg = ($fn) ? 360/$fn : $fa;
	wmr = size[0] - radius*2;
	dmr = size[1] - radius*2;

	points = [
		for(a=[0:seg:90])    [ wmr/2+cos(a)*radius,  dmr/2+sin(a)*radius],
		for(a=[90:seg:180])  [-wmr/2+cos(a)*radius,  dmr/2+sin(a)*radius],
		for(a=[180:seg:270]) [-wmr/2+cos(a)*radius, -dmr/2+sin(a)*radius],
		for(a=[270:seg:360]) [ wmr/2+cos(a)*radius, -dmr/2+sin(a)*radius],
	];

	linear_extrude(size[2],center=center)
		polygon(points);
}

// ---------------------------------------------------------------
// chamfer - ring cutter used to chamfer a cylinder edge
// ---------------------------------------------------------------
module chamfer(r,c) {
	if(r > 0 && c > 0)
		translate([0,0,-c])
			rotate_extrude(angle=360)
				translate([r-c,0,0])
					difference() {
						square(c+0.1);
						circle(c,$fn=4);
					}
}

// ---------------------------------------------------------------
// ccylinder - cylinder with chamfered top and/or bottom edge
// ---------------------------------------------------------------
module ccylinder(h,r,d,chamfer=0.1,top=true,bottom=true,center=true) {
	radius = (r) ? r : d/2;

	difference() {
		cylinder(h=h,r=radius,center=center);

		if(bottom)
			translate([0,0,(center) ? -h/2 : 0])
				rotate([0,180,0])
					chamfer(radius,chamfer);
		if(top)
			translate([0,0,(center) ? h/2 : h])
				chamfer(radius,chamfer);
	}
}

// ---------------------------------------------------------------
// roundedBox - open (or closed) box with rounded, chamfered corners
//   dims     - [w,d,h] (inside size unless outside=true)
//   radius   - outside corner radius (or give iradius instead)
//   ws       - wall size
//   bottom   - floor thickness (0 = no floor)
//   top      - ceiling thickness (0 = open top)
// ---------------------------------------------------------------
module roundedBox(dims,center=true,radius=undef,iradius=undef,ws=2,outside=false,
                  bottom=0,top=0,chamfer=0.5,ichamfer=0.5,chamfertop=true,chamferbottom=true) {
	w = (outside) ? dims[0] : dims[0] + ws*2;
	d = (outside) ? dims[1] : dims[1] + ws*2;
	h = dims[2];

	assert(!(radius && iradius),"can not define radius and iradius");

	ir = (radius) ? radius-ws-ichamfer : iradius + ichamfer;
	or = ir + ws;

	translate([0,0,(center) ? 0 : h/2])
		difference() {
			hull()
				for(x=[-1,1], y=[-1,1])
					translate([x*(w/2-or), y*(d/2-or), 0])
						ccylinder(h=h,r=or,center=true,chamfer=chamfer,top=chamfertop,bottom=chamferbottom);

			translate([0,0,bottom/2-top/2])
				hull()
					for(x=[-1,1], y=[-1,1])
						translate([x*(w/2-or), y*(d/2-or), (top == 0) ? 1/2 : -0.001])
							ccylinder(h=(h-top-bottom) + ((top == 0) ? 1 : 0), r=ir, center=true,
							          chamfer=(bottom) ? ichamfer : 0, top=false, bottom=chamferbottom);
		}
}
