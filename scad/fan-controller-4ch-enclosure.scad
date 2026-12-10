/*
	4 channel PWM fan controller enclosure
	built with HDHingeBox (https://github.com/swalker2600/HDHingeBox)

	Needs HDHingeBox in the OpenSCAD library folder, e.g.
	ln -s ~/github/HDHingeBox ~/.local/share/OpenSCAD/libraries/HDHingeBox
*/

// helper variables used by other settings go above the include
span=70;

include <HDHingeBox/HDHingeBox.scad>   // must come before the settings

$fn=30;

// box settings (anything not set here uses the library default)
inplace           = false;
showtop           = true;
showBase          = true;
showBasePlate     = false;
showButtons       = true;
hinges            = true;
magHoles          = true;
screwHoles        = false;
supports          = false;
taperedSupports   = true;
lipHeight         = 0;   // rain tight lip/seal around top edges
rims              = true;   // make rim around open end to stiffen it
basePlate         = false;   //put all base/bottom addons onto a 1mm drop in plate
angle             = 0;
width             = 115;
depth             = 60;
topHeight         = 15;
baseHeight        = 30;
iradius           = 3;
chamfer           = 0.5;
ichamfer          = 0.5;
ws                = 1.2;
topThickness      = 2;
bottomThickness   = 1.2;
numHinges         = 2;
hingeBore         = 3;
hingeDia          = hingeBore*2.5;
hingeWidth        = 25/3;   // set to what ever screw size you plan on using
magDia            = 6;   // set to what ever size magents you plan on using
supportWS         = 1.2;
supportShift      = 0;
supportCollar     = 8;
testPart          = false;
buttonAngle       = 25;   // smaller angles means less gap and harder to print in place
buttonSize        = 15;   // the bottom/larger end diameter
buttonSides       = 4;   // how many sides of button shape ie 4 = square, 30 = roundish
buttonSwitchWidth = 7;   // most microswitches are 6x6 so 7 leaves wiggle room
buttonSwitchHeight= 7;   // 6-7 lets 6x6x5 micro switches fit will some wiggle room
buttonOffset      = 3.0;   // offset of button top (how high button sticks up)
buttonEFoot       = 0.2;   // enlarge frame hole to help with elephant foot

cutouts = [ 

/* some examples:

[disable,"top",sTop,-width/2+20,0,0,"display-oled128x64-1.3in-encoder"],
[disable,"base",sBack,0,-baseHeight/2+bottomThickness+2+5.3,0,"usbc",[true]],
[disable,"base",sBack,0,2,90,"powerButton"],
[disable,"base",sFront,10,-5,0,"usbc"],
[disable,"base",sFront,-10,-5,0,"usbc"],
[disable,"top",sTop,0,-20,0,"cylinder",[40,4]],
[enable,"top",sTop,0,30,0,"display-oled128x64-2.42in"],
[disable,"top",sTop,span/2,-15,0,"button",[2,2,1,1,6]],
[disable,"top",sTop,span/2-24,-8,0,"write",["3.3V",5,true]],
*/
[enable,"top",sTop,-width/2+24,9,0,"display-oled128x64-1.3in"],

[enable,"top",sTop,-width/2+24,-depth/2+10,0,"holes",[12,18]],
[disable,"top",sTop,0,0,0,"display-oled128x64-1.3in-encoder"],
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

addons = [ 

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

hdbox();
