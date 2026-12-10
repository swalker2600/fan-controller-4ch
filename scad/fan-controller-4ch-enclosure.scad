include <lib/hdbox-utils.scad>  // from https://github.com/swalker2600/HDHingeBox
//$fs = 0.5;
$fn=30;

/*
HD Project Box Builder
copyright 2026 by steve walker
released under the GNU v3 open source license

see the bottom of this file for details
*/

/* display/build options */
inplace = false;
showtop = true;
showBase = true;
showBasePlate = false;
showButtons = true;  



/* major options */
hinges 					= true;
magHoles 				= true;
//screwHoles 			= (magHoles) ? false : true;
//supports 				= (screwHoles) ? true : false;  
//taperedSupports = (magHoles) ? true : false;
screwHoles = false;
supports = false;
taperedSupports = true;
lipHeight = 0;	// rain tight lip/seal around top edges
rims = true; // make rim around open end to stiffen it

if(hinges)
	assert(hinges && lipHeight == 0,"hinges and lips not compatable");

basePlate				= false; //put all base/bottom addons onto a 1mm drop in plate

/* example of a hinged box with angled top 
	magHoles 				= true;
	hinges 					= true;
	angle= 10;
*/

/* example of a flat box with screw down top 
	magHoles 				= false;
	hinges 					= false;
	angle= 0;
}
*/

/* parameters */

angle= 0;
width = 115;
depth = 60;
topHeight =15;
baseHeight =30;
height = topHeight+baseHeight;
iradius = 3;
chamfer=0.5;
ichamfer=0.5;
numHinges = 2;
hingeBore = 3;
hingeDia = hingeBore*2.5;
hingeWidth = 25/3; // set to what ever screw size you plan on using
magDia = 6; // set to what ever size magents you plan on using
supportBore = (magHoles) ? magDia : 2.8;
supportWS = 1.2;
supportDia = supportBore+supportWS*2;
supportRadius = supportDia/2;  // just an internal helper so ignore
supportShift = 0;

// how far from outside edge to shift support 
supportCollar = 8;  
// non-tapered support

ws = 1.2;
radius = iradius+ichamfer+ws;
ir = radius-ws-ichamfer;
or = ir + ws;

if(supportRadius > ir)
	echo("WARNING");
	
/* if you want to make a test part just put it in the middle and set these to the size of the test part.  This just makes an intersection of the width/depth/height from center. */
testPart = false;

testWidth = (testPart) ? 80 : width*2;
testDepth = (testPart) ? 60 : depth*2;
testHeight = (testPart) ? 999 : (topHeight+baseHeight)*2;

topThickness = 2;
bottomThickness = 1.2;

// button defaults
buttonAngle = 25; // smaller angles means less gap and harder to print in place
buttonSize = 15; // the bottom/larger end diameter
buttonSides = 4; // how many sides of button shape ie 4 = square, 30 = roundish
buttonSwitchWidth = 7;  // most microswitches are 6x6 so 7 leaves wiggle room
buttonSwitchHeight = 7; // 6-7 lets 6x6x5 micro switches fit will some wiggle room
buttonOffset = 3.0; // offset of button top (how high button sticks up)
buttonEFoot = 0.2; // enlarge frame hole to help with elephant foot

totalDepth = depth+(radius-iradius)*2+hingeDia/2;
slope = tan(angle/2) * totalDepth; 

// these are the constant rotate/translate's applied to box

rottopInplace = [-angle,180,0];
rottopPrint = [0,0,0];
trtopInplace = [0,-depth/2-ws-hingeDia/2,-topHeight];
trtopPrint = 	[		
							(width > depth) ? 0 : width+ws*2+5,
							(width > depth) ? depth/2+hingeDia/2 + ws : -depth/2-ws-hingeDia/2 ,
							0
							];

// just some checks to make sure everything still fits
//echo("base clearance",baseHeight-slope-bottomThickness);
//echo("top clearance",topHeight-slope-topThickness);

assert(baseHeight-slope > bottomThickness,"angle too sharp for baseHeight");
assert(topHeight >= topThickness, "topHeight must be >= topThickness");
assert(topHeight-slope > topThickness,"angle too sharp for topHeight");

if(showBasePlate)
	assert(showBasePlate && basePlate,"Can not show basePlate if there isn't a basePlate");

// cutout/addon constaints

// enable flags
disable = 0;
enable = 1;
debug = 2;

/*
side flags

We are making two 5 sided boxes and putting them together with a hinge to make one six sided box.  I used the strings "top" and "base" to label the two main boxes and I used these number defines to label the 5 sides of each box.  By using a string type for one and a interger type for the other it prevents mixing the two in my tiny mind. In other words, there are parts: top/base and sides: top/bottom,front,back,left,right.

There is no real top side, because it's just a hole. So I alais top to bottom because I like to call the bottom of the "top" top and the bottom of the "base" bottom.


These defines are in order for use in the translate / rotate arrays so don't change their numbers.

For example, to rotate/translate something for the Left side you would use:

rotate(rot[sLeft])
or
translate(pos[sLeft])

Note the pos/rot arrays are inside the locate module because the pos[] needs the current height which is different depending if it's a top or base.

*/

sBottom = 0;
sTop = sBottom;
sFront = 1;
sBack = 2;
sLeft = 3;
sRight = 4;


/*
debug new modules by setting testAllSides to enable and calling the new module from the testModule module.  All modules should work on all sides. Use this to test them on all sides at the same time.
 
The cutouts ararry is where you add cutouts to the box
The following array has the following items:

enable - enable/disable/debug
part - "top", "bottom" or "extra" (soon)
side - one of the sSide defines (sTop,sFront,ect)
x - translate in x pos
y - translate in y pos

note there is no z translate.  All modules are centered on the wall by default.  Each module can translate([0,0,(-)ws/2]) to choose inside/outside of box to cutout. This allows all modules to be used on all sides without changes.

rotate - rotate cutout on z 
name - the cutout module name
args - an array of module specific arguments
*/

testAllSides = disable;

/* 
This is just a layout helper varible I use in the cutout/addon arrays to keep everything in sync.
*/

span=70;

