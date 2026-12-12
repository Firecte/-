using System;
using System.Collections.Generic;
using System.IO;
using System.Drawing;
class Critter {
 public int health;
 public const double EscapeSeconds=2.35;
 public double escapeStart=-1,escapeHeading;
 public static int MaxHealth(int kind){return kind==1?2:kind==2?3:kind==4?1:0;}
 public int floor,gx,gy,gz,revision;public double nextPlan,y,tx,ty,tz,heading;
 public Queue<Routes.Cell> path;public int id,kind;public double x,z,dir,homeX,homeZ;public bool moving;
 public void Write(BinaryWriter w){
 w.Write(id);w.Write((byte)kind);w.Write(x);w.Write(z);w.Write((float)dir);w.Write(moving);w.Write((float)y);w.Write((byte)health);
 w.Write(escapeStart>=0);if(escapeStart>=0)w.Write(escapeStart);
 }
 public static Critter Read(BinaryReader r){
 Critter c=new Critter{id=r.ReadInt32(),kind=r.ReadByte(),x=r.ReadDouble(),z=r.ReadDouble(),dir=r.ReadSingle(),moving=r.ReadBoolean(),y=r.ReadSingle(),health=r.ReadByte()};
 if(c.health>MaxHealth(c.kind)||(MaxHealth(c.kind)>0&&c.health==0))throw new InvalidDataException();
 if(r.ReadBoolean()){
 c.escapeStart=r.ReadDouble();
 if(!(c.escapeStart>=0&&c.escapeStart<=int.MaxValue&&c.health<MaxHealth(c.kind)))throw new InvalidDataException();
 }
 if(!(c.y>=0&&c.y<80&&c.kind>=1&&c.kind<=5&&Math.Abs(c.x)<1000256&&Math.Abs(c.z)<1000256&&Math.Abs(c.dir)<7))throw new InvalidDataException();return c;
 }
 public Critter Copy(){return (Critter)MemberwiseClone();}
}
partial class Wilds {
 public Routes routes;
 public Wilds(int seed=4589){routes=new Routes(seed);}
 List<Critter> all=new List<Critter>();int seq;
 double last=-2;
 public HashSet<long> fires=new HashSet<long>();
 public void Change(long key,int m){routes.Set(key,m);if(m==5)fires.Add(key);else fires.Remove(key);}
 static double Sq(double x,double z){return x*x+z*z;}
 public void Tick(double time,ICollection<Peer> players){
 if(time-last<.05&&time>=last)return;
 double dt=Math.Min(.14,Math.Max(0,time-last));last=time;
 bool dark=SunCycle.IsNight(time);
 for(int i=all.Count-1;i>=0;i--){
 Critter c=all[i];Peer nearest=null;double d=55*55;
 foreach(Peer p in players){if(p.health==0)continue;double n=Sq(p.x-c.x,p.z-c.z);if(n<d){nearest=p;d=n;}}
 if(c.floor<0||nearest==null||!dark&&c.kind==3){all.RemoveAt(i);continue;}
 double a=nearest.x-c.x,b=nearest.z-c.z;
 if(c.kind==5){Flight(c,time,dt);continue;}
 if(c.escapeStart>=0){
 Escape(c,time,dt);
 c.y=Gently(c.y,c.floor,dt*8);
 continue;
 }
 double rate=0;
 if(c.kind==3){
 rate=d>1.6||Math.Abs(c.floor-nearest.y)>1?2.38:0;
 double closest=7*7;
 foreach(long key in fires){
 if(Math.Abs((byte)key-c.floor)>6)continue;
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
 if(c.kind==3){
 bool flee=rate>3;
 if(flee&&a*a+b*b<.01)a=1;
 double k=8/Math.Max(.1,Math.Sqrt(a*a+b*b));
 routes.Follow(c,time,dt,flee?c.x+a*k:nearest.x,flee?c.floor:(int)nearest.y,flee?c.z+b*k:nearest.z,rate);
 }else{
 c.moving=false;
 if(rate>0){
 double dir=Math.Atan2(a,b);
 for(int turn=0;turn<4;turn++){
 double rot=dir+turn*1.5707963,x=c.x+Math.Sin(rot)*rate*dt,z=c.z+Math.Cos(rot)*rate*dt;
 int h=Passage(c.x,c.floor,c.z,x,z);
 if(h<0)continue;
 c.x=x;c.z=z;c.floor=h;c.dir=rot>Math.PI?rot-2*Math.PI:rot;c.moving=true;break;
 }}}
 if(c.floor>=1)c.y+=Math.Sign(c.floor-c.y)*Math.Min(Math.Abs(c.floor-c.y),dt*5);
 }
 foreach(Peer p in players){
 if(p.health==0)continue;
 for(int kind=1;kind<=5;kind++){
 if(kind==3&&!dark)continue;
 int count=0;foreach(Critter c in all)if(c.kind==kind&&Sq(p.x-c.x,p.z-c.z)<23*23)count++;
 if(count>0||IsResting(p,kind,time))continue;
 double x=p.x+(kind==1?-.96:kind==2?2.1:kind==4?-2.82:kind==5?2.5:-.65),z=p.z+(kind==1?4.23:kind==2?6.3:kind==4?1.98:kind==5?4.9:11.8);
 int h=-1;
 for(int attempt=0;attempt<16;attempt++){
 h=routes.SpawnHeight((int)Math.Floor(x),(int)Math.Floor(z));if(h>0&&(kind==5||kind==3||routes.At((int)Math.Floor(x),h-1,(int)Math.Floor(z))!=11))break;
 h=-1;
 x=p.x+Math.Sin(attempt*2.4)*(kind==3?11:5);z=p.z+Math.Cos(attempt*2.4)*(kind==3?11:5);}
 if(h<0)continue;
 all.Add(new Critter{floor=h,y=kind==5?h+3:h,id=++seq,kind=kind,health=Critter.MaxHealth(kind),x=x,z=z,homeX=x,homeZ=z,dir=kind==1?2.5:-2.83});
 }}
 }
 public List<Critter> Near(Peer p){
 var visible=new List<Critter>();
 foreach(Critter c in all)if(c.floor>=1&&Sq(c.x-p.x,c.z-p.z)<42*42&&visible.Count<96)visible.Add(c.Copy());
 return visible;
 }
}
partial class Grove {
 static Wilds localWild=new Wilds();
 static List<Critter> fauna=new List<Critter>();
 static double localUpdate,shiver;
 static bool danger;
 static void FreshWild(){
 localWild=new Wilds(seed);foreach(var p in edits)localWild.Change(p.Key,p.Value);fauna.Clear();localUpdate=-1;danger=false;shiver=0;
 }
 static void Wildlife(double dt){
 if(Dead){danger=false;return;}
 if(link==null&&age>=localUpdate){
 var me=Me("SOL");localWild.Tick(age,new[]{me});SmoothWild(localWild.Near(me));localUpdate=age+.064;
 }
 danger=false;
 if(!warm)foreach(Critter c in fauna)if(c.kind==3){
 double a=c.x-X,b=c.z-Z;
 if(a*a+b*b<3.9&&Math.Abs(Y-c.y)<1.65&&ClearSight(c)){danger=true;break;}
 }
 if(danger){heat=Math.Max(0,heat-dt*6);
 if(age>=shiver){shiver=age+2.5;life-=7;Note("서리귀가 다가옵니다! 모닥불 곁으로 피하세요.");Ambience.Warn();}}
 }
 static bool ClearSight(Critter c){
 for(int i=1;i<16;i++){
 double t=i/16.0;
 int x=(int)Math.Floor(Mix(c.x,X,t)),z=(int)Math.Floor(Mix(c.z,Z,t)),y=(int)(Mix(c.y,Y,t)+1.0);
 if(y>=80||vox[I(x,y,z)]!=0)return false;
 }
 return true;
 }
 static void Animal(Critter c){
 double t=Clock+c.id,h=c.y;
 ImpactPose(ref c,ref h);
 P3 a=ScreenAt(c.x,h+.58,c.z);if(a.d<.2||a.d>39||a.x< -70||a.x>W+70)return;
 int trunk=vox[I((int)Math.Floor(c.x),(int)h,(int)Math.Floor(c.z))];if(trunk==3||trunk==4||trunk==12)return;
 double step=c.moving?Math.Sin(t*10):0;
 if(c.kind>=4){Bird(c,h,t);return;}
 double runTime=Clock-c.escapeStart;
 double sprint=c.escapeStart>=0&&c.moving?
   Math.Max(0,Math.Min(1,Math.Min((runTime-.15)/.19,(Critter.EscapeSeconds-runTime)/.44))):0;
 double stride=runTime*(c.kind==1?17:20),bound=Math.Max(0,Math.Sin(stride))*sprint;
 if(c.kind==1){
 Model(c.x,h+Math.Max(0,step)*.24*(1-sprint)+.395*bound,c.z,c.dir);
 lean=.2*sprint;
 Cube(0,.26,0,.385,.355,.546,0xf2e1cd);Cube(0,.44,.227,.41,.385,.34,0xffeddd);
 Cube(0,.32,-.316,.16,.16,.16,0xfffaf0);Cube(0,.406,.41,.096,.058,.04,0xec937e);
 for(int i=-1;i<=1;i+=2){
 double ear=-.14+.12*Math.Sin(t*3)+sprint*(.67+.19*Math.Cos(stride));
 Cube(.118*i,.76,.22,.105,.345,.115,0xffecd8,ear);
 Cube(.118*i,.774,.28,.056,.21,.036,0xf49c97,ear);
 Cube(.135*i,.5,.401,.046,.067,.027,0x302334);
 double kick=sprint*Math.Sin(stride+.5);
 Cube(.145*i,.095+.06*bound,-.113-.14*kick,.145,.18,.33,0xc7ab9b,.39*kick);
 Cube(.11*i,.079+.052*bound,.22+.078*kick,.122,.137,.17,0xffedda,-.34*kick);
 }}else if(c.kind==2){
 Model(c.x,h+.025*Math.Abs(step)+.165*bound,c.z,c.dir);
 lean=.16*sprint;
 Cube(0,.446,-.028,.436,.404,.854,0xd8642c);Cube(0,.633,.39,.491,.445,.455,0xec8331);
 Cube(0,.527,.589,.328,.182,.29,0xffe5bd);Cube(0,.571,.747,.136,.084,.059,0x271e26);
 double tail=.18*sprint*Math.Cos(stride-.5);
 Cube(0,.477+tail*.42,-.65,.224,.224,.558,0xe47028,-.24-tail);
 Cube(0,.574+tail*.77,-.973,.201,.197,.217,0xffe8be,-.24-tail);
 for(int i=-1;i<=1;i+=2){
 Cube(i*.157,.888,.331,.139,.194,.168,0x532e28);
 Cube(i*.153,.701,.62,.062,.069,.033,0x201821);
 for(int e=-1;e<=1;e+=2){
 double leg=step*e*i*.64*(1-sprint)+sprint*e*Math.Sin(stride+i*.28)*.96;
 Cube(i*.146,.169+.03*bound,e*.276+.14*Math.Sin(leg),.113,.317,.122,0x5b362a,leg);
 }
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
