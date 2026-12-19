using System;
using System.IO;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

partial class Grove {
 static void CloseTests(){
 string oldFolder=folder,oldSave=save;Link oldLink=link;
 folder=Path.Combine(Net.root,"close-"+Guid.NewGuid().ToString("N"));
 Directory.CreateDirectory(folder);link=null;
 try{
 Stage.Prepare();
 CloseHuntCheck(false);CloseHuntCheck(true);CloseBlockCheck();
 }finally{ResetPlay();folder=oldFolder;save=oldSave;link=oldLink;}
 }
 static void CloseHuntCheck(bool delayed){
 ResetPlay();mode=1;waitingHunt=true;huntSent=42;
 save=Path.Combine(folder,delayed?"delayed-hunt.dat":"completed-hunt.dat");
 string path=save;
 Frame response=new Frame{time=1,hunted=(byte)(delayed?2:1)};
 using(var game=new Grove()){
 if(delayed){
 var completion=new TaskCompletionSource<Frame>();poll=completion.Task;
 var reply=new Thread(()=>{Thread.Sleep(80);completion.SetResult(response);});
 reply.IsBackground=true;reply.Start();
 try{game.OnFormClosing(new FormClosingEventArgs(CloseReason.UserClosing,false));}
 finally{reply.Join();}
 }else{
 poll=Task.FromResult(response);
 game.OnFormClosing(new FormClosingEventArgs(CloseReason.UserClosing,false));
 }
 Check(poll==null&&huntSent==0&&!waitingHunt,"close consumes "+(delayed?"delayed":"completed")+" hunt response");
 Check(delayed?foxMeat==2&&pelts==1:rabbitMeat==1&&fluff==1,"close awards hunt loot once");
 }
 ResetPlay();ReadWorld(path);
 Check(delayed?foxMeat==2&&pelts==1:rabbitMeat==1&&fluff==1,"close persists hunt loot");
 }
 static void CloseBlockCheck(){
 ResetPlay();mode=1;save=Path.Combine(folder,"block-close.dat");string path=save;
 sent=new Block(3,25,3,0,3);
 Frame response=new Frame{time=1,status=1};response.changes.Add(sent);
 poll=Task.FromResult(response);
 using(var game=new Grove()){
 game.OnFormClosing(new FormClosingEventArgs(CloseReason.UserClosing,false));
 Check(poll==null&&sent==null&&bag[3]==1,"close still applies block reward once");
 }
 ResetPlay();ReadWorld(path);
 Check(bag[3]==1&&edits.ContainsKey(Key(3,25,3))&&edits[Key(3,25,3)]==0,"close persists block reward and edit");
 }
}
