using System;
using System.IO;using System.Runtime.InteropServices;
using System.Drawing;
using System.Drawing.Imaging;
using System.Collections.Generic;
using System.Windows.Forms;
partial class Grove {
 static void StepN(int count){for(int i=0;i<count;i++)Tick(1.0/60);}
 static void FeatureTests(){
 Stage.Prepare();ResetPlay();Join(null);mode=1;
 Check(fauna.Count==4&&fauna.Exists(c=>c.kind==4)&&fauna.Exists(c=>c.kind==5),"forest occupants");
 bag[3]=17;bag[2]=14;bag[1]=9;bag[4]=5;berries=4;
 Make(1);Check(gear==0&&bag[3]==17,"workbench requirement");
 Make(0);Check(bag[6]==1&&slot==6,"bench craft");
 hit=Ray(.47,-.63,.79,true);Place();
 Check(Bench()&&bag[6]==0,"placed bench");mode=5;Shot("satchel");
 PackClick(1070,311);PackClick(1070,408);
 Check(gear==3&&ToolFor(3)==1&&ToolFor(2)==2&&bag[3]==9&&bag[2]==9,"tools and ingredients");
 mode=1;angle=.785;pitch=0;Render();Check(hit==3,"tree");
 dig=true;StepN(19);dig=false;Check(bag[3]==10,"faster harvest");StepN(20);
 Save();ResetPlay();Join(null);mode=1;Check(gear==3&&Bench()&&bag[3]==10,"save replay");
 angle=-.59;pitch=-.31;Render();Check(hit==2,"stone target");dig=true;StepN(24);dig=false;Check(bag[2]==10,"pick bonus");
 StepN(24);third=true;pitch=-.133;angle=0;Render();Check(external,"third person view");
 string old=Path.Combine(folder,"old.dat");
 LegacyRecord(old,101);
 ResetPlay();ReadWorld(old);Stream();Check(bag[3]==7&&pim==164&&gear==0&&vox[I(-2,25,3)]==0,"1.2 migration");
 ResetPlay();mode=1;Stream();keys.Add(Keys.W);StepN(34);Check(pace>.96&&jog<.01,"walking");
 keys.Add(Keys.ShiftKey);StepN(31);Check(jog>.94,"sprint");
 ResetPlay();mode=1;Stream();age=SunCycle.Day+4;next=age+46;StepN(365);
 Check(danger&&life<100,"night pursuit and chill");
 Put(1,25,0,5);StepN(200);Check(!danger&&warm,"fire refuge");age=SunCycle.Period+3;next=age+46;StepN(5);Check(!fauna.Exists(c=>c.kind==3),"dawn");
 Console.WriteLine("All feature checks passed.");
 }
 static void Showcase(){
 ResetPlay();link=null;Stage.Prepare();Stream();mode=1;third=true;
 using(var audio=new MemoryStream())using(var video=File.Create("frames.bgr"))
 using(var target=new Bitmap(960,540,PixelFormat.Format32bppRgb))using(var g=Graphics.FromImage(target)){
 byte[] v=new byte[960*540*4];
 for(int i=0;i<510;i++){
 if(i==0||i==69){keys.Clear();Z=-5.12;X=.5;Y=25;vy=0;pitch=-.15;angle=0;ground=true;Stream();FreshWild();keys.Add(Keys.W);if(i>0)keys.Add(Keys.ShiftKey);}
 if(i==123){keys.Clear();third=false;Z=.5;X=.5;Y=25;ground=true;vy=0;angle=0;pitch=-.22;FreshWild();Stream();}
 if(i==177){bag[3]=16;bag[2]=12;bag[1]=9;bag[4]=5;berries=4;Make(0);hit=Ray(.47,-.63,.79,true);Place();mode=5;hint="";slot=6;}
 if(i==197)Make(1);if(i==225)Make(2);
 if(i==251){mode=1;angle=Math.PI*.25;pitch=-.04;Render();}
 if(i==264)dig=true;if(i==275)dig=false;
 if(i==298){angle=0;pitch=-.18;age=SunCycle.FromLegacy(60);next=age+30;until=0;FreshWild();}
 if(i==352){age=SunCycle.FromLegacy(132);next=age+18;FreshWild();Wildlife(0);foreach(var c in fauna)if(c.kind==3)c.z=6.7;}
 if(i==440){Craft();hit=Ray(0,-.64,.78,true);Place();}
 if(mode==1)StepN(2);
 Render();Draw(g,960,540);
 var data=target.LockBits(new Rectangle(0,0,960,540),ImageLockMode.ReadOnly,PixelFormat.Format32bppRgb);
 Marshal.Copy(data.Scan0,v,0,v.Length);target.UnlockBits(data);video.Write(v,0,v.Length);
 byte[] chunk=Samples(Stage.Rate/captureFPS);audio.Write(chunk,0,chunk.Length);
 if(i==16||i==80||i==89||i==144||i==213||i==267||i==325||i==412||i==461)target.Save("scene"+i+".png",ImageFormatForTest());
 }
 Wav("game.wav",audio.ToArray());
 }
 }
 static void NetworkChecks(Link a,Link b,Peer me,Peer guest){
 guest.facing=3.14f;guest.stride=.95f;guest.run=guest.energy=1;guest.tool=2;
 Frame f=b.Poll(guest,null);Frame g=a.Poll(me,null);
 Check(f.wild.Count>=2&&g.wild[0].id==f.wild[0].id&&g.peers[0].run>.99&&g.peers[0].tool==2,"shared animals, tool and sprint");
 Apply(g);Interpolate(.21);Shot("online");
 sent=new Block(3,25,3,0,2);
 Frame stale=a.Poll(me,sent);
 Apply(stale);
 Check(stale.status==2&&bag[2]==0&&bag[3]==0&&!File.Exists(save),"initial material mismatch gives no reward");
 Check(a.Poll(me,new Block(3,25,3,2,0)).status==2,"cannot build over natural terrain");
 Check(b.Poll(guest,null).changes.Count==0,"rejected edits are not broadcast");
 var edit=new Block(2,25,1,16,0);
 Check(a.Poll(me,edit).status==1&&b.Poll(guest,null).changes.Exists(v=>v.m==16),"shared bench");
 Check(a.Poll(me,new Block(2,25,1,0,16)).status==1,"recover bench");
 b.Poll(guest,null);guest.tool=0;guest.run=guest.stride=guest.energy=0;
 }
}


