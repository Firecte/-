using System;
using System.IO;
using System.Drawing;
using System.Windows.Forms;
using System.Net;
using System.Threading;
using System.Diagnostics;
partial class Grove{
 static void Check(bool v,string label){if(!v)throw new Exception(label);Console.WriteLine("OK "+label);}
 static void Shot(string file){
 Render();using(var img=new Bitmap(1280,720)){using(var g=Graphics.FromImage(img))Draw(g,1280,720);img.Save(file+".png",ImageFormatForTest());}}
 static System.Drawing.Imaging.ImageFormat ImageFormatForTest(){return System.Drawing.Imaging.ImageFormat.Png;}
 static void Test(){
 try{Tests();}catch(Exception e){Console.WriteLine("FAIL "+e.GetType()+" "+e.Message+" "+e.StackTrace);Environment.ExitCode=1;}
 }
 static void Tests(){
 Application.EnableVisualStyles();
 Net.root=Path.Combine(Environment.CurrentDirectory,"test-"+Guid.NewGuid().ToString("N"));folder=Net.root;Net.port=41331;
 string[] args=Environment.GetCommandLineArgs();
 if(args.Length>1){
 switch(args[1]){
 case "pace":Paced();return;
 case "tour":Tour();return;
 case "expedition":Expedition();return;
 case "travel":TravelTests();return;
 case "improved":ImprovedTour();return;
 case "skyride":EnhancedTests();return;
 case "features":FeatureTests();UpdateTests();RecoveryTests();DeathTests();DisplayTests();TravelTests();EscapeTests();SunCycleTests();EnhancedTests();return;
 case "watch":Watch();return;
 }
 }
 Stage.Prepare();Stage.Start();Thread.Sleep(400);Console.WriteLine(Stage.driver+" buffers "+Stage.framesWritten);Stage.Stop();if(Environment.GetCommandLineArgs().Length>1){AudioTest();Preview();return;}ResetPlay();Stream();Render();
 using(var gate=new Gate())using(var img=new Bitmap(gate.Width,gate.Height)){
 gate.StartPosition=FormStartPosition.Manual;gate.Location=new Point(-8000,-8000);gate.ShowInTaskbar=false;gate.Show();Application.DoEvents();gate.Controls[0].Text="SOL";gate.DrawToBitmap(img,new Rectangle(0,0,img.Width,img.Height));img.Save("gate.png",ImageFormatForTest());}
 var ip=IPAddress.Loopback;Hub hub=new Hub(ip);
 byte[] a=Net.Identity("SOL"),b=Net.Identity("BORA"),c=Net.Identity("NARU");
 using(var first=new Link(ip,0,"Sol",a))
 using(var second=new Link(ip,0,"Bora",b))
 using(var third=new Link(ip,1,"Naru",c)){
 Join(first);mode=1;
 bool blocked=false;try{using(var t=new Link(ip,2,"sol",a)){} }catch(IOException){blocked=true;}Check(blocked,"unique online");
 blocked=false;try{using(var t=new Link(ip,1,"SOL",b)){} }catch(IOException){blocked=true;}Check(blocked,"ownership");
 // Stand to the east of the rabbit. Its escape route then stays on the clear side
 // of the berry bush at (1,25,4), even when rendering takes several wildlife ticks.
 Peer me=new Peer("SOL",.5,25,.5),friend=new Peer("BORA",.5,25,4.7);
 Check(second.Poll(friend,null).peers.Count==1,"same server");
 Check(third.Poll(me,null).peers.Count==0,"other server");
 Apply(first.Poll(me,null));Check(peers.Count==1&&peers[0].z==4.7,"movement");pitch=-.13;Shot("together");PeerTest(first,second,third,me,friend);NetworkChecks(first,second,me,friend);NetworkHunt(first,second,me);NetworkRide(first,second,me,friend);SeatTests(first,second,third,me,friend);
 for(int i=0;i<3;i++){hit=Ray(3/4.3,(25.5+i-Y-1.55)/4.3,3/4.3,true);Mine();sent=pending;pending=null;Apply(first.Poll(me,sent));}
 for(int i=-2;i>=-3;i--){hit=Ray(i/4.0,-1.05/4,3/4.0,true);Mine();sent=pending;pending=null;Apply(first.Poll(me,sent));}
 Check(bag[3]==3&&bag[2]==2,"gather");Craft();hit=Ray(0,-.53,.85,true);Place();sent=pending;pending=null;Apply(first.Poll(me,sent));Fire();Check(warm&&bag[5]==0,"craft fire");
 var frame=second.Poll(friend,null);Check(frame.changes.Count==6&&frame.changes[5].m==5,"broadcast");
 Check(second.Poll(friend,new Block(3,25,3,0,3)).status==2,"reject duplicate");
 Check(third.Poll(me,null).changes.Count==0,"isolated blocks");
 Z=-2.1;serverTime=SunCycle.Day+180;pitch=-.12;Shot("night");
 mode=4;Shot("map");mode=1;
 until=0;X=10.5;Z=28.5;Y=33;angle=-.54;pitch=-.27;serverTime=SunCycle.Day*.24;Stream();Fire();Shot("tower");X=-18;Z=57;Y=42;angle=2.6;pitch=-.42;Stream();Shot("summit");
 X=.5;Y=25;Z=.5;Save();
 RewardChecks(third);
 }
 Thread.Sleep(250);hub.Stop();Thread.Sleep(150);hub=new Hub(ip);
 using(var t=new Link(ip,0,"Sol",Net.Identity("SOL"))){Join(t);Check(warm&&edits.Count==7&&bag[3]==0,"restart");using(var game=new Grove()){game.timer.Stop();mode=1;using(var other=new Link(ip,0,"BORA",b)){other.Poll(new Peer("BORA",.9,25,5.4),null);for(int i=0;i<25;i++){game.Pump();Thread.Sleep(20);}Check(peers.Count==1&&peers[0].z==5.4,"live game polling");}}}
 using(var t=new Link(ip,2,"BORA",b)){Check(t.Poll(t.spawn,null).changes.Count==0,"third realm");}
 using(var lobby=new Gate()){
 lobby.StartPosition=FormStartPosition.Manual;lobby.Location=new Point(-8000,-8000);lobby.ShowInTaskbar=false;
 lobby.Shown+=(s,e)=>{lobby.Controls[0].Text="별빛";((Button)lobby.Controls[4]).PerformClick();((Button)lobby.Controls[5]).PerformClick();};
 using(var timeout=new System.Windows.Forms.Timer()){timeout.Interval=8000;timeout.Tick+=(s,e)=>lobby.Close();timeout.Start();
 Check(lobby.ShowDialog()==DialogResult.OK&&lobby.connected!=null&&lobby.connected.realm==2&&lobby.connected.id=="별빛","Korean ID and lobby UI");lobby.connected.Dispose();}
 }
 hub.Stop();
 }

