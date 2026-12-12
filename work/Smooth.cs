using System;
using System.Drawing;
using System.Threading;
using System.Runtime.InteropServices;
using System.Diagnostics;
using System.Windows.Forms;
using System.Collections.Generic;

partial class Grove {
 // Keep a single pending draw even if the machine cannot reach the requested cap.
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode)]static extern IntPtr CreateWaitableTimerEx(IntPtr attr,string name,uint flags,uint access);
 [DllImport("kernel32.dll")]static extern bool SetWaitableTimer(IntPtr h,ref long due,int period,IntPtr cb,IntPtr arg,bool resume);
 [DllImport("kernel32.dll")]static extern uint WaitForSingleObject(IntPtr h,uint ms);
 [DllImport("kernel32.dll")]static extern bool CloseHandle(IntPtr h);
 volatile bool animate;
 int queued;
 static int fps,frameCount;
 static double measured;
 static bool stats;
 int slow,fast;
 static readonly int[] renderWidths={320,384,480,640,768,960,1280};
 static int StartWidth { get { return Preferences.resolution==0?768:Preferences.resolution; } }
 static void SetPixels(int width){
 if(W==width)return;
 if(Array.IndexOf(renderWidths,width)<0)throw new ArgumentOutOfRangeException("width");
 int height=width*9/16;
 var nextImage=new Bitmap(width,height,System.Drawing.Imaging.PixelFormat.Format32bppRgb);
 bmp.Dispose();bmp=nextImage;W=width;B=height;
 }
 void Adapt(int measuredFPS){
 if(Preferences.resolution!=0)return;
 if(measuredFPS<Preferences.cap*.85){slow++;fast=0;}else{slow=0;if(measuredFPS>=Preferences.cap*.96)fast++;else fast=0;}
 int index=Array.IndexOf(renderWidths,W);
 if(slow>=2&&index>0){SetPixels(renderWidths[index-1]);slow=fast=0;}
 if(fast>=9&&W<960){SetPixels(renderWidths[index+1]);slow=fast=0;}
 }
 void SelectResolution(int width){
 Preferences.resolution=width;
 slow=fast=0;
 SetPixels(StartWidth);
 Render();Preferences.Save();Invalidate();
 }
 void BeginLoop(){
 animate=true;measured=watch.Elapsed.TotalSeconds;fps=frameCount=0;
 var t=new Thread(FrameLoop);t.IsBackground=true;t.Name="Ember Grove pacing";t.Start();
 }
 void FrameLoop(){
 IntPtr h=Environment.OSVersion.Platform==PlatformID.Win32NT
     ? CreateWaitableTimerEx(IntPtr.Zero,null,2,0x1F0003) : IntPtr.Zero;
 try{
 double due=watch.Elapsed.TotalSeconds;
 MethodInvoker paint=delegate{
 try{if(animate&&!IsDisposed)Step(null,EventArgs.Empty);}finally{Interlocked.Exchange(ref queued,0);}
 };
 while(animate){
 double now=watch.Elapsed.TotalSeconds,extra=due-now;
 if(extra>.0001){
 long ticks=-(long)(extra*10000000);
 if(h!=IntPtr.Zero&&SetWaitableTimer(h,ref ticks,0,IntPtr.Zero,IntPtr.Zero,false))WaitForSingleObject(h,70);
 else Thread.Sleep(Math.Max(1,(int)(extra*1000)));
 continue;
 }
 if(Interlocked.CompareExchange(ref queued,1,0)==0){
 if(!animate)break;
 BeginInvoke(paint);due=Math.Max(due+1.0/(mode==1?Preferences.cap:20),now+.0001);
 }else due=now+.001;
 }
 }catch(InvalidOperationException){}finally{if(h!=IntPtr.Zero)CloseHandle(h);}
 }
 static double cameraDistance=-1,cameraStamp,stepRise,vxMove,vzMove;
 static float bodyAlpha=1;
 static bool FreeCamera(double x,double y,double z){
 if(y<.19||y>79.79)return false;
 for(int i=(int)Math.Floor(x-.17);i<=x+.17;i++)for(int k=(int)Math.Floor(z-.17);k<=z+.17;k++)
 for(int j=(int)(y-.17);j<=y+.17;j++)if(vox[I(i,j,k)]!=0)return false;
 return true;
 }
 static void Camera(){
 double dt=Math.Max(0,Math.Min(.1,age-cameraStamp));cameraStamp=age;
 double offset=ride==0?.304:0;
 eyeX=X;eyeY=Y+1.55-stepRise+Seat(ride)+ImpactLift();eyeZ=Z;external=false;aimU=640;aimV=360;
 if(!third){cameraDistance=-1;SeatCamera();if(ride!=0){eyeY-=.22;eyeX+=.17*si;eyeZ+=.17*co;}return;}
 double max=(ride==0?2.72:ride==3?6.55:4.1)+.04*Preferences.values[6],safe=0;
 double dx=-si*cp+co*offset-si*sp*.003,dy=-sp+cp*.003,dz=-co*cp-si*offset-co*sp*.003;
 for(double a=.06;a<max+.06;a+=.06){
 double d=Math.Min(max,a);
 if(!FreeCamera(eyeX+dx*d,eyeY+dy*d,eyeZ+dz*d))break;
 safe=d;
 }
 if(cameraDistance<0)cameraDistance=safe;
 double goal=safe<max-.02?Math.Max(0,safe-.27):max;
 cameraDistance=Math.Min(safe,Mix(cameraDistance,goal,1-Math.Exp(-dt*(goal<cameraDistance?23:5.6))));
 eyeX+=dx*cameraDistance;eyeY+=dy*cameraDistance;eyeZ+=dz*cameraDistance;
 bodyAlpha=Curve((cameraDistance-.72)/1.37);
 external=cameraDistance>.72;
 double reach=hit==0?5:Math.Sqrt((hx+.5-X)*(hx+.5-X)+(hy+.5-Y-1.55)*(hy+.5-Y-1.55)+(hz+.5-Z)*(hz+.5-Z));
 P3 dot=ScreenAt(X+si*cp*reach,Y+1.55+sp*reach,Z+co*cp*reach);
 aimU=dot.x*1280/W;aimV=dot.y*720/B;
 }
 static bool drawingSelf;
 static int[] dither={0,8,2,10,12,4,14,6,3,11,1,9,15,7,13,5};
 static void SmoothWild(List<Critter> group){
 foreach(Critter c in group){
 c.tx=c.x;c.ty=c.y;c.tz=c.z;c.heading=c.dir;
 foreach(Critter old in fauna)if(c.id==old.id&&Math.Abs(old.x-c.x)+Math.Abs(old.z-c.z)<3){
 c.x=old.x;c.y=old.y;c.z=old.z;c.dir=old.dir;break;}
 }
 fauna=group;
 }
 static void SmoothActors(double dt){
 double w=1-Math.Exp(-dt*18);
 foreach(var c in fauna){
 c.x=Mix(c.x,c.tx,w);c.y=Mix(c.y,c.ty,w);c.z=Mix(c.z,c.tz,w);c.dir+=Math.IEEERemainder(c.heading-c.dir,2*Math.PI)*w;
 }
 foreach(var p in peers){
 p.x=Mix(p.x,p.tx,w);p.y=Mix(p.y,p.ty,w);p.z=Mix(p.z,p.tz,w);p.facing+=(float)(Math.IEEERemainder(p.heading-p.facing,2*Math.PI)*w);
 }}
}
