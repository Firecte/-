using System;
using System.Collections.Generic;
using System.IO;
using System.Drawing;
class Critter {
 public int id,kind;public double x,z,dir,homeX,homeZ;public bool moving;
 public void Write(BinaryWriter w){w.Write(id);w.Write((byte)kind);w.Write(x);w.Write(z);w.Write((float)dir);w.Write(moving);}
 public static Critter Read(BinaryReader r){
 Critter c=new Critter{id=r.ReadInt32(),kind=r.ReadByte(),x=r.ReadDouble(),z=r.ReadDouble(),dir=r.ReadSingle(),moving=r.ReadBoolean()};
 if(!(c.kind>=1&&c.kind<=3&&Math.Abs(c.x)<1000256&&Math.Abs(c.z)<1000256&&Math.Abs(c.dir)<7))throw new InvalidDataException();return c;
 }
 public Critter Copy(){return (Critter)MemberwiseClone();}
}
class Wilds {
 List<Critter> all=new List<Critter>();int seq;
 double last=-2;
 public HashSet<long> fires=new HashSet<long>();
 public void Change(long key,int m){if(m==5)fires.Add(key);else fires.Remove(key);}
 static double Sq(double x,double z){return x*x+z*z;}
 public void Tick(double time,ICollection<Peer> players){
 if(time-last<.05&&time>=last)return;
 double dt=Math.Min(.14,Math.Max(0,time-last));last=time;
 bool dark=time%180>=110;
 for(int i=all.Count-1;i>=0;i--){
 Critter c=all[i];Peer nearest=null;double d=55*55;
 foreach(Peer p in players){double n=Sq(p.x-c.x,p.z-c.z);if(n<d){nearest=p;d=n;}}
 if(nearest==null||!dark&&c.kind==3){all.RemoveAt(i);continue;}
 double a=nearest.x-c.x,b=nearest.z-c.z;
 double rate=0;
 if(c.kind==3){
 rate=d>2.2?1.95:0;
 double closest=7*7;
 foreach(long key in fires){
 if(Math.Abs((byte)key-nearest.y)>6)continue;
 double dx=c.x-((key>>32)-2000000+.5),dz=c.z-(((key>>8)&0xffffff)-2000000+.5);
 double dist=Sq(dx,dz);if(dist<closest){closest=dist;a=dx;b=dz;rate=3.25;}
 }
 }else if(d<5.3){
 a=-a;b=-b;rate=c.kind==1?2.8:2.25;
 }else{
 double t=time*.59+c.id*3.82;
 a=c.homeX-c.x+Math.Cos(t)*2.48;b=c.homeZ-c.z+Math.Sin(t*.73)*2.48;
 rate=Math.Sin(time*.92+c.id)>.15?1.18:0;
 }
 c.moving=rate>0;
 if(rate>0||c.kind==3){
 c.dir=Math.Atan2(a,b);c.x+=dt*rate*Math.Sin(c.dir);c.z+=dt*rate*Math.Cos(c.dir);
 }
 }
 foreach(Peer p in players){
 for(int kind=1;kind<=(dark?3:2);kind++){
 int count=0;foreach(Critter c in all)if(c.kind==kind&&Sq(p.x-c.x,p.z-c.z)<23*23)count++;
 if(count>0)continue;
 double x=p.x+(kind==1?-.96:kind==2?2.1:-.65),z=p.z+(kind==1?4.23:kind==2?6.3:11.8);
 all.Add(new Critter{id=++seq,kind=kind,x=x,z=z,homeX=x,homeZ=z,dir=kind==1?2.5:-2.83});
 }}
 }
 public List<Critter> Near(Peer p){
 var visible=new List<Critter>();
 foreach(Critter c in all)if(Sq(c.x-p.x,c.z-p.z)<42*42&&visible.Count<96)visible.Add(c.Copy());
 return visible;
 }
}
partial class Grove {
 static Wilds localWild=new Wilds();
 static List<Critter> fauna=new List<Critter>();
 static double localUpdate,shiver;
 static bool danger;
 static void FreshWild(){
 localWild=new Wilds();fauna.Clear();localUpdate=-1;danger=false;shiver=0;
 }
 static void Wildlife(double dt){
 if(link==null&&age>=localUpdate){
 var me=Me("SOL");localWild.Tick(age,new[]{me});fauna=localWild.Near(me);localUpdate=age+.064;
 }
 danger=false;
 if(!warm)foreach(Critter c in fauna)if(c.kind==3){
 double a=c.x-X,b=c.z-Z;
 if(a*a+b*b<3.9&&Math.Abs(Y-FloorAt(c))<2.6){danger=true;break;}
 }
 if(danger){heat=Math.Max(0,heat-dt*6);
 if(age>=shiver){shiver=age+2.5;life-=7;Note("서리귀가 다가옵니다! 모닥불 곁으로 피하세요.");Ambience.Warn();}}
 }
 static int FloorAt(Critter c){
 int i=(int)Math.Floor(c.x),k=(int)Math.Floor(c.z);
 int j=Math.Max(16,Terrain(i,k));
 while(j>1&&vox[I(i,j,k)]==0)j--;
 while(j<H-2&&vox[I(i,j+1,k)]!=0&&vox[I(i,j+1,k)]!=4&&vox[I(i,j+1,k)]!=12&&vox[I(i,j+1,k)]!=3)j++;
 return j+1;
 }
 static void Animal(Critter c){
 double t=Clock+c.id,h=FloorAt(c);
 P3 a=ScreenAt(c.x,h+.58,c.z);if(a.d<.2||a.d>39||a.x< -70||a.x>W+70)return;
 int trunk=vox[I((int)Math.Floor(c.x),(int)h,(int)Math.Floor(c.z))];if(trunk==3||trunk==4||trunk==12)return;
 double step=c.moving?Math.Sin(t*10):0;
 if(c.kind==1){
 Model(c.x,h+Math.Max(0,step)*.24,c.z,c.dir);
 Cube(0,.26,0,.385,.355,.546,0xf2e1cd);Cube(0,.44,.227,.41,.385,.34,0xffeddd);
 Cube(0,.32,-.316,.16,.16,.16,0xfffaf0);Cube(0,.406,.41,.096,.058,.04,0xec937e);
 for(int i=-1;i<=1;i+=2){
 Cube(.118*i,.76,.22,.105,.345,.115,0xffecd8,-.14+.12*Math.Sin(t*3));
 Cube(.118*i,.774,.28,.056,.21,.036,0xf49c97,-.14+.12*Math.Sin(t*3));
 Cube(.135*i,.5,.401,.046,.067,.027,0x302334);
 Cube(.145*i,.095,-.113,.145,.18,.33,0xc7ab9b);Cube(.11*i,.079,.22,.122,.137,.17,0xffedda);
 }}else if(c.kind==2){
 Model(c.x,h+.025*Math.Abs(step),c.z,c.dir);
 Cube(0,.446,-.028,.436,.404,.854,0xd8642c);Cube(0,.633,.39,.491,.445,.455,0xec8331);
 Cube(0,.527,.589,.328,.182,.29,0xffe5bd);Cube(0,.571,.747,.136,.084,.059,0x271e26);
 Cube(0,.477,-.65,.224,.224,.558,0xe47028,-.24);Cube(0,.574,-.973,.201,.197,.217,0xffe8be,-.24);
 for(int i=-1;i<=1;i+=2){
 Cube(i*.157,.888,.331,.139,.194,.168,0x532e28);
 Cube(i*.153,.701,.62,.062,.069,.033,0x201821);
 for(int e=-1;e<=1;e+=2){Cube(i*.146,.169,e*.276,.113,.317,.122,0x5b362a,step*e*i*.64);}
 }}else{
 Model(c.x,h+.2+.123*Math.Sin(t*4),c.z,c.dir);
 brightness=.94;Cube(0,.65,0,.73,.81,.58,0x393064);
 Cube(0,.91,.06,.922,.547,.668,0x6557ac);Cube(0,.907,.397,.762,.344,.071,0x201e43);
 Cube(0,.43,.302,.16,.213,.04,unchecked((int)0xff6ff7ff));
 for(int i=-1;i<=1;i+=2){
 Cube(i*.21,.93,.446,.152,.112,.052,unchecked((int)0xff9bffff));
 Cube(i*.364,1.288,-.035,.142,.34,.134,0xa19cff,.37);
 Cube(i*.465,.55+.121*Math.Sin(t*4+i),.18,.185,.339,.26,0x8578df);
 Cube(i*.24,.182,.0,.18,.313,.237,0x524a90);
 }}
 }
}
