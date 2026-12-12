using System;
using System.IO;
using System.Drawing;
using System.Drawing.Imaging;
using System.Collections.Generic;
using System.Windows.Forms;
using System.Threading;
using System.Runtime.InteropServices;
partial class Grove{
 const int captureFPS=30;
 static byte[] Samples(int n){
 short[] a=new short[n*2];Stage.Mix(a,n);
 byte[] v=new byte[a.Length*2];Buffer.BlockCopy(a,0,v,0,v.Length);return v;
 }
 static void Wav(string file,byte[] raw){
 using(var w=new BinaryWriter(File.Create(file))){
 w.Write(0x46464952);w.Write(raw.Length+36);w.Write(0x45564157);w.Write(0x20746d66);
 w.Write(16);w.Write((short)1);w.Write((short)2);w.Write(48000);w.Write(192000);w.Write((short)4);w.Write((short)16);
 w.Write(0x61746164);w.Write(raw.Length);w.Write(raw);
 }}
 static void AudioTest(){
 Stage.Prepare();int tested=0;
 for(int k=0;k<6;k++)for(int m=k<3?1:0;m<=(k<3?14:0);m++)for(int i=0;i<4;i++){
 Stage.Clear();Stage.Play(k,m,1,0);var a=Samples(12000);
 int n=0;foreach(byte v in a)if(v!=0)n++;if(n>1000)tested++;
 }
 Check(tested==180,"180 audio clips");
 Stage.Clear();Stage.Play(0,6,1,-.8f);var stereo=Samples(4800);
 double l=0,r=0;for(int i=0;i<stereo.Length;i+=4){l+=Math.Abs((int)BitConverter.ToInt16(stereo,i));r+=Math.Abs((int)BitConverter.ToInt16(stereo,i+2));}
 Check(l>2.5*r,"directional pan");
 Stage.Clear();mode=1;Here(1,3,X+24,Y,Z,1);
 Check(Array.TrueForAll(Samples(4800),v=>v==0),"inaudible at distance");
 Stage.Start();Thread.Sleep(300);Console.WriteLine("waveOut buffers (silence): "+Stage.framesWritten);Stage.Stop();
 Stage.Clear();using(var a=new MemoryStream()){
 foreach(int m in new[]{6,9,10,3,2,4,11,7}){
 if(m==6||m==9||m==10){
 for(int j=0;j<4;j++){Stage.Play(0,m,1,(j%2==0?-.2f:.2f));a.Write(Samples(15840),0,15840*4);}
 }else{
 int gap=(int)(HarvestTime(m)*.56*48000);
 Stage.Play(1,m,1,-.18f);a.Write(Samples(gap),0,gap*4);
 Stage.Play(1,m,.6f,.18f);Stage.Play(2,m,1,0);a.Write(Samples(30240),0,30240*4);
 }
 a.Write(Samples(9400),0,9400*4);
 }
 Wav("materials.wav",a.ToArray());
 }
 }
  class Recorded {
 public Peer avatar;public Cue[] sounds;public Block edit;
 }
 static List<Recorded> movie=new List<Recorded>();
 static void Watch(){
 Stage.Prepare();
 Preview();
 Stage.Clear();ResetPlay();link=null;var ip=System.Net.IPAddress.Loopback;
 Hub hub=new Hub(ip);
 try{
 using(var viewer=new Link(ip,0,"SOL",Net.Identity("SOL")))
 using(var performer=new Link(ip,0,"BORA",Net.Identity("BORA"))){
 Join(viewer);mode=1;X=-3.7;Z=.3;Y=25;pitch=-.122;angle=1.5;Stream();Fire();
 performer.Poll(performer.spawn,null);
 using(var audio=new MemoryStream())using(var video=File.Create("observer.bgr"))
 using(var target=new Bitmap(960,540,PixelFormat.Format32bppRgb))using(var g=Graphics.FromImage(target)){
 byte[] v=new byte[960*540*4];
 for(int i=0;i<movie.Count;i++){
 var f=movie[i];
 angle=1.95-.58*Curve((i-3)/37.0)-.31*Curve((i-122)/34.0);
 var response=performer.Poll(f.avatar,f.edit,f.sounds);
 if(f.edit!=null)Check(response.status==1,"actor edit");
 Apply(viewer.Poll(Me("SOL"),null));Interpolate(1.0/30);age+=1.0/30;
 Render();Draw(g,960,540);
 var data=target.LockBits(new Rectangle(0,0,960,540),ImageLockMode.ReadOnly,PixelFormat.Format32bppRgb);
 Marshal.Copy(data.Scan0,v,0,v.Length);target.UnlockBits(data);video.Write(v,0,v.Length);
 byte[] chunk=Samples(Stage.Rate/captureFPS);audio.Write(chunk,0,chunk.Length);
 if(i==65||i==73||i==169)target.Save("watch"+i+".png",ImageFormatForTest());
 }
 Wav("observer.wav",audio.ToArray());
 }
 Check(edits.Count==4,"four synchronized edits");
 }}finally{hub.Stop();}
 }
 static void Preview(){
 Stage.Prepare();ResetPlay();link=null;mode=1;Z=-4.3;pitch=-.135;Stream();Render();
 double maxLeft=0,maxRight=0;
 using(var audio=new MemoryStream())using(var video=File.Create("frames.bgr"))
 using(var target=new Bitmap(960,540,PixelFormat.Format32bppRgb))using(var g=Graphics.FromImage(target)){
 byte[] v=new byte[960*540*4];
 for(int i=0;i<240;i++){
 if(i==4)keys.Add(Keys.W);if(i==35)keys.Clear();
 if(i>=35&&i<55){angle=Curve((i-35)/19.0)*Math.PI*.25;pitch=-.135+Curve((i-35)/19.0)*.114;}
 if(i==57)dig=true;
 if(i==74)dig=false;
 if(i>=82&&i<99)pitch=-.021+Curve((i-82)/16.0)*.256;
 if(i==99)dig=true;if(i==116)dig=false;
 if(i>=122&&i<157){
 angle=Math.PI*.25+Curve((i-122)/34.0)*(-.594-Math.PI*.25);
 pitch=.235+Curve((i-122)/34.0)*(-.31-.235);
 }
 if(i==160||i==193)dig=true;
 if(i==181||i==215)dig=false;
 if(i>=181&&i<193)angle=-.594-.193*Curve((i-181)/11.0);
 if(i>=216)pitch=-.31+.204*Curve((i-216)/23.0);
  int ox=hx,oy=hy,oz=hz,was=hit;
 Tick(1.0/60);Tick(1.0/60);
 Block change=(was>0&&vox[I(ox,oy,oz)]==0)?new Block(ox,oy,oz,0,(byte)was):null;
 movie.Add(new Recorded{avatar=Me("BORA"),sounds=outbound.ToArray(),edit=change});outbound.Clear();
 Render();Draw(g,960,540);
 maxLeft=Math.Max(maxLeft,leftReach);maxRight=Math.Max(maxRight,rightReach);
 var data=target.LockBits(new Rectangle(0,0,960,540),ImageLockMode.ReadOnly,PixelFormat.Format32bppRgb);
 Marshal.Copy(data.Scan0,v,0,v.Length);target.UnlockBits(data);video.Write(v,0,v.Length);
 byte[] chunk=Samples(Stage.Rate/captureFPS);audio.Write(chunk,0,chunk.Length);
 if(i==0||i==56||i==63||i==71||i==72||i==80||i==168||i==207||i==221){
 target.Save("f"+i+".png",ImageFormatForTest());Console.WriteLine("frame "+i+" hit "+hit+" bag "+bag[3]+"/"+bag[2]);}
 }
 Wav("game.wav",audio.ToArray());
 }
 Check(maxLeft>.98&&maxRight>.98,"both hands extend");
 Check(bag[3]>=2&&bag[2]>=2,"timed wood and stone harvest");
 }
 static void PeerTest(Link first,Link second,Link third,Peer me,Peer other){
 other.left=.98f;other.right=.21f;other.facing=(float)Math.PI;other.stride=.63f;
 var cues=new[]{new Cue(0,6,.86f),new Cue(1,3,.92f)};
 second.Poll(other,null,cues);
 var f=first.Poll(me,null);
 Check(f.cues.Count==2&&f.cues[1].material==3&&f.peers[0].left>.97f&&f.peers[0].stride>.62f,"remote step, contact, arms and stride");
 Apply(f);Interpolate(.13);Shot("partner");
 Check(second.Poll(other,null).cues.Count==0&&first.Poll(me,null).cues.Count==0,"no echo or replay");
 Check(third.Poll(me,null).cues.Count==0,"isolated audio");
 other.left=0;other.right=1;second.Poll(other,null,new[]{new Cue(1,2,.9f)});
 f=first.Poll(me,null);Check(f.cues.Count==1&&f.peers[0].right==1&&f.peers[0].left==0,"second hand");
 Apply(f);Interpolate(.12);
 other.left=other.right=other.stride=0;second.Poll(other,null);
 }
}


