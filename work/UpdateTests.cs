using System;
using System.IO;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Drawing;
using System.Drawing.Imaging;
using System.Windows.Forms;
using System.Diagnostics;
partial class Grove {
 static void AimAt(Critter c){
 angle=Math.Atan2(c.x-X,c.z-Z);pitch=Math.Atan2(c.y+.42-Y-1.55,Math.Sqrt((c.x-X)*(c.x-X)+(c.z-Z)*(c.z-Z)));
 }
 static void UpdateTests(){
 Stage.Prepare();NetworkFireCooking();link=null;ResetPlay();mode=1;Stream();Wildlife(0);
 var nav=localWild.routes;
 for(int i=-2;i<=2;i++)for(int y=25;y<28;y++)Put(i,y,1,2);
 var path=nav.Search(new Routes.Cell(0,25,-1),0,25,2);
 bool around=false;foreach(var p in path)if(p.z==1&&Math.Abs(p.x)>2)around=true;
 Check(around,"detour around three-high wall");
 Check(!ClearSight(new Critter{x=.5,z=2.1,y=25}),"solid wall blocks chill");
 Put(0,25,1,0);Put(0,26,1,0);Put(0,27,1,0);
 Check(nav.Search(new Routes.Cell(0,25,-1),0,25,2).Count==3,"replan after wall edit");
 Check(nav.Step(0,25,1,1,0)<0,"no vertical teleport");
 ResetPlay();mode=1;Stream();third=true;Render();double start=cameraDistance;
 for(int y=24;y<=29;y++)for(int i=-2;i<=3;i++)Put(i,y,-2,1);
 age+=.02;Render();double near=cameraDistance;
 for(int y=24;y<=29;y++)for(int i=-2;i<=3;i++)Put(i,y,-2,0);
 age+=.02;Render();Check(near<1.6&&cameraDistance>near&&cameraDistance<start*.6,"camera occlusion and eased return");
 ResetPlay();mode=1;Stream();Track(2);Check(Shortage(goal,true).Contains("6개"),"counts bench prerequisite");bag[3]=6;bag[2]=3;Quick();Check(slot==6&&goal==2,"bench first");hit=Ray(.5,-.64,.84,true);Place();Quick();Check(gear==2&&goal<0,"quick craft and unpin");
 Adjust(4,0);Stage.Clear();Ambience.playing=false;Stage.Play(1,3,1,0,true);
 Check(Array.TrueForAll(Samples(4800),x=>x==0),"mute remote only");
 Stage.Play(1,3,1,0,false);Check(Array.Exists(Samples(4800),x=>x!=0),"local remains audible");
 Adjust(4,72);Adjust(5,40);Preferences.Save();Adjust(5,29);Preferences.Load();Check(Value(5)==40,"settings persisted");Adjust(5,50);
 ResetPlay();mode=1;Stream();Wildlife(0);
 using(var game=new Grove()){
 var rabbit=fauna.Find(c=>c.kind==1);AimAt(rabbit);Render();Check(Quarry()!=null,"visible rabbit");
 game.OnMouseDown(new MouseEventArgs(MouseButtons.Left,1,100,100,0));
 Check(!dig&&rabbitMeat==1&&fluff==1&&!fauna.Exists(c=>c.kind==1),"left click only and rabbit loot");
 var fox=fauna.Find(c=>c.kind==2);age+=1;X=2.55;Z=3.5;AimAt(fox);Render();
 Check(Quarry()!=null,"visible fox");game.OnMouseDown(new MouseEventArgs(MouseButtons.Left,1,100,100,0));
 Check(foxMeat==2&&pelts==1,"fox loot");
 game.OnMouseDown(new MouseEventArgs(MouseButtons.Left,1,100,100,0));Check(dig,"normal mining preserved");dig=false;
 }
 Meal(0,false);Check(roast==0,"requires heat");Put(2,25,2,5);Fire();Meal(0,false);Meal(1,false);Meal(4,false);
 Track(3);Save();ResetPlay();Join(null);Check(goal==3&&roast==1&&stew==1&&foxMeat==1&&lining,"persist loot, lining, tracking");
 life=55;heat=20;Meal(2,false);Check(life==100&&heat==50,"food recovery");
 mode=1;SetPixels(320);Render();Check(W==320&&B==180,"adaptive frame sizes");SetPixels(480);using(var target=new Bitmap(1152,648))using(var g=Graphics.FromImage(target)){
 var sw=Stopwatch.StartNew();var samples=new List<double>();
 for(int i=0;i<180;i++){double t=sw.Elapsed.TotalMilliseconds;angle+=.014;StepN(1);Render();Draw(g,1152,648);if(i>=10)samples.Add(sw.Elapsed.TotalMilliseconds-t);}
 samples.Sort();Console.WriteLine("render plus update ms median "+samples[85].ToString("F2")+" p95 "+samples[161].ToString("F2"));}
 }
 static void NetworkFireCooking(){
 string previousSave=save;
 try{
 link=null;ResetPlay();save=Path.Combine(folder,"network-fire-cooking.dat");mode=5;lootPage=true;Stream();
 rabbitMeat=foxMeat=1;Put(1,25,1,5);Fire();Check(warm,"campfire warms open inventory");
 var removed=new Frame();removed.changes.Add(new Block(1,25,1,0,5));Apply(removed);
 Check(mode==5&&!warm,"remote fire removal updates open inventory");
 Meal(0,false);Meal(1,false);
 Check(rabbitMeat==1&&foxMeat==1&&roast==0&&stew==0,"removed fire blocks cooking without consuming meat");
 var added=new Frame();added.changes.Add(new Block(1,25,1,5,0));Apply(added);
 Check(mode==5&&warm,"remote fire placement updates open inventory");
 Meal(0,false);Meal(1,false);
 Check(rabbitMeat==0&&foxMeat==0&&roast==1&&stew==1,"new fire permits cooking without leaving inventory");
 }finally{ResetPlay();save=previousSave;}
 }
 static void NetworkHunt(Link a,Link b,Peer p){
 var f=a.Poll(p,null);var rabbit=f.wild.Find(c=>c.kind==1);
 if(rabbit==null)throw new Exception("rabbit missing");
 var hunter=new Peer("SOL",rabbit.x,rabbit.y,rabbit.z-1.45);
 var result=a.Poll(hunter,null,null,rabbit.id);
 Check(result.hunted==1,"server hunting");
 Check(b.Poll(hunter,null,null,rabbit.id).hunted==0,"duplicate hunt rejected");
 }
 static void Tour(){
 Stage.Prepare();ResetPlay();link=null;mode=1;Stream();Wildlife(0);
 using(var sound=new MemoryStream())using(var video=File.Create("frames.bgr"))
 using(var frame=new Bitmap(960,540,PixelFormat.Format32bppRgb))using(var g=Graphics.FromImage(frame)){
 byte[] pixelsOut=new byte[960*540*4];
 for(int i=0;i<900;i++){
 if(i==0){X=.15;Z=1.51;}if(i<=70)AimAt(fauna.Find(c=>c.kind==1));if(i==70){HuntNow();Check(rabbitMeat==1,"rabbit in preview");}
 if(i==102){age+=1;X=2.5;Z=3.5;AimAt(fauna.Find(c=>c.kind==2));}
 if(i>=102&&i<=162)AimAt(fauna.Find(c=>c.kind==2));
 if(i==162){HuntNow();Check(foxMeat==2,"fox in preview");}
 if(i==202){Put(1,25,2,5);Fire();lootPage=true;mode=5;hint="";}
 if(i==238)Meal(0,false);if(i==258)Meal(1,false);if(i==280){Meal(4,false);Check(lining&&roast==1&&stew==1,"cooking and lining in preview");}
 if(i==316){lootPage=false;Track(2);bag[3]=4;bag[2]=1;}
 if(i==420){mode=6;audioRow=1;}
 if(i==543){mode=1;third=true;until=0;angle=0;pitch=-.14;Z=-5;X=.5;Y=25;keys.Add(Keys.W);}
 if(i==621)keys.Add(Keys.ShiftKey);
 if(i==674){keys.Clear();third=false;age=113;next=160;until=0;X=.5;Y=25;Z=-2.5;vxMove=vzMove=0;angle=0;pitch=-.12;Put(1,25,2,0);goal=-1;
 for(int k=0;k<=2;k++)for(int y=25;y<=26;y++)Put(k,y,1,2);
 FreshWild();Wildlife(0);}
 if(i>=674){var ghost=fauna.Find(c=>c.kind==3);if(ghost!=null){angle=Math.Atan2(ghost.x-X,ghost.z-Z);pitch=-.14;}}
 if(mode==1)StepN(1);
 if(mode!=5&&mode!=6)Render();else Ambience.playing=true;
 Draw(g,960,540);
 var data=frame.LockBits(new Rectangle(0,0,960,540),ImageLockMode.ReadOnly,PixelFormat.Format32bppRgb);
 Marshal.Copy(data.Scan0,pixelsOut,0,pixelsOut.Length);frame.UnlockBits(data);video.Write(pixelsOut,0,pixelsOut.Length);
 byte[] chunk=Samples(800);sound.Write(chunk,0,chunk.Length);
 if(i==60||i==150||i==230||i==303||i==362||i==477||i==605||i==831)frame.Save("demo"+i+".png",ImageFormatForTest());
 }
 Wav("game.wav",sound.ToArray());
 }
 }
}
