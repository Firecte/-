using System;
using System.Drawing;
using System.Collections.Generic;

partial class Wilds {
 class Rest {public int kind;public double x,z,until;}
 List<Rest> resting=new List<Rest>();
 bool IsResting(Peer p,int kind,double t){
 for(int i=resting.Count-1;i>=0;i--){
 Rest a=resting[i];if(t>=a.until){resting.RemoveAt(i);continue;}
 if(a.kind==kind&&Sq(a.x-p.x,a.z-p.z)<23*23)return true;
 }
 return false;
 }
 public byte Hunt(Peer who,int id,double now){
 for(int i=0;i<all.Count;i++){
 Critter c=all[i];if(c.id!=id||c.kind==3)continue;
 double x=c.x-who.x,z=c.z-who.z,y=c.y+.45-who.y-1.55;
 double d=Math.Sqrt(x*x+z*z);
 if(d*d+y*y>5.1*5.1||x*Math.Sin(who.facing)+z*Math.Cos(who.facing)<d*.85)return 0;
 for(int j=1;j<24;j++){
 double t=j/24.0;
 if(routes.At((int)Math.Floor(who.x+x*t),(int)Math.Floor(who.y+1.55+y*t),(int)Math.Floor(who.z+z*t))!=0)return 0;
 }
 all.RemoveAt(i);resting.Add(new Rest{x=c.x,z=c.z,kind=c.kind,until=now+26});
 return (byte)c.kind;
 }
 return 0;
 }
}
partial class Grove {
 static int requestedHunt;
 static bool waitingHunt;
 static double huntAt;
 static Critter Quarry(){
 int u=(int)Math.Round(aimU*W/1280),v=(int)Math.Round(aimV*B/720);
 if(u<0||u>=W||v<0||v>=B)return null;
 int id=actorPixels[v*W+u];if(id==0)return null;
 foreach(var c in fauna)if(c.id==id&&c.kind!=3){
 double dx=c.x-X,dz=c.z-Z,dy=c.y+.46-Y-1.55;
 if(dx*dx+dz*dz+dy*dy<=22.09)return c;
 }
 return null;
 }
 static void HuntResult(int n){
 waitingHunt=false;
 if(n==0){Note("동물이 벗어났어요. 다시 조준하세요.");return;}
 Loot(n);
 }
 static void HuntNow(){
 if(waitingHunt||age<huntAt)return;
 Critter target=Quarry();if(target==null){Note("가까이 있는 토끼나 여우를 조준하세요.");return;}
 huntAt=age+.7;
 if(link==null){byte n=localWild.Hunt(Me("SOL"),target.id,age);HuntResult(n);if(n>0){fauna.Remove(target);Save();}}
 else{requestedHunt=target.id;waitingHunt=true;}
 }
}