cutouts = [ 
[testAllSides,"top",sTop,0,0,0,"testModule"],

[testAllSides,"top",sFront,0,-10,0,"testModule"],
[testAllSides,"top",sBack,0,-10,0,"testModule"],

[testAllSides,"top",sLeft,0,-5,0,"testModule"],
[testAllSides,"top",sRight,0,-5,0,"testModule"],

[testAllSides,"base",sTop,0,-10,0,"testModule"],

[testAllSides,"base",sFront,0,-10,0,"testModule"],
[testAllSides,"base",sBack,0,-5,0,"testModule"],

[testAllSides,"base",sLeft,0,-5,0,"testModule"],
[testAllSides,"base",sRight,0,-5,0,"testModule"],

/* some examples:

[disable,"top",sTop,-width/2+20,0,0,"displayEncoder"],
[disable,"base",sBack,0,-baseHeight/2+bottomThickness+2+5.3,0,"usbc",[true]],
[disable,"base",sBack,0,2,90,"powerButton"],
[disable,"base",sFront,10,-5,0,"usbc"],
[disable,"base",sFront,-10,-5,0,"usbc"],
[disable,"top",sTop,0,-20,0,"cylinder",[40,4]],
[enable,"top",sTop,0,30,0,"display242"],
[disable,"top",sTop,span/2,-15,0,"button",[2,2,1,1,6]],
[disable,"top",sTop,span/2-24,-8,0,"write",["3.3V",5,true]],
*/
[enable,"top",sTop,-width/2+24,9,0,"display13"],

[enable,"top",sTop,-width/2+24,-depth/2+10,0,"holes",[12,18]],
[disable,"top",sTop,0,0,0,"display-encoder"],
[disable,"top",sTop,0,-10,0,"cylinder",[ 7,99]],
[disable,"top",sTop,0,-10,0,"holes",[ 7,45]],

[disable,"base",sBack,-30,0,0,"xt60-female"],
[disable,"base",sBack,0,0,0,"xt60-male"],
[disable,"base",sLeft,0,ws,0,"cube",[2,baseHeight,10]],
[enable,"top",sRight,11,-1,0,"cube",[25,7,21]],

// fan hole/mounts

[disable,"top",sTop,0,0,0,"holes",[4.5,fanHoleSpacing(80),fanHoleSpacing(80)]],
[disable,"top",sTop,0,0,0,"cylinder",[75,4]],

//[enable,"top",sTop,0,0,0,"lidlip"],
//[enable,"base",sTop,0,0,0,"lidlip"],

// xt60 ports for power
for(x=[0]) 
	[enable,"base",sBack,x,0,0,"xt60-male"],

// labels for xt60 ports
for(x=[-2:2]) 
	[enable,"base",sBack,width/5*x,-11,0,"write",[
	(x==0) ? "PWR" : 
	(x<0) ? str(x+3) :
	(x>0) ? str(x+2) : "x" ,5,true]],


//back wire slots
for(x=[-2:2])
	[enable,"base",sBack,(x!=0) ? width/5*x : -500,-2,90,"usbc"],
	
//front vents
for(x=[-width/2+10:10:width/2-10])
	[disable,"base",sFront,x,-8,90,"usbc"],
	
//side vents
for(x=[-depth/2+10:10:depth/2-10])
	[disable,"base",sLeft,-x,-8,90,"usbc"],
for(x=[-depth/2+10:10:depth/2-10])
	[disable,"base",sRight,-x,-8,90,"usbc"],
];


// test new Addon on all sides
testAllSidesAO = disable;

addons = [ 
[testAllSidesAO,"top",sTop,0,0,0,"testModule"],

[testAllSidesAO,"top",sFront,0,0,0,"testModule"],
[testAllSidesAO,"top",sBack,0,0,0,"testModule"],

[testAllSidesAO,"top",sLeft,0,0,0,"testModule"],
[testAllSidesAO,"top",sRight,0,0,0,"testModule"],

[testAllSidesAO,"base",sTop,0,0,0,"testModule"],

[testAllSidesAO,"base",sFront,0,0,0,"testModule"],
[testAllSidesAO,"base",sBack,0,0,0,"testModule"],

[testAllSidesAO,"base",sLeft,0,0,0,"testModule"],
[testAllSidesAO,"base",sRight,0,0,0,"testModule"],

[disable,"base",sBottom,0,depth/2-1,0,"standoffs",[4,2.8,15.8]], // usb-c female red board
[disable,"base",sBottom,-width/2+32,-depth/2+20,0,"pushcage",["relay-h/low"]],
[disable,"base",sBottom,width/2-32,-depth/2+20,0,"pushcage",["relay-h/low"]],

// you can add stiffing rims anywhere
[false,"base",sBottom,0,0,0,"rim",[2,baseHeight] ],
[false,"top",sBottom,0,0,0,"rim",[2,topHeight]],

//button standoffs
[disable,"top",sTop,-span/2,-15,0,"standoffs",[2,2.8,44.5,32]],
[disable,"top",sTop,span/2,-15,0,"standoffs",[2,2.8,44.5,32]],



[disable,"base",sBottom,0,-20,90,"pushcage",["esp32-s3"]],

[disable,"base",sBottom,0,depth/2-30,0,"pushcage",["mini560-3.3"]],


// cages for switch modules
for(x=[-1.5:1.5])
for(y=[0])
	[disable,"base",sBottom,x*35,y*30-20,90,"pushcage",["greenswitch"]],


];

/*
	Presets for the twistCage and pushCage modules.
	
	You can specifiy them by name or array index number.
	
	You can add your own by just adding onto this array.
	
	Format:
	unique part name, width, depth, thickness of circuit board
	["name",w,d,thickness],
	
	To add one to your box add something like this to your addons:
[enable,"base",sBottom,0,depth/2-40,0,"pushcage",["esp32-s3"]],

*/

// presets for the cage modules

parts = [
["cccv-5a",51.23,26.21,1.54],
["mini560-3.3", 30.02,18.48,1.65],
["relay-h/low",50.25,26.0,1.1],
["ac-transformer-lm358",51.78,21.77,1.56],
["esp32-s3",57.10,28.06,1.60],  // twistCage only
["esp32-c3",50.95,20.98,1.07],
["promicro-usbc",37,18.21,1.12],
["h-bridge-dual",21.04,18.2,1.54],
["ina226",21.2,21.2,1.61],
["ina228",25.3,21.66,1.66],
["ads1256",60.09,35.00,1.6],
["mswitch",34.10,17.1,1.2],
["greenswitch",46.5,26,1.2],

];

/* 
possible values for top:

0 = base
1 = top/lid
2 = base floor plate                        

*/

pBase = 0;
pTop = 1;
pPlate = 2;

if(showtop)
	rotate((inplace) ? rottopInplace : rottopPrint)
		translate((inplace) ? trtopInplace: trtopPrint)		
			process(top=pTop);
			
			
if(showBase)	
	translate([0,-depth/2-ws-hingeDia/2, (inplace) ? -baseHeight:0])
		process(top=pBase);

if(showBasePlate)	
	translate([0,-depth/2-ws-hingeDia/2,(inplace) ? -baseHeight+0.001:bottomThickness+1])
		process(top=pPlate);
		
module process(top) {
	height = (top) ? topHeight : baseHeight;
	
	intersection() {
		roundedCube([testWidth,testDepth,testHeight],center=true);
		
		difference() {
			union() {
				if(top == pPlate) { // basePlate
					roundedCube([width-ichamfer-1,depth-ichamfer-1,1],radius=iradius,center=true);					
					
					translate([0,0,-bottomThickness/2-1/2])
						customAddons(top=0,bottomOnly=true);
				} else {
					boxHalf(top=top);
					boxHinges(top=top);
					
					if(basePlate == false || top==pTop)
						customAddons(top=top);	
					
					if(taperedSupports)
						taperedSupports(top=top);		
						
					if(supports)
						supports(top=top);
					
					if(rims)
						aoRim(thickness=ws,top=top,height=height-( (top) ? 0:lipHeight));	
				} // end if/else
			} // end union
			
			if(top != pPlate) {
				if(magHoles)
					magHoles(top=top);
					
				if(screwHoles)
					screwHoles(top=top);
					
				customCutouts(top=top);
				
				if(lipHeight)
					coLidLip(ws=ws,top);	
			}
		}
	} // end intersection
}
// cutouts



// [enable,part,side,width,depth,moduleName,args]
indexEnable = 0;
indexPart = 1;
indexSide = 2;
indexWidth = 3;
indexDepth = 4;
indexRotate = 5;
indexModule = 6;
indexArgs = 7;

/*
Custom modules

This is where you use pre-made modules to cutout holes for things like
displays, connectors, vents, etc...

This is the workflow to create a new module:
1. enable all the testModule cutouts (ie. set testAllSides=enable above)
2. write you cutout module from a top down/centered perspective
3. call your new module from inside the testModule
4. when you are happy with it, and confirmed it works for all sides for both
the base and the top/top add it to the list inside customCutouts and/or customAddons

Custom addons

This works like custom cutouts, but it unions() modules instead of difference() them.
*/

// helper function to rotate & tanslate for given side
module locate(array,ws,top=0,s,i) {
	height = (top) ? topHeight : baseHeight;
	
	// position to translate for each side
	pos = [ [0,0,0], 
					[0,-depth/2-ws,height/2],
					[0,depth/2+ws,height/2],
					[-width/2-ws,0,height/2],
					[width/2+ws,0,height/2] ];
	