 static void RewardChecks(Link player) {
    Join(player);
    var rabbit = fauna.Find(c => c.kind == 1);
    var hunter = new Peer(player.id, rabbit.x, rabbit.y, rabbit.z - 1.45);
    Check(player.Poll(hunter, null, null, rabbit.id).strike.remaining == 1, "nonlethal network hit");
    Thread.Sleep(710);
    sent = new Block(1, 25, 4, 0, 7);
    huntSent = rabbit.id;
    waitingHunt = true;
    Frame both = player.Poll(hunter, sent, null, huntSent);
    Check(both.status == 1 && both.strike.Killed && both.strike.kind == 1, "hunt and harvest accepted together");
    Apply(both);
    Apply(both);
    Check(berries == 4 && rabbitMeat == 1 && fluff == 1 && !waitingHunt,
          "one payout per confirmed request");
    ReadWorld(save);
    Check(berries == 4 && rabbitMeat == 1 && fluff == 1 && edits.Count == 0,
          "combined payout persisted without local realm edits");

    Peer me = player.spawn;
    sent = new Block(3, 25, 3, 0, 3);
    Apply(player.Poll(me, sent));
    ReadWorld(save);
    Check(bag[3] == 1, "confirmed harvest saved immediately");
    sent = new Block(2, 25, 1, 3, 0);
    Apply(player.Poll(me, sent));
    ReadWorld(save);
    Check(bag[3] == 0, "confirmed placement saved immediately");

    var fox = player.Poll(me, null).wild.Find(c => c.kind == 2);
    hunter = new Peer(player.id, fox.x, fox.y, fox.z - 1.45);
    for (int hp = 2; hp >= 1; hp--) {
        Thread.Sleep(710);
        Check(player.Poll(hunter, null, null, fox.id).strike.remaining == hp, "shared fox HP " + hp);
    }
    Thread.Sleep(710);
    huntSent = fox.id;
    waitingHunt = true;
    poll = System.Threading.Tasks.Task.FromResult(player.Poll(hunter, null, null, huntSent));
    using (var game = new Grove()) {
        mode = 1;
        game.OnFormClosing(new FormClosingEventArgs(CloseReason.UserClosing, false));
    }
    ReadWorld(save);
    Check(foxMeat == 2 && pelts == 1, "closing collects completed hunt-only response");

    sent = new Block(2, 25, 1, 0, 3);
    Frame late = player.Poll(me, sent);
    Check(late.status == 1, "host accepted edit just before death");
    Die();
    Check(EmptyPockets(), "LAN death clears all possessions");
    using (var game = new Grove()) {
        game.Mode(DeathMode);
        game.Respawn();
        Apply(late);
        Check(EmptyPockets() && edits[Key(2, 25, 1)] == 0, "late edit updates world without restoring loot");
        game.Mode(2);
    }
    ReadWorld(save);
    Check(!Dead && EmptyPockets(), "LAN revival does not restore previous inventory");
 }
}
