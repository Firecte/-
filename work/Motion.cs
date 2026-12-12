using System;
using System.IO;
using System.Drawing;
using System.Windows.Forms;
using System.Collections.Generic;

class Cue {
 public byte kind,material;
 public float gain;
 public string actor;
 public Cue(int k,int m,float v){kind=(byte)k;material=(byte)m;gain=v;}
 public void Write(BinaryWriter w){w.Write(kind);w.Write(material);w.Write((byte)Math.Min(255,Math.Round(gain*128)));}
 public static Cue Read(BinaryReader r){
 int k=r.ReadByte(),m=r.ReadByte();float v=r.ReadByte()/128f;
 if(k>4||k==2||m>14||v>1.6||((k>=3)!=(m==0)))throw new InvalidDataException();
 return new Cue(k,m,v);}
}
partial class Grove {
 static List<Cue> outbound=new List<Cue>();
 static bool snapshot;
 static float leftReach,rightReach,sway,compression,jog,pace;
 static double walk,stepDist;
 static int foot;
 static double settle;
 static float backL,backR;
 static double idleStep;
 static double[] burst=new double[2];static int[] burstMat=new int[2];

 static void ClearMotion(){
 jog=pace=leftReach=rightReach=sway=compression=backL=backR=0;
 walk=settle=idleStep=swing=0;stepDist=.73;foot=0;burst[0]=burst[1]=-1;oldHit=-1;
 snapshot=true;outbound.Clear();Stage.Clear();
 }
 static void Emit(int k,int m,float gain,float pan){
 Stage.Play(k,m,gain,pan);
  #if TEST
 if(outbound.Count<8)outbound.Add(new Cue(k,m,gain));
 #else
 if(link!=null&&outbound.Count<8)outbound.Add(new Cue(k,m,gain));
 #endif
 }
 static void Here(int k,int m,double x,double y,double z,float gain){
 double dx=x-X,dy=y-Y,dz=z-Z,d=Math.Sqrt(dx*dx+dy*dy+dz*dz);
 if(d>=22||mode!=1)return;
 double pan=(dx*Math.Cos(angle)-dz*Math.Sin(angle))/Math.Max(1,Math.Sqrt(dx*dx+dz*dz));
 Stage.Play(k,m,gain*(float)((1-d/22)/(1+.089*d)),(float)(pan*.87),true);
 }
 static void BlockSound(Block b,bool local){
 int k=b.m==0?2:b.m==5?5:1,m=k==5?0:b.m==0?b.old:b.m;if(m==16)m=3;
 if(local)Stage.Play(k,m,1,0);else Here(k,m,b.x+.5,b.y,b.z+.5,.88f);
 }
 static void Hear(Frame frame){
 foreach(Cue c in frame.cues)foreach(Peer p in frame.peers)if(p.id==c.actor){Here(c.kind,c.material,p.x,p.y,p.z,c.gain*.87f);break;}
 if(!snapshot)foreach(Block b in frame.changes){
 bool local=sent!=null&&frame.status==1&&sent.Key==b.Key&&sent.m==b.m;
 if(!local&&mode==1)BlockSound(b,false);
 }
 snapshot=false;
 }
 static Peer Me(string id){
 Peer p=new Peer(id,X,Y,Z);
 p.health=HealthPoints;p.ride=Dead||passengerOf!=null?(byte)0:ride;
 p.tool=ride!=0?(byte)0:(byte)ToolFor(hit);p.run=jog;p.energy=pace;p.jumping=!ground;p.left=leftReach;p.right=rightReach;p.stride=sway;p.facing=(float)Math.IEEERemainder(angle,Math.PI*2);
 if(ride==3){p.stride=(float)bankAngle;p.left=(float)nosing;}
 return p;
 }
 static int Under(){
 int h=(int)Math.Floor(Y-.04);
 if(h<0||h>=H)return 1;
 foreach(double a in support)foreach(double b in support){
 int m=vox[I((int)Math.Floor(X+a),h,(int)Math.Floor(Z+b))];if(m!=0)return m==16?3:m;
 }
 return 1;
 }
 static double[] support={0,-.275,.275};
 static void Gait(double beforeX,double beforeZ,bool stood,double speedY,double dt){
 double moved=Math.Sqrt((X-beforeX)*(X-beforeX)+(Z-beforeZ)*(Z-beforeZ));
 bool fast=K(Keys.ShiftKey)>0;
 float blend=(float)(1-Math.Exp(-dt*14));
 pace+=((moved>.00002?1:0)-pace)*blend;
 jog+=((fast&&moved>.00002?1:0)-jog)*blend;
 compression=(float)(compression*Math.Exp(-dt*13));
 if(ground&&!stood&&speedY< -3){
 float force=(float)Math.Min(1.5,.68-speedY*.058);
 Emit(0,Under(),force,0);compression=force;stepDist=0;foot=1-foot;
 }
 if(ground&&moved>.00002){
 if(idleStep>.29)stepDist=.73;idleStep=0;
 double fraction=moved/(fast?2.18:1.72);
 stepDist+=fraction;walk+=fraction*Math.PI;
 if(stepDist>=1){
 stepDist-=1;foot=1-foot;Emit(0,Under(),fast?1.06f:.76f,foot==0?-.19f:.19f);
 }
 sway+=(float)((Math.Sin(walk)*(fast?1:.72)-sway)*(1-Math.Exp(-dt*24)));
 }else{
 idleStep+=dt;sway*=(float)Math.Exp(-dt*11);
 if(!ground)stepDist=0;
 }
 }
 static float Curve(double p){
 p=Math.Min(1,Math.Max(0,p));return (float)(p*p*(3-2*p));
 }
 // Wind up, reach the block, then draw back. Both views share this trajectory.
 static double HarvestTime(int m){
 if(m==2||m==13)return .66;
 if(m==3||m==5||m==11||m==14)return .51;
 if(m==4||m==7||m==12)return .35;
 return .42;
 }
 static void Recover(){
 backL=leftReach;backR=rightReach;settle=.23;
 }
 static void Motion(double dt){
 if(swing>0){
 swing=Math.Max(0,swing-dt);
 if(!dig){rightReach=(float)Math.Sin(Math.PI*swing/SwingDuration);return;}
 swing=0;
 }
 if(settle>0){
 settle=Math.Max(0,settle-dt);
 leftReach=backL*Curve(settle/.23);
 rightReach=backR*Curve(settle/.23);
 }
 bool working=dig&&hit>0&&hit!=8&&hit!=11&&pending==null&&sent==null;
 long id=Key(hx,hy,hz);
 if(progress>0&&(!working||oldHit!=id)){Recover();progress=0;}
 if(!working)return;
 if(progress==0){oldHit=id;backL=leftReach;backR=rightReach;settle=0;}
 double prev=progress;
 progress=Math.Min(1,prev+dt/(HarvestTime(hit)*(ToolFor(hit)>0?.60:1)));double p=progress;
 leftReach=p<.16?(float)Mix(backL,-.13,Curve(p/.16)):p<.44?-.13f+1.13f*Curve((p-.16)/.28):p<.75?1-.79f*Curve((p-.44)/.31):.21f+.37f*Curve((p-.75)/.25);
 rightReach=p<.38?(float)Mix(backR,.23,Curve(p/.38)):p<.67?.23f-.39f*Curve((p-.38)/.29):-.16f+1.16f*Curve((p-.67)/.33);
 if(prev<.19&&p>=.19)Emit(3,0,.87f,-.43f);
 if(prev<.44&&p>=.44){
 Emit(1,hit==16?3:hit,.94f,-.16f);burst[0]=age;burstMat[0]=hit;
 }
 if(prev<.72&&p>=.72)Emit(3,0,1.09f,.45f);
 if(p>=1){
 Emit(1,hit==16?3:hit,.63f,.16f);burst[1]=age;burstMat[1]=hit;
 Recover();Mine();
 }
 }
 static Color Tint(int hex,float brightness){
 float exposure=(float)(.57+.43*day);
 if(warm)exposure=Math.Max(.93f,exposure);
 float k=brightness*exposure;
 return Color.FromArgb(Math.Min(255,(int)((hex>>16)*k)),Math.Min(255,(int)(((hex>>8)&255)*k)),Math.Min(255,(int)((hex&255)*k)));
 }
 static void Face(Graphics g,int c,params PointF[] v){
 using(var b=new SolidBrush(Tint(c,1)))g.FillPolygon(b,v);
 }
 static void Tile(Graphics g,int c,float x,float y,float w,float h){Box(g,Tint(c,1),x,y,w,h);}
 static PointF Pt(float x,float y){return new PointF(x,y);}
 static void Paw(Graphics g,int side,float reach){
 float positive=Math.Max(0,reach);
 float breathe=(float)Math.Sin(age*2.3);
 float dx=440-317*reach,dy=588-214*reach;
 dx+=(sway*side*(17+58*jog)-jog*36)*(1-positive);
 dy+=(1-positive)*(breathe*4+side*sway*(26+53*jog)-jog*29+pace*(float)Math.Cos(2*walk)*(6+7*jog)+compression*28+(float)Math.Min(24,Math.Max(-24,vy*3)));
 float x=640+side*dx;
 // A bent arm opens from the lower corner. The cuff is narrower than the elbow.
 float roll=-(31+positive*22+side*sway*(5+13*jog)+jog*11)*(float)Math.PI/180;
 float sc=1.04f-.17f*positive;
 var old=g.Save();g.TranslateTransform(x,dy);g.ScaleTransform(side*sc,sc);
 g.RotateTransform(roll*180/(float)Math.PI);
 Face(g,0x104249,Pt(-76,49),Pt(87,49),Pt(166,740),Pt(-119,740));
 Face(g,0x127770,Pt(-65,62),Pt(59,62),Pt(103,740),Pt(-102,740));
 Face(g,0x2eaba0,Pt(-62,64),Pt(27,64),Pt(51,740),Pt(-94,740));
 Face(g,0x55c6ad,Pt(-64,80),Pt(-46,80),Pt(-69,740),Pt(-96,740));
 Face(g,0x185e5e,Pt(58,60),Pt(82,60),Pt(155,740),Pt(102,740));
 Tile(g,0x238a7d,-43,148,38,26);Tile(g,0x40b7a3,-15,208,28,30);
 if(side>0&&ToolFor(hit)>0){
 Tile(g,0x422c24,-21,-198,37,176);Tile(g,0x995933,-15,-192,25,166);
 Tile(g,0xe2a757,-10,-185,7,160);
 if(ToolFor(hit)==1){Tile(g,0x51747b,-85,-189,114,62);Tile(g,0xc2d7d5,-93,-184,77,63);Tile(g,0xf2f7da,-105,-189,22,91);}
 else {Tile(g,0x568085,-92,-199,183,41);Tile(g,0xd1e0d3,-80,-198,158,16);for(int e=-1;e<=1;e+=2){Tile(g,0x85a0a2,e*88-14,-176,31,42);Tile(g,0xcde0df,e*104-10,-144,20,39);}}
 }
 // Padded timber-orange cuffs and matching brass tabs.
 Tile(g,0x6b3b31,-84,37,178,71);
 Tile(g,0xc05026,-80,42,170,57);Tile(g,0xf58638,-80,42,136,52);
 Tile(g,0xffbd57,-80,52,136,12);Tile(g,0xde652c,-80,80,136,14);
 Tile(g,0x793f2b,-19,64,34,34);Tile(g,0xffdc78,-14,68,24,23);Tile(g,0xd28336,-7,75,10,10);
 // Cuboid paw with a side plane, knuckles and inner thumb.
 Face(g,0xb68c5c,Pt(-69,-53),Pt(53,-73),Pt(82,-49),Pt(82,40),Pt(54,54),Pt(-69,54));
 Tile(g,0xf1d69e,-69,-56,125,100);
 Tile(g,0xffefc9,-68,-53,115,79);
 Face(g,0xfff7dc,Pt(-68,-54),Pt(-47,-76),Pt(56,-76),Pt(78,-54));
 Tile(g,0xdcb577,56,-53,22,86);Tile(g,0xe6c18a,-68,25,120,13);
 for(int n=0;n<3;n++){
 int u=-68+n*39;
 Tile(g,0xe1bc83,u,-60,38,47);Tile(g,0xfff2ce,u,-65,35,46);Tile(g,0xfffbe7,u,-65,35,10);
 }
 Tile(g,0xc59762,-85,-7,40,46);Tile(g,0xffe5af,-90,-14,39,45);Tile(g,0xfff3d2,-90,-14,39,15);
 g.Restore(old);
 }
 static void Hands(Graphics g){
 for(int j=0;j<2;j++){
 double t=age-burst[j];if(t<0||t>.275)continue;
 int c=colors[burstMat[j]];
 for(int i=0;i<9+j*5;i++){
 double a=i*2.399+2*j;float r=(float)(t*(220+(i*131)%410));
 float x=640+(float)Math.Cos(a)*r,y=360+(float)Math.Sin(a)*r+(float)(t*t*1470-t*170);
 float s=(float)((8+i%4*3)*(1-t/.28));Box(g,Tint(c,.74f+i%4*.18f),x,y,s,s);
 }}
 if(leftReach>rightReach){Paw(g,1,rightReach);Paw(g,-1,leftReach);}
 else{Paw(g,-1,leftReach);Paw(g,1,rightReach);}
 }
}