	/*
		We have two rotation stages for each side.  Each cutout/addon module is rotated according to the side it's being placed on.
	*/

	rot = [ 	[0,0,0], [90,0,180],[90,0,0],	[0,90,0],[0,-90,0] ];
	rot2 = [ 	[0,0,0], [0,0,0],		[0,0,0],	[90,0,0],[90,0,0] ];

	// the top side is just air since we are building two 5 sided boxes
	// the top of our finished box is really the bottom of the top
	
	translate(pos[s])
		translate( [
			(s == sLeft || s == sRight) ? 0 : array[i][indexWidth],
			
			(s == 0) ? array[i][indexDepth]: 
			(s == sLeft || s == sRight) ? array[i][indexWidth] : 0,
			
			(s == 0) ? 0: array[i][indexDepth]
		])
			rotate( rot2[s] )
				rotate( rot[s] ) 
					rotate( [ 0,0,array[i][indexRotate] ])
						children();
}

module customCutouts(top=0) {
	// thickness (ws) for each side
	thickness = [ (top) ? topThickness : bottomThickness, ws,ws,ws,ws];

	for(i=[0:len(cutouts)-1]) {
		args = cutouts[i][indexArgs];
		
		if(cutouts[i][indexEnable]) {
			echo("enabled:",cutouts[i][6]);
			echo("part:",cutouts[i][indexPart]);
			echo("top:",top);
		}	
		
		if(cutouts[i][indexEnable])
		if( (cutouts[i][indexPart] == "top" && top==1) || (cutouts[i][indexPart] == "base" && top==0) ) 
		{ 
			s = cutouts[i][indexSide];
			echo("cutting out",cutouts[i][indexModule]);
			locate(cutouts,ws,top,s,i) {													
							if(cutouts[i][indexModule] == "testModule")
								if(cutouts[i][indexEnable] == debug)
									%coTestModule(ws=thickness[s]);
								else
									coTestModule(ws=thickness[s]);
								
							if(cutouts[i][indexModule] == "display-encoder")
								if(cutouts[i][indexEnable] == debug)
									%coDisplayEncoder(ws=thickness[s]);
								else
									coDisplayEncoder(ws=thickness[s]);
									
							if(cutouts[i][indexModule] == "halo")
								if(cutouts[i][indexEnable] == debug)
									%coHalo(ws=thickness[s],w=args[0],d=args[1]);
								else
									coHalo(ws=thickness[s]);	
									
							if(cutouts[i][indexModule] == "knockout")
								if(cutouts[i][indexEnable] == debug)
									%coKnockout(ws=thickness[s],rect=[args[0],args[1]],halo=args[2],spin=args[3],holes=args[4],hsize=args[5]);
								else
									coKnockout(ws=thickness[s],rect=[args[0],args[1]],halo=args[2],spin=args[3],holes=args[4],hsize=args[5]);
							
							if(cutouts[i][indexModule] == "slots")
								if(cutouts[i][indexEnable] == debug)
									%coSlots(ws=thickness[s],dia=args[0],length=args[1],count=args[2],vertical=args[3]);
								else
									coSlots(ws=thickness[s],dia=args[0],length=args[1],count=args[2],vertical=args[3]);		
								
							//xtNewKnockoutMale(ws=ws);
							if(cutouts[i][indexModule] == "xt60-male")
								if(cutouts[i][indexEnable] == debug)
									%coXt60Male(ws=thickness[s]);
								else
									coXt60Male(ws=thickness[s]);		
									
							//xtNewKnockoutFemale(ws=ws);
							if(cutouts[i][indexModule] == "xt60-female")
								if(cutouts[i][indexEnable] == debug)
									%coXt60Female(ws=thickness[s]);
								else
									coXt60Female(ws=thickness[s]);	
									
							//	usbCKnockout(ws,halo=11)
							if(cutouts[i][indexModule] == "usbc")
								if(cutouts[i][indexEnable] == debug)
									%coUsbC(ws=thickness[s],halo=args[0]);
								else
									coUsbC(ws=thickness[s],halo=args[0]);		
							
							//	powerButton(ws)
							if(cutouts[i][indexModule] == "powerbutton")
								if(cutouts[i][indexEnable] == debug)
									%coPowerButton(ws=thickness[s]);
								else
									coPowerButton(ws=thickness[s]);								
							
							//	iecKnockout(ws)
							if(cutouts[i][indexModule] == "iec")
								if(cutouts[i][indexEnable] == debug)
									%coIec(ws=thickness[s]);
								else
									coIec(ws=thickness[s]);	
							
							if(cutouts[i][indexModule] == "cylinder")
								if(cutouts[i][indexEnable] == debug)
									%coCylinder(ws=thickness[s],d=args[0],halo=args[1]);
								else
									coCylinder(ws=thickness[s],d=args[0],halo=args[1]);							
							
							if(cutouts[i][indexModule] == "cube")
								if(cutouts[i][indexEnable] == debug)
									%coCube(ws=thickness[s],w=args[0],d=args[1],h=args[2],halo=args[3]);
								else
									coCube(ws=thickness[s],w=args[0],d=args[1],h=args[2],halo=args[3]);							
							
							if(cutouts[i][indexModule] == "window")
										
								if(cutouts[i][indexEnable] == debug)
									%coWindow(ws=thickness[s],w=args[0],d=args[1],radius=args[2]);
								else
									coWindow(ws=thickness[s],w=args[0],d=args[1],radius=args[2]);	
							if(cutouts[i][indexModule] == "button")
								if(cutouts[i][indexEnable] == debug)
									%coButtons(ws=thickness[s],rows=args[0],cols=args[1],bSpan=args[2],bScale=args[3],bSides=args[4]);
								else
									coButtons(ws=thickness[s],rows=args[0],cols=args[1],bSpan=args[2],bScale=args[3],bSides=args[4]);
							
							// holes is a general purpose module.  We just reuse it here.
							if(cutouts[i][indexModule] == "holes")
								if(cutouts[i][indexEnable] == debug)
									%coHoles(ws=thickness[s],size=args[0],width=args[1],depth=args[2],shift=args[3]);
								else
									coHoles(ws=thickness[s],size=args[0],width=args[1],depth=args[2],shift=args[3]);
									
							if(cutouts[i][indexModule] == "display242")
								if(cutouts[i][indexEnable] == debug)
									%coDisplay_242(ws=thickness[s]);
								else
									coDisplay_242(ws=thickness[s]);
									
							if(cutouts[i][indexModule] == "display13")
								if(cutouts[i][indexEnable] == debug)
									%coDisplay_128x64(ws=thickness[s]);
								else
									coDisplay_128x64(ws=thickness[s]);
										
							if(cutouts[i][indexModule] == "write")
								if(cutouts[i][indexEnable] == debug)
									%coWrite(ws=thickness[s],t=args[0],size=args[1],flip=args[2]);
								else
									coWrite(ws=thickness[s],t=args[0],size=args[1],flip=args[2]);
							

									
							//templet
							//	x(ws)
							if(cutouts[i][indexModule] == "")
								if(cutouts[i][indexEnable] == debug)
									%x(ws=thickness[s]);
								else
									x(ws=thickness[s]);	
						}
		}
	}

	
}

module customAddons(top=0,bottomOnly=false) {
	height = (top==1) ? topHeight : baseHeight;
	
	echo("height",height,"top",top);
	
	// position to translate for each side
	pos = [ [0,0,0], [0,-depth/2-ws,height/2],[0,depth/2+ws,height/2],[-width/2-ws,0,height/2],[width/2+ws,0,height/2] ];

	// thickness (ws) for each side
	thickness = [ (top==1) ? topThickness : bottomThickness, ws,ws,ws,ws];

