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
 Stage.Prepare();link=null;ResetPlay();mode=1;Stream();Wildlife(0);
 var nav=localWild.routes;
 for(int i=-2;i<=2;i++)for(int y=25;y<28;y++)Put(i,y,1,2);
 var hidden=fauna.Find(c=>c.kind==1);
 AimAt(hidden);
 Check(!localWild.Hunt(Me("SOL"),hidden.id,age).Hit&&localWild.Near(Me("SOL")).Find(c=>c.id==hidden.id).health==2,
       "solid wall prevents a wound even with correct aim");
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
 Shot("animal-health");
 var click=new MouseEventArgs(MouseButtons.Left,1,100,100,0);
 game.OnMouseDown(click);
 Check(!dig&&rabbit.health==1&&rabbitMeat==0&&fluff==0,"first rabbit hit wounds without loot");
 game.OnMouseDown(click);
 Check(rabbit.health==1&&rabbitMeat==0,"rapid clicks respect swing delay");
 Motion(.14);
 Check(rightReach>.95&&!dig,"swing without digging");
 Shot("hunt");
 age+=.8;game.OnMouseDown(click);
 Check(!dig&&rabbitMeat==1&&fluff==1&&!fauna.Exists(c=>c.kind==1),"second hit kills rabbit and pays once");
 var fox=fauna.Find(c=>c.kind==2);age+=1;X=2.55;Z=3.5;AimAt(fox);Render();
 Check(Quarry()==fox,"visible fox");
 for(int hp=2;hp>=1;hp--){
 game.OnMouseDown(click);
 Check(fox.health==hp&&foxMeat==0&&pelts==0,"fox remains alive at "+hp+" HP");
 age+=.8;
 }
 game.OnMouseDown(click);
 Check(foxMeat==2&&pelts==1&&!fauna.Exists(c=>c.kind==2),"third hit kills fox and pays once");
 game.OnMouseDown(click);Check(dig,"normal mining preserved");dig=false;
 }
 Meal(0,false);Check(roast==0,"requires heat");Put(2,25,2,5);Fire();Meal(0,false);Meal(1,false);Meal(4,false);
 Track(3);Save();ResetPlay();Join(null);Check(goal==3&&roast==1&&stew==1&&foxMeat==1&&lining,"persist loot, lining, tracking");
 life=55;heat=20;Meal(2,false);Check(life==100&&heat==50,"food recovery");
 mode=1;SetPixels(320);Render();Check(W==320&&B==180,"adaptive frame sizes");SetPixels(480);using(var target=new Bitmap(1152,648))using(var g=Graphics.FromImage(target)){
 var sw=Stopwatch.StartNew();var samples=new List<double>();
 for(int i=0;i<180;i++){double t=sw.Elapsed.TotalMilliseconds;angle+=.014;StepN(1);Render();Draw(g,1152,648);if(i>=10)samples.Add(sw.Elapsed.TotalMilliseconds-t);}
 samples.Sort();Console.WriteLine("render plus update ms median "+samples[85].ToString("F2")+" p95 "+samples[161].ToString("F2"));}
 }
 static Peer FollowRabbit(Critter c){
 return new Peer("SOL",c.x+1.45,c.y,c.z){facing=(float)(-Math.PI/2)};
 }
 static void NetworkHunt(Link a,Link b,Peer p){
 var rabbit=a.Poll(p,null).wild.Find(c=>c.kind==1);
 if(rabbit==null)throw new Exception("rabbit missing");
 var hunter=new Peer("SOL",rabbit.x,rabbit.y,rabbit.z-1.45);
 hunter.health=0;
 var denied=a.Poll(hunter,new Block(1,25,4,0,7),null,rabbit.id);
 // Keep the observer alive. A tick with no living peers despawns nearby wildlife.
 var observed=b.Poll(p,null);
 Check(!denied.strike.Hit&&denied.status==2&&observed.peers[0].health==0,"dead player cannot hunt or gather");
 rabbit=observed.wild.Find(c=>c.kind==1);
 Check(rabbit!=null&&rabbit.health==2,"living observer sees an uninjured rabbit");
 hunter=FollowRabbit(rabbit);
 var first=a.Poll(hunter,null,null,rabbit.id);
 Check(first.impacts.Count==1&&first.impacts[0].id==rabbit.id&&!first.impacts[0].final,"host sends confirmed contact");
 Check(first.strike.Hit&&!first.strike.Killed&&first.strike.remaining==1,"server wounds rabbit");
 Check(!a.Poll(hunter,null,null,rabbit.id).strike.Hit,"host enforces real-time cooldown");
 // Let the animal move, then use the second player's latest snapshot to aim again.
 System.Threading.Thread.Sleep(70);
 var observer=b.Poll(hunter,null);
 Check(observer.impacts.Count==1&&observer.impacts[0].id==rabbit.id,"other player receives contact");
 Check(observer.peers[0].health==100,"peer revival visible");
 var shared=observer.wild.Find(c=>c.id==rabbit.id);
 Check(shared!=null&&shared.health==1,"injury visible to second player");
 var finish=b.Poll(FollowRabbit(shared),null,null,rabbit.id);
 Check(finish.impacts.Count==1&&finish.impacts[0].final,"last hit event after despawn, no repeat");
 Check(finish.strike.Killed&&finish.strike.kind==1&&!finish.wild.Exists(c=>c.id==rabbit.id),"only final hit earns loot");
 System.Threading.Thread.Sleep(710);
 Check(!a.Poll(hunter,null,null,rabbit.id).strike.Hit,"duplicate hunt rejected after cooldown");
 }
 static bool EmptyPockets(){
 return pim==0&&berries==0&&Array.TrueForAll(bag,item=>item==0)&&gear==0&&toolMode==0&&
 quail==0&&skewers==0&&rabbitMeat==0&&foxMeat==0&&fluff==0&&pelts==0&&roast==0&&stew==0&&!lining&&!offer;
 }
 static void DeathTests(){
 link=null;ResetPlay();mode=1;Stream();
 age=SunCycle.Day+5;next=age+35;X=3.5;Z=-2.5;heat=0;life=.05;
 for(int i=1;i<bag.Length;i++)bag[i]=i;
 pim=80;gear=3;toolMode=2;berries=5;offer=true;
 quail=skewers=rabbitMeat=foxMeat=fluff=pelts=roast=stew=1;lining=true;
 Put(-2,25,3,0);
 Save();
 Check(HealthPoints==1,"positive health never shown as zero");
 using(var game=new Grove()){
 frameCheck=true;
 game.last=game.watch.Elapsed.TotalSeconds-.02;
 game.Step(null,EventArgs.Empty);
 frameCheck=false;
 Check(mode==DeathMode,"frame loop opens death screen");
 }
 Check(Dead&&life==0&&Me("SOL").health==0,"zero health is death, not automatic respawn");
 Check(EmptyPockets(),"death clears all PIM, items, tools, food and worn lining");
 double stopped=age;
 Tick(1);
 Check(age==stopped&&X==3.5,"dead player simulation is paused");
 Join(null);
 using(var game=new Grove()){
 game.Mode(1);
 Check(mode==DeathMode&&Dead&&EmptyPockets(),"death and item loss persist on re-entry");
 Shot("death");
 game.OnKeyDown(new KeyEventArgs(Keys.Escape));
 game.OnKeyDown(new KeyEventArgs(Keys.E));
 game.OnMouseDown(new MouseEventArgs(MouseButtons.Left,1,100,100,0));
 Check(mode==DeathMode&&Dead&&!dig&&EmptyPockets(),"normal controls cannot bypass death");
 game.OnKeyDown(new KeyEventArgs(Keys.Enter));
 Check(mode==1&&life==100&&heat==100&&X==.5&&Z==.5&&age==SunCycle.Period,"explicit revival at dawn");
 game.Mode(2);
 }
 Join(null);
 Check(!Dead&&EmptyPockets()&&vox[I(-2,25,3)]==0,"revival saves empty inventory but keeps world changes");
 using(var game=new Grove()){
 Die();game.Mode(DeathMode);
 game.OnMouseDown(new MouseEventArgs(MouseButtons.Left,1,game.ClientSize.Width*515/1280,game.ClientSize.Height*455/720,0));
 Check(mode==1&&!Dead,"scaled revive button");
 game.Mode(2);
 }

 }
 static void Tour(){
 Stage.Prepare();ResetPlay();link=null;mode=1;Stream();Wildlife(0);localWild.UseReactionSeed(0);
 using(var sound=new MemoryStream())using(var video=File.Create("frames.bgr"))
 using(var frame=new Bitmap(960,540,PixelFormat.Format32bppRgb))using(var g=Graphics.FromImage(frame)){
 byte[] pixelsOut=new byte[960*540*4];
 for(int i=0;i<900;i++){
 if(i==0){X=.15;Z=1.51;}if(i<=70)AimAt(fauna.Find(c=>c.kind==1));if(i==25)HuntNow();if(i==70){age+=.75;HuntNow();Check(rabbitMeat==1,"rabbit in preview");}
 if(i==102){age+=1;X=2.5;Z=3.5;AimAt(fauna.Find(c=>c.kind==2));}
 if(i>=102&&i<=162)AimAt(fauna.Find(c=>c.kind==2));
 if(i==108||i==135){age+=.75;HuntNow();}
 if(i==162){age+=.75;HuntNow();Check(foxMeat==2,"fox in preview");}
 if(i==202){Put(1,25,2,5);Fire();lootPage=true;mode=5;hint="";}
 if(i==238)Meal(0,false);if(i==258)Meal(1,false);if(i==280){Meal(4,false);Check(lining&&roast==1&&stew==1,"cooking and lining in preview");}
 if(i==316){lootPage=false;Track(2);bag[3]=4;bag[2]=1;}
 if(i==420){mode=6;audioRow=1;}
 if(i==543){mode=1;third=true;until=0;angle=0;pitch=-.14;Z=-5;X=.5;Y=25;keys.Add(Keys.W);}
 if(i==621)keys.Add(Keys.ShiftKey);
 if(i==674){keys.Clear();third=false;age=SunCycle.Day+3;next=age+47;until=0;X=.5;Y=25;Z=-2.5;vxMove=vzMove=0;angle=0;pitch=-.12;Put(1,25,2,0);goal=-1;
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