	// the top side is just air since we are building 5 sided boxes
	// the top of our finished box is really the bottom of the top
	
	
	for(i=[0:len(addons)-1]) {
		args = addons[i][indexArgs];
		part = addons[i][indexPart];
		
		if(addons[i][indexEnable])
		if( (addons[i][indexPart] == "top" && top) || (addons[i][indexPart] == "base" && !top) ) 
		{ 
			s = addons[i][indexSide];

			if((bottomOnly == true && s==0) || bottomOnly == false)
				locate(addons,ws,top,s,i) {		
					echo("adding on",addons[i][indexModule]);				
					if(addons[i][indexModule] == "testModule")
						if(addons[i][indexEnable] == debug)
							%aoTestModule(ws=thickness[s]);
						else
							aoTestModule(ws=thickness[s]);
					
					if(addons[i][indexModule] == "standoffs")
						if(addons[i][indexEnable] == debug)
							%aoStandoffs(ws=thickness[s],height=args[0],holeSize=args[1],width=args[2],depth=args[3]);
						else
							aoStandoffs(ws=thickness[s],height=args[0],holeSize=args[1],width=args[2],depth=args[3]);
					
					if(addons[i][indexModule] == "estandoffs")
						if(addons[i][indexEnable] == debug)
							%aoEStandoffs(ws=thickness[s],height=args[0],holeSize=args[1],width=args[2],depth=args[3]);
						else
							aoEStandoffs(ws=thickness[s],height=args[0],holeSize=args[1],width=args[2],depth=args[3]);
		
					if(addons[i][indexModule] == "twistcage")
						if(addons[i][indexEnable] == debug)
							%aoTwistCage(ws=thickness[s],args[0]);
						else
							aoTwistCage(ws=thickness[s],args[0]);			
					
					if(addons[i][indexModule] == "pushcage")
						if(addons[i][indexEnable] == debug)
							%aoPushCage(ws=thickness[s],args[0]);
						else
							aoPushCage(ws=thickness[s],args[0]);
							
					if(addons[i][indexModule] == "cube")
						if(addons[i][indexEnable] == debug)
							%aoCube(ws=thickness[s],w=args[0],d=args[1],h=args[2],halo=args[3]);
						else
							aoCube(ws=thickness[s],w=args[0],d=args[1],h=args[2],halo=args[3]);							
							
					if(addons[i][indexModule] == "rim")
						if(addons[i][indexEnable] == debug)
							%aoRim(thickness=thickness[s],top=top,size=args[0],height=args[1]);
						else
							aoRim(thickness=thickness[s],top=top,size=args[0],height=args[1]);	
														
						}

		}
	}
}
/*
All modules require a ws (wall size).  The ws has no default value to
force it's input.  The customAddons function takes care of this.

All of these modules have been taken from my pervious box libraries and 
converted.  There may be bugs and not all modules have been moved yet.  I'm
focusing on the most used (by me) modules first.
*/
module coTestModule(ws) {
//	zipcordKnockout(ws=ws,halo=3);
	coIec(ws=ws);
//	display_242(ws=ws);
//	display_128x64(ws);
//	display_240x240(ws);
//	display_1602(ws=ws);
//	xtNewKnockoutMale(ws=ws);
//	xtNewKnockoutFemale(ws=ws);
//	write(ws,t="t me!",size=8,height=2);
//	potKnockout(ws,halo= 15,spin=0);
}

module aoTestModule(ws) {

	aoStandoffs(ws,width=30,depth=10,height=10,holeSize=2.8);	
//	aoEStandoffs(ws,width=30,depth=10,height=10,holeSize=2.8);
// aoCage(ws,width=20,depth=15,height=6,cutout=true);
}

// Addon Modules

/*
cages - 
I orginally used a box all the way around the board and used hot melt glue to hold the module in.  It worked but sometimes the wall got in the way.

I then used a box with the center cut out so it was just the four  corners left, but without glue the boards would still pop out and modules with usb connectors where hard to connect the usb cable.

This is my newest method.  The boards are held by the corners, but now they twist in and lock.  No hot melt glue required and you can untwist them to pop them back out.  They use the standoff module so they can be placed on the side walls and printed without supports.
*/

		
module aoTwistCage(ws,s) {	
	if( is_string(s) ) {
		for(i=[0:len(parts)-1])
			if(parts[i][0] == s) 
				aoTwistCageReal(ws,index=i);
	} else {
		aoTwistCageReal(ws,index=s);
	}
}

module aoTwistCageReal(ws,index) {	
	assert(index < len(parts) && index >= 0,"invalid index into parts array");
	
	name = parts[index][0];
	w = parts[index][1];
	d = parts[index][2];
	thickness = parts[index][3];
	
	echo("Building cage for: ",name);
	
	twistCage(ws=ws,width=w,depth=d,boardThickness=thickness);
	
	translate([0,0,ws])
		%text(name,size=3,halign="center",valign="center");
}

module aoPushCage(ws,s) {	
	if( is_string(s) ) {
		for(i=[0:len(parts)-1])
			if(parts[i][0] == s) 
				aoPushCageReal(ws,index=i);
	} else {
		aoPushCageReal(ws,index=s);
	}
}

module aoPushCageReal(ws,index) {	
	assert(index < len(parts) && index >= 0,"invalid top index into parts array");
	
	name = parts[index][0];
	w = parts[index][1];
	d = parts[index][2];
	thickness = parts[index][3];
	
	echo("Building cage for: ",name);
	
	pushCage(ws=ws,width=w,depth=d,boardThickness=thickness);
	
	translate([0,0,ws])
		%text(name,size=3,halign="center",valign="center");
}

/*
	Differance between pushCage and twistCage
	
	The pushCage module was created for irregular shaped boards.  For example the esp32-s3 has a dual usb on one end and a antenna that hangs over the other end.  The twistCage module can't handle these irregular shapes, but it can be placed on side walls.  The pushCage module doesn't handle being printed on sidewalls, but it can handle irregular shaped boards like the esp32-s3.  If you're not putting the board on the side wall you will like the pushCage module.  If you are putting it on a side wall, use the twistCage module.
*/	
module pushCage(ws,width,depth,boardThickness)
{	
	clearance = 2; // how much room under the board for through hole pins
	bumpHeight = 0.8;  // how big to make the bump that snaps modules in

	w=width;
	d=depth;
	h=6;
	angle = 60;
	
	stepHeight = boardThickness/4;	
	numSteps = h/stepHeight;
	
	echo("stepHeight:",stepHeight);
	echo("boardThickness:",boardThickness);
	slop = 0.5;

	difference() {			
		translate([0,0,ws])
			tapperedCube([w+tan(angle) * h+1,d+tan(angle) * h+1,h],angle=angle,center=false);
		
		// cutout teeth to grip board as you push it into place
		for(z=[0:stepHeight:h])
			translate([0,0,ws+z+stepHeight/2+clearance+0.1])
				tapperedCube([w,d-0.5+z * 1.75/h,stepHeight],center=true,flip=true,sides=[0,1],angle=angle);
	
		// cutout depth-wise
		translate([0,0,ws+h/2])
			tapperedCube([w-4.8,d*2.5,h+0.1],flip=true,angle=angle);	
		
		// cutout width-wise / we reduce the angle a bit to make dual usb fit
		translate([0,0,ws+h/2])
			tapperedCube([w*2.5,d-5,h+0.1],flip=true,angle=angle);
		
		// cutout bottom board slot- The board should "snap" into this slot
		translate([0,0,ws+clearance+boardThickness/2])
			cube([w+slop,d+slop,boardThickness+0.2],center=true);
	}
			
	// checking fit for esp32-s3 with antenna wing and dual usb
	if(0)
	%translate([0,0,ws+clearance+boardThickness/2]) {
			cube([w,d,boardThickness+0.2],center=true);
			translate([20,0,0])
			cube([w+20,20.9,boardThickness+0.2],center=true);
			translate([-20,0,0])
			cube([w+20,18.24,boardThickness+0.2],center=true);
	}
}

module tapperedCube(dims,angle=30,flip=false,sides=[1,1],center=true) {
	w = dims[0];
	d = dims[1];
	h = dims[2];
	
	inset = tan(angle) * h;
	//echo("inset",inset);
	
	translate([0,0,(center) ? 0 : h/2])
		rotate([0,(flip) ? 180:0,0])
			hull() {
				translate([0,0,h/2-0.001])
					cube([w- ((sides[0]) ? inset:0),d- ((sides[1]) ? inset:0),0.01],center=true);
				translate([0,0,-h/2+0.001])
					cube([w,d,0.01],center=true);			
			}
}


module twistCage(ws,width,depth,boardThickness)
{	
	clearance = 3.8; // how much room under the board for through hole pins
	bumpHeight = 0.8;  // how big to make the bump that snaps modules in

	w=width;
	d=depth;
	h=9;  // we are fixing the height to 9 because a lot of things change if this changes

	slop = 0.5;
	
	difference() {
		aoStandoffs(ws=ws,height=h,holeSize=2,width=width+slop,depth=depth+slop,bore=false);

		//hull()
		for(a=[0:1:15])	{
			translate([0,0,ws+boardThickness/2+clearance])
				rotate([0,0,a]) 
					cube([w+slop,d+slop,boardThickness+bumpHeight+0.4],center=true);
		}

	}
	
	translate([0,0,ws+clearance-bumpHeight/2])
		grid(width=width+slop-6,depth=depth+slop+bumpHeight*2)
			sphere(r=bumpHeight);
}

/*
creates standard 4 screw holes to mount something to (ie. circuit board).  It tapers the mounts so they won't break off and so they can be printed on the side walls without supports.
*/

module aoStandoffs(ws,height,holeSize,width,depth,bore=true) {
	h = (height) ? height : 5;
	hs = ( holeSize) ? holeSize : 2.8;
	
	angle = 30;
	t = tan(angle) * (h+hs+2);
	
	translate([0,0,ws-0.001])
		difference() {
			holes(width=width,depth=(depth) ? depth : 0.0001,size=hs+2,taper=-t,height=h,center=false);
		
			if(bore)
				holes(width=width,depth=(depth) ? depth : 0.0001,size=hs,height=h+0.01,center=	false);
		}
}

// only works on side walls / must have +0.1 to stick

module aoEStandoffs(ws,width,depth,height,holeSize) {
	//echo("eStandoff ws",ws);
	translate([0,0,ws+0.1])
		rotate([0,180,0])
		aoStandoffs(ws,width,depth,height,holeSize);
}

module aoRim(thickness,top,size,height) {
	maxSize = (top == pTop) ? topHeight-chamfer/2 : baseHeight-chamfer/2;

	assert(angle == 0,"Can not use rim with angled tops");
	
	//s = (size) ? min(maxSize,size)-chamfer/2 : min(maxSize,ws*3);
		
	//s= (size) ? size : min(maxSize,size);
	
	s = (size) ? size : ws*3;
	h = (height) ? height : (top == pTop) ? topHeight : baseHeight;

	rangle=60;
	//adj = (s/2) * sin(angle);
	adj = (s/2) * tan(90-rangle);
	
//	echo("topHeight-chamfer",topHeight-chamfer);
//	echo("radius", radius-ichamfer);
	echo("s",s);
	echo("size",size);
	echo("maxSize",maxSize);
//	echo("aoRim width",width);
	echo("adj",adj);
	echo("");

	translate([0,0,h - s/2])
		difference() {
			hull() {
				for(side = [-1,1])
					// top & bottom
					translate([0,0,(s/2-0.1)*side])
						roundedCube([width+ws*2,depth+ws*2,0.2], radius=radius-ichamfer,center=true);				
					
					// center 
					roundedCube([width+ws*2+adj*2,depth+ws*2+adj*2,0.2], radius=radius-ichamfer, center=true);
			}
			
			/*
				A normal rim is at the top of each box half (ie. the open end).  The rim will mess up the hinges so we fix it here.
			*/
			if(	
					hinges && 
					top == pTop && h == topHeight ||
					hinges &&
					top == pBase && h == baseHeight
				)
				translate([0,0,s/2])
					hingeReserve(top=top);
			
			cube([width,depth,s*3],center=true);
			
		}
}

module hingeReserve(top) {
//	height = (top) ? topHeight : baseHeight;
	
	for(h=[-(numHinges-1)/2:(numHinges-1)/2]) {
			x = width/(numHinges);
			
			// we add a small gap so top sets good
			translate([x*h,depth/2+ws+hingeDia/2,0]) 					
				rotate([0,90,0])
					cylinder(h=hingeWidth*3+1,d=hingeDia+1,center=true);
				
				//hinge(1,hingeWidth,hingeDia,bore=hingeBore,top=(top) ? true:false,bottom= (top) ? false:true);			
			
	}
}

// BEGIN BUTTON

function pointsToMM(x) = 2.54*x;

buttonPoints = round(buttonSize / pointsToMM(1));
buttonSpan = pointsToMM( buttonPoints);  // the closest buttons can be to each other and still line up on 0.1" holes


/*
create tappered button for micro switchs

w = width of button at large end
h = height or wall size
angle = angle/taper of sides of button
sides = number of side ($fn) of button
inside = true if inner button or false if frame hole
*/

module tButton(w,h,angle,sides,inside = false) {
	os = (inside) ? buttonOffset : 0;

	buttonGap = tan(buttonAngle) * os;
	buttonWidth = w-buttonGap;
	hh = buttonSwitchHeight - os;
	
	// we increase the bottom hole size for the outside to account for elephont foot
	
	difference() {
		rotate([0,0,180/sides-90])
			cylinder(h=h,d2=buttonWidth,d1=buttonWidth-tan(angle)*h + ((inside ==false) ? 0.3:0),$fn=sides,center=true);
		
		if(os)
			translate([0,0,h/2-hh/2])	
				cube([buttonSwitchWidth,buttonSwitchWidth,hh+0.001],center=true);
	}
}

module coButtons(ws,rows,cols,bSpan,bScale,bSides) {
	r = (rows) ? rows : 1;
	c = (cols) ? cols : 1;
	bs = (bScale) ? bScale : 1;
	sides = (bSides) ? bSides : buttonSides;
	s =   buttonSpan ;
	
	size=buttonSize;
	gap = 1.4;

	xmid = (c*s)/2-s/2;
	ymid = (r*s)/2-s/2;
	
	// check to make sure not too small
	bottom1 = buttonSize-tan(buttonAngle)*ws;
	buttonGap = tan(buttonAngle) * buttonOffset;
	top2 = (buttonSize-buttonGap);

	//don't allow buttons to be so small they fall through frame
	assert((bottom1+0.80) < top2,"button too small for hole.  Try increaseing topThickness or adjusting buttonAngle or offset");

	for(x=[0:cols-1])
	for(y=[0:rows-1])
	translate([x*s-xmid,y*s-ymid,ws/2]) 
		difference() {
			scale([bs,1,1])
				tButton(w=buttonSize,h=ws+0.001,angle=buttonAngle,sides=sides);
				
			if(showButtons)
				scale([bs,1,1])
					tButton(w=buttonSize,h=ws+0.001,angle=buttonAngle,sides=sides,inside=true);
		}
}

// END BUTTON

module coLidLip(ws,top) {
	height = (top) ? topHeight : baseHeight;
	r = ws+ichamfer+iradius;
	echo("lipHeight",lipHeight);
	
//roundedBox([width,depth,height],center=false,radius=r,ws=ws,outside=false,bottom=(top) ? topThickness : bottomThickness,chamfer=chamfer,ichamfer=ichamfer,chamfertop=false);

//	addon = (top) ? -ws : ws;
	

	slop = 0.2;
	
	translate([0,0,height-lipHeight+0.001])
		if(top) 		
			hull()
			roundedBox([width+slop-ws,depth+slop-ws,lipHeight],center=false,radius=r,ws=ws,outside=false,bottom=0,chamfer=0,ichamfer=ichamfer,chamfertop=false);
		else 	
				difference() {
					roundedBox([width+0.001,depth+0.001,lipHeight],center=false,radius=r,ws=ws,outside=false,bottom=0,chamfer=0,ichamfer=ichamfer,chamfertop=false);
				
					roundedBox([width-ws,depth-ws,lipHeight],center=false,radius=r,ws=ws,outside=false,bottom=0,chamfer=0,ichamfer=ichamfer,chamfertop=false);
			}

	
}
module coHoles(ws,width,depth,shift,size) {	
	translate([0,0,ws/2 + ( (shift) ? shift : 0)])
		holes(width= (width) ? width : 0.0001, depth= (depth) ? depth : 0.0001,size = size,height = ws + 0.1);
}

module coCylinder(ws,d,halo) {
	cylinder(h=ws*2.1,d=d,center=true);
				
	roundHalo(ws=ws,d=d+halo);
}

module coCube(ws,w,d,h,halo) {
	cube([w,d,h],center=true);
	
	if(halo)				
		halo(ws=ws,w=w+halo,d=d+halo);
}

module coWindow(ws,w,d,radius) {
	r = (radius) ? radius : (max(w,d) / 10);
	
	echo("window","radius",r);

	translate([0,0,ws/2])
		roundedCube([w*0.95,d*0.95,ws+0.001],radius=r,center=true);
	
	translate([0,0,ws])
		cube([w,d,ws],center=true);
	//if(halo)				
	//	halo(ws=ws,w=w+halo,d=d+halo);
}

module aoCube(ws,w,d,h,halo) {
	translate([0,0,ws+h/2])
		cube([w,d,h],center=true);
	
}
module coPowerButton(ws) {

	cylinder(h=ws*2.1,d=7,center=true);
				
	halo(ws=ws,w=9,d=15,radius=3);
}

module coWrite(ws,t="t me!",size=8,height=2,flip=true) {
		linear_extrude(height=height,center=true)
			rotate([0,(flip) ? 180: 0])
				text(t,size=size,halign="center",valign="center",font="DejaVu Sans:style=Condensed Bold Oblique");
}

module coPot(ws,halo= 15,spin=0,notches=1) {	

	rotate([0,0,spin])
		union() {
			cylinder(h=ws*2.1,d=7.4,center=true);
		
			if(halo)
				halo(ws=ws,w=7.4+halo,d=7+halo,radius=10);
				

			
	if(notches)
		for(a=[0:notches])
			rotate([0,0,360/notches * a])
				arch(a=20,r1=18/2,r2=18/2,h=ws*2.1,t=3,flip=0,center=true);

		}
}
module coDisplay_240x240(ws,halo = 8) {
	hull() {
		cylinder(h=ws*2,d=37,center=true);	
	
		translate([0,-36/2+1,0])
			roundedCube([14,8,ws*2],radius=2,center=true);
	}
	// halo
	if(halo)
		translate([0,0,ws])
			cylinder(h=ws,d=37+halo,center=true);

	translate([0,-36/2+1,ws])
		roundedCube([24,23,ws],radius=2,center=true);
	
	translate([0,-36/2-3,0])
		holes(width=19,size=3.2,height=ws+0.1);
}

module coDisplay_1602(ws) {
	knockout(ws=ws,rect=[72.5,25.5],r=3,halo=10,spin=0,holes=0,hsize=2.8);	
	holes(width=75,depth=31,size=3.5,height=ws+10,countersunk=0);
}

module coXt60Male(ws,halo=5) {
	cube([16,9,ws*2.1],center=true);
	holes(width=20.5,size=2.8,height=ws*2.1);

	halo(ws=ws,w=24+halo,d=9+halo);
}

module coXt60Female(ws,halo=13) {
	cube([19,12,ws*2.1],center=true);
	holes(width=25,size=3,height=ws*2.1);

	halo(ws=ws,w=19+halo,d=12+halo);
}
module coZipcord(ws,halo=3) {	
	hull() 
		holes(depth=3,size=4,height=ws+0.1);
				
	if(halo)
			halo(ws=ws,w=4+halo,d=7+halo,radius=3);
}

module coUsbC(ws,halo=1) {	
	hull() 
		holes(width=5.7,size=3.5,height=ws*2.1);
				
	if(halo)
		halo(ws=ws,w=23,d=8,radius=3);

}
module coIec(ws) {
	roundedCube([27,19,ws*2.1],center=true,radius=2);
	holes(width=40.5,size=2.8,height=ws*2.1);
}

//1.3" oled
module coDisplay_128x64(ws) {
	knockout(ws=ws,rect=[35,25],r=2,halo=12,spin=0,holes=0,hsize=2.8);	
	knockout(ws=ws,rect=[13,30],r=2,halo=12,spin=0,holes=0,hsize=2.8);
	holes(width=30.5,depth=28.5,size=3.2,height=ws+10,countersunk=0);
}		

//2.42" oled
module coDisplay_242(ws) {
slop = 1;
w=62.36+slop;
d=40+slop;
ow=70.89+slop;
od=43.45+slop;

	knockout(ws=ws,rect=[63,40.3],r=2,halo=0,spin=0,holes=0,hsize=2.8);	
	translate([0,9,ws/2])
		knockout(ws=ws,rect=[25,40],r=2,halo=0,spin=0,holes=0,hsize=2.8);
	translate([0,1,ws/2+0.6])
		holes(width=67,depth=39.5,size=2.3,height=ws,countersunk=0);
}

module coSlots(ws,dia,length,count,vertical=true) {	
	for(i=[1:count]) {
		translate([-(count*dia*3)/2 + i*dia*3 - (dia*3)/2,0,ws/2])
			hull()
				if(vertical)
					holes(depth=length,size=dia,height=ws+0.1,fn=4);
				else
					holes(width=length,size=dia,height=ws+0.1,fn=4);
				
	}
}

// helper function for cutouts
// todo: clean this up
module knockout(ws,rect=[10,10],r=0.8,halo=10,spin=0,holes=0,hsize=2.8) {
	translate([0,0,ws/2])
	rotate([0,0,spin])
			union() {	
				roundedCube([rect[0],rect[1],ws+0.1],radius=r,center=true);

				if(halo)
					halo(w=rect[0]+halo,d=rect[1]+halo,radius=3,ws);			
				
				if(holes)
						holes(width=rect[0]+holes,depth=rect[1]+holes,size=hsize,height=ws*2);
			}
		
}

module halo(ws,w=20,d=20,radius=3) {
	translate([0,0,1.6])
		roundedCube([w,d,ws],radius=radius,center=false);	
	
}

module roundHalo(ws,d) {
	translate([0,0,1.6])
		cylinder(h=ws-1.59,d=d,center=true);
}





//1.3 oled + encoder board
// you can only print in place buttons if encoder is on bottom/top

module coDisplayEncoder(throughHole=false,withButtons = true,ws) {
	w = 65;
	d = 35.59;
	
	assert(ws >= 5.2,"ws must be >= 5.2 for display_encoder board knockout");
	
	translate([0,0,ws/2]) {
		// counter sink entire board
		translate([0,0,ws-2.5])
			difference() {
				roundedCube([w+1,d+1,ws],radius=3,center=true);
				
				holes(width=59,depth=29,size=4.8,height=ws+10,countersunk=0);		
				
				
				// two buttons
				for(side=[-1,1])
					translate([-w/2+7/2+8,side*12,0]) 
						scale([1.5,1,1])
							rotate([0,0,45])
								cylinder(h=ws+0.1,d=9,center=true,$fn=4);	
			}
			
			
		translate([w/2-35.5/2-3.5,0]) 
			difference() {
				roundedCube([35.5,24.5,ws+0.001],radius=0.5,center=true);
				
				translate([0,-24.5/2,-ws/2+1.2/2])
				cube([100,8,1.2],center=true);
				
			}
		encoderBaseHeight = 4.59;
		
		translate([-w/2+7/2+8,0,0]) {
			// encoder shaft
			cylinder(h=ws+0.1,d=8,center=true);
			
			// encoder base
			translate([0,0,ws/2-encoderBaseHeight/2])
				roundedCube([18,14,encoderBaseHeight],radius=0.5,center=true);
			
			// two buttons
			for(side=[-1,1])
				translate([0,side*12,0]) {
					size=10;
					gap = 1.4;
					
					difference() {
						scale([1.5,1,1])
						rotate([0,0,45])
						cylinder(h=ws+0.1,d1=size/1.25,d2=size,center=true,$fn=4);					
						
						// print in place buttons
						if(withButtons)  
							scale([1.5,1,1])
								rotate([0,0,45])
									cylinder(h=ws+0.1,d1=size/1.25-gap,d2=size-gap,center=true,$fn=4);
					}
				}
		}
		if(throughHole)
			holes(width=59,depth=29,size=3.5,height=ws+10,countersunk=0);
		else
			translate([0,0,0.6])
				holes(width=59,depth=29,size=2.8,height=ws,countersunk=0);
	}
}

// box building modules

module boxHalf(top=0) {
	height = (top) ? topHeight : baseHeight;
	r = ws+ichamfer+iradius;

	difference() {
		roundedBox([width,depth,height],center=false,radius=r,ws=ws,outside=false,bottom=(top) ? topThickness : bottomThickness,chamfer=chamfer,ichamfer=ichamfer,chamfertop=false);
		
//	echo("boxHalf radius",r);
//	echo("boxHalf width",width);
//	echo("boxHalf depth",depth);
//	
//	%translate([0,0,height/2])
//		cube([width+ws*2,depth+ws*2,height],center=true);
//		
	//was roundedBox([width,depth,height],center=false,radius=ws+ichamfer+iradius,ws=ws,outside=false,bottom=(top) ? topThickness : bottomThickness,chamfer=chamfer,ichamfer=ichamfer,chamfertop=false);

		// if we want an angled top
		if( angle) 		
			angleWedge(top=top);
	} // end difference
}

module angleWedge(top=0) {
	points = [ [0,0],[totalDepth,0],[totalDepth,-slope] ];  
	height = (top) ? topHeight : baseHeight;
	
	translate([0,depth/2+hingeDia/2+ws,height+0.01])
		rotate([90,0,-90])
			linear_extrude(width*2,center=true)
				polygon(points);
}

module boxHinges(top=0) {	
	height = (top) ? topHeight : baseHeight;
	for(h=[-(numHinges-1)/2:(numHinges-1)/2]) {
			x = width/(numHinges);
			
			// we add a small gap so top sets good
			translate([x*h,depth/2+ws+hingeDia/2,height+0.2]) 					
				rotate([0,(top) ? 180:0,0])
				hinge(1,hingeWidth,hingeDia,bore=hingeBore,top=(top) ? true:false,bottom= (top) ? false:true);			
			
	}
}

module hinge(num,width,dia,bore,top=true,bottom=true,gap=0.4) {
	thickness = (top) ? topHeight-chamfer : baseHeight-chamfer;
	
	// how far down to make base of hinge
	// don't allow it to go below the box height - chamfer
	z = ((dia*1.5 > thickness) ? thickness : dia*1.5);
	
	if(hinges)
	difference() {
			for(x=[-num:num])
				if(x%2 == 0 && top || x%2 != 0 && bottom) 
					translate([x*width,0,0])	
						rotate([0,90,0])
							difference() {
								union() {
									hull() {
										ccylinder(chamfer=0.5,h=width-gap,d=dia,center=true,$fn=15);
								
										translate([(x%2) ? z : -z,-dia/2-0.1,0])
											cylinder(h=width-gap,d=0.001,center=true,$fn=30);
									}
									
									if(0) // bumps
									if(x%2 != 0)
										for(side = [-1,1])
											translate([0,0,(width-gap)/2 * side])
												clock(r=bore-0.5,skip=30)
													cylinder(h=dia/2-bore/2-1,d=1,center=true,$fn=30);
								}
								
								cylinder(h=hingeWidth,d=bore,center=true,$fn=60);
							
								if(0) // bumps
								if(x%2 == 0)
									for(side = [-1,1])
										translate([0,0,(width-gap)/2 * side])
											clock(r=bore,skip=30)
												cylinder(h=dia/2-bore/2+0.5,d=1.2,center=true,$fn=30);
							}
	}
}



module screwHoles(top) {
	h = (top) ? topHeight : baseHeight;
	thickness = (top) ? topThickness : bottomThickness;
	dia = supportBore * 3.5;
	maxSupportHeight = h-thickness;

	supportHeight = (taperedSupports) ? min((tan(45) * dia)/2,maxSupportHeight) : maxSupportHeight;

	//assert(angle == 0,"angled top is not compatable with screwholes");
	shift = (ir-supportRadius);
	corners(top,shift=supportShift) 
		translate([$x * shift,$y * shift,h-supportHeight])
			if(taperedSupports)
				cylinder(h=supportHeight+0.001,d=(top) ? 3.2:2.8,center=false);
			else
				cylinder(h=maxSupportHeight,d=(top) ? 3.2:2.8,center=false);
	echo("ir",ir+ws);
	
	assert((ir+ws) >= 3.2/2,"screwHoles need inside radius + ws > 1.6");
		
}

	
// make holes for 6mm magnets for top closers
module magHoles(top) {	
	h = (top) ? topHeight : baseHeight;
	dia = supportBore + supportWS;
	//shift = ws/2 - dia/2;	
	shift = (ir-supportRadius);
	corners(shift=supportShift) 
		translate([$x * shift,$y * shift,h-(3.2+ 
		(	(top) ? lipHeight:0 ) +
		( (slope) ? slope : 0 )
		)])
			rotate([angle/2,0,0])
				cylinder(h=h,d=magDia);
}

module supports(top) {	
	thickness = (top) ? topThickness : bottomThickness;
	h = (top) ? topHeight : baseHeight;
	shift = (ir-supportRadius);
	supportHeight = h;
	dia = supportDia;

	
	difference() {
		union() {
			corners() {
				translate([$x * shift,$y * shift,0])
					cylinder(h=h,d=dia,center=false);
					
				intersection() {
					translate([$x*(dia/3+shift),$y*(dia/3+shift),supportHeight/2+thickness])
						cube([dia,dia,supportHeight],center=true);

									
					cylinder(h=supportHeight,r=or);
				}
			}
		}
		
		if(angle)
			angleWedge(top=top);
	}
}




/*
	if top angle == 0 we put in screw holes
	you can't have screw holes with angled top (screws can't bend)
*/


// todo: intergrate

module corners(top,shift=0,outside=false) {
	w = (outside) ? width : width + ws*2;
	d = (outside) ? depth : depth + ws*2;
	
	for(x=[-1,1])
	for(y= (hinges) ? [-1] : [-1,1])
		translate([x*(w/2-or-shift),y*(d/2-or-shift),0]) {
			$x = x;
			$y = y;
			$shift = shift;
			children();
		}
}
						
						

module tCorner(h,minDia) {
	dia = supportDia;
	shift = (ir-supportRadius);
	echo("tcorner shift",shift);
	
			hull() {
				translate([0,0,-supportCollar])
					hull() {
						translate([$x * shift,$y * shift,0])
							cylinder(h=supportCollar,d=dia);
						
						// fill in the small gap made by radius differences
						
						
						intersection() {
							translate([$x*(dia/2),$y*(dia/2),supportCollar/2])								
								cube([dia,dia,supportCollar],center=true);
								
							//translate([$x*-supportShift,$y*-supportShift,0])
								cylinder(h=supportCollar,r=or);
							}
					}
				
				if( (h-supportCollar) >= dia) 
					translate([(cos(45) * ir)*$x,(sin(45) * ir)*$y,-h])
						cylinder(h=0.001,r=0.001);
				else	
					translate([0,0,-h])
						cylinder(h=0.001,d=(dia)-(h-supportCollar));
				
			}
		
	

}

module taperedSupports(top) {
	h = (top) ? topHeight : baseHeight;
	thickness = (top) ? topThickness : bottomThickness;
	dia = supportBore+supportWS;

	
	maxSupportHeight = h-thickness;
	supportHeight = min(tan(60) * (dia+supportCollar),maxSupportHeight);

	minDia = (supportHeight == maxSupportHeight) ? dia*1.5 : 0.1;
	
//	minDia = 0.1;
	
	echo("supportHeight",supportHeight);
	echo("minDia",minDia);
	
	translate([0,0,h])
	difference() {
		corners() 			
			tCorner(h=supportHeight);	
		
		if(angle)
			translate([0,0,-h])
				angleWedge(top=top);
	}
}

/*
Builds a custom heavy duty box for almost any project.  It allows you to design an enclosure for most electronics project in just a few minutes.  You specify the the width, depth, height of the box, the radius of corners, the chamfer of the top/bottom and you have your basic box with a hinged top than snaps shut with magnets.  Then you specify the cutouts you need.  Need a usb port on the back, display & encoder on the top, an xt60 power connecter on the side? Just enable the modules with a single line of code for each.  Want 20 vent slots on three sides?  Use a for loop and the slot module (two lines of code).  Want a slanted front cover for easier viewing?  Just set the angle varable to the angle you want.

I've been building project boxes for years and I've make a lot of mistakes and learned a lot things along the way.  This is my second total re-write of my box library. I'm sure there will be things that need fixed/changed, but I belive this is the best project building system out there.  The best feature is that it's open sourced and if you find something that should be different you have the power to change it.

This library builds heavy duty boxes.  While you can tune things like the wall size (ws), the top thickness (topThickness), the floor thickness (bottomThickness) to make very light duty (ie. very little filament) boxes I use it to make heavy duty (thick walled) boxes and some of the modules have minimum wall sizes.  For example the display+encoder module needs a thick (5.2mm+) wall size because it cuts the buttons out the wall material.  

I used to build boxes with solid walls, but I found that I needed at least 2.4-3.2mm of wall thickness to make even a semi-sturdy box.  At that point it's better to just make the box walls 4.8mm or thicker and set your slicer to 1.2mm walls and enable infill.  The walls are hollow, but much more solid.

Features:
	All most everything is configurable.  For example, if you want a box with three hinges instead of two?  Just set numHinges=3.  Want super wide hinges so a M3x40mm screw just fits set hingeWidth=40/3.
	
	Examples of things you can easily configure: inside chamfer (ichamfer), outside chamfer (chamfer), radius of corners, the angle of the top (for better viewing of displays), width of hinges, number of hinges, the top/bottom/side wall thicknes and of course the LxWxD of the box (measured from the inside).
	
	Choice of magnet closers on the top or screw down tops. 
	
	Tapered screw/magnet supports that use less material and leave more open space inside the box.
	
	Hinged tops with magnet closers. It's a project box and you will be opening and closing the box a lot.  Why not make it easy to open and close?
	
	The top hinges use common M3 screws.  They are strong and cheap.  You should have some M3-25mm screws anyway.
	
	Everything is printed in place and rarely do you need supports.  Even when I have small cutouts in the side walls (xt60 power/usb/etc) I can normally print most boxes without supports just fine. Most of your large cutouts (displays) will be on the top/bottom of the box so no supports needed there anyway.
	
	Uses modules to make cutouts and cages for common parts and generic modules to make geometric shapes.  For example, if you want a fan with grill cutout.  It takes two lines of code.  One to make the big round hole and a second to make the 4 mounting holes.
	
	Some of the built in modules:
	
		buttons -	You can make print in place push buttons that use inexpensive 6x6x5mm micro swithes on a pref board.  Want to make a 3x4 array of buttons (ie. key/number pad).  It's just one line of code for the buttons and one line for the mounting holes for the pref board.  You just add this the the cutout array:
	
			[enable,"top",sTop,0,0,0,"button",[4,3]],

		Want round buttons? Use this instead:
	
			[enable,"top",sTop,0,0,0,"button",[4,3,1,1,60]],
	
		standoffs - Easy way to make 2/4 hole standoffs to mount circuit boards or anything that has mounting holes.  The standoffs are tapered so they won't break off at the layer lines and so they can be printed on the side walls without support.
	
		holes - creates 2/4 holes in a rectangle pattern.
	
		grips - creates any number of holes in a circlar pattern.
		
		cages - creates a cage that you can push a circuit board into to.  Writes the cage name using % so you can keep track of the cages when laying out a box.  There are two kinds of cages, twist in (for sidewalls) and push in (top/bottom).
	
		halo - makes the wall thinner around other cutouts.  For example a power toggle switch is designed to push into something no thicker than 3mm.  Halo will make the wall thinner around the switch so it can "click" into place.
		
		modules for common displays and even the common display+encoder boards.
		
		modules for buttons / toggle switches / roteray encoders complete 
		
		There are basic shape modules and all modules can be set to "debug" mode.  When in debug mode they are made with the % operator so you can see them in prevew, but they don't effect the rendered box.  This allows you to visualy reserve an area while moving things around.
	
	
	Want to mount a circuit board that has four mounting holes in the bottom / top / side, just give the standoff module the width and depth of the mounting holes.  Got a circuit board that doesn't have mounting holes or you just don't want to mess around with them? Want to mount it to a side wall? Just use twistcage module and it will build you a cage that you just twist and lock the circuit board into without supports.
	
	It builds boxes that are made to be 3d printed.  For example, the corners are rounded with a specified inner radius, but the outer radius is adjusted to keep the same wall thickness all the way around the corner so the 3d printer doesn't have to fill in tiny gaps.  Another example is, the supports for the top hinges, lid magnets are all tappered from the wall so no supports are needed.  The lid also prints upside down so the top of the box has a nice smooth finish.
	
	You can view your box inplace (the base and top together) or flat for printing.
	
	You can create just the top, base or buttons seperate to make them easier to print.
	
	A common problem I had with building cages into the boxes was sometimes I had to move something and it would require hacking on the box or reprinting it. The solution is to put all the the bottom cages onto a base plate and just set the base plate into the box.  That way you can just re-print a base plate instead of the whole base/lid.
	
known bugs/limitations:
	You can not addon to the exterior top/bottom of the box as that side lays on the printbed.  Modules like eStandoff won't work on sTop/sBottom.  If you want to add feet to the box bottom just use the holes module to cut mounting holes and then print your feet seperate.  You can then screw/glue the feet to the bottom after it's printed.

	Addons are added before cutouts are cut.  So a cutout can cut into an addon.
	
	You can show/print the buttons seperate.  For example of you put buttons on the side wall you will need to print them seperate.  To print them seperate just set showButtons to false, print your main box.  Then set showButtons to true, render and export, load it into your slicer and then use your slicers mesh tools to "split model into parts" and then delete the main box, leaving just the buttons behind. This is only needed if you put buttons on the side walls or if you want to print the buttons with a different filament/color.
	
	note: In Cura you need the addon "Mesh Tools" installed.
*/

