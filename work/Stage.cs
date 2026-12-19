using System;
using System.IO;
using System.Reflection;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Threading;

// Mix overlapping footsteps, contact and debris into a single, private stereo output.
static partial class Stage {
 public const int Rate=48000;
 const int Chunk=576;
 static short[][] bank=new short[6*15*4][];
 static int[] seq=new int[90];
 struct Voice {public short[] data;public int pos,channel;public float l,r;}
 static Voice[] voices=new Voice[48];
 static int voice;
 static object guard=new object();
 static float[] scratch=new float[Chunk*2];
 static volatile int level=75;
 static int resume=75;
 public static int Level{get{return level;}}
 public static bool ready;
 public static int framesWritten; public static string driver="initializing";
 public static void Prepare(){
 if(bank[4]!=null)return;Ambience.Prepare();
 using(var r=new BinaryReader(Assembly.GetExecutingAssembly().GetManifestResourceStream("Foley.pcm"))){
 while(r.BaseStream.Position<r.BaseStream.Length){
 int index=(r.ReadByte()*15+r.ReadByte())*4+r.ReadByte(),n=r.ReadInt32();
 short[] a=new short[n];Buffer.BlockCopy(r.ReadBytes(n*2),0,a,0,n*2);
 if(index<60){float z=0;for(int j=0;j<n;j++){z+=(a[j]-z)*.43f;a[j]=(short)z;}}
 bank[index]=a;
 }}
 }
 public static void Master(int value){level=value;if(level>0)resume=level;}
 public static void LevelKey(int change){
 if(change==0)level=level==0?resume:0;
 else level=Math.Max(0,Math.Min(100,level+change));
 if(level>0)resume=level;
 if(level==0)Clear();WriteVolume();}
 public static void WriteVolume(){
 try{Directory.CreateDirectory(Net.root);File.WriteAllText(Path.Combine(Net.root,"volume.txt"),level.ToString());}catch(IOException){}catch(UnauthorizedAccessException){}
 }
 public static void LoadVolume(){
 try{int n=int.Parse(File.ReadAllText(Path.Combine(Net.root,"volume.txt")));if(n>=0&&n<=100)Master(n);}catch{}
 }
 public static void Clear(){lock(guard)Array.Clear(voices,0,voices.Length);}
 public static void Play(int kind,int mat,float gain,float pan,bool remote=false){
 if(level==0||gain<.005f||kind<0||kind>5||mat<0||mat>14)return;
 int key=kind*15+mat;
 lock(guard){
 short[] a=bank[key*4+((seq[key]++)&3)];if(a==null)return;
 float g=gain*(kind==0?.26f:kind==1?.56f:kind==2?.72f:kind==3?.135f:kind==4?.23f:.48f);
 pan=Math.Min(.97f,Math.Max(-.97f,pan));
 voices[voice]=new Voice{data=a,channel=remote?4:3,l=g*(float)Math.Sqrt(1-pan),r=g*(float)Math.Sqrt(1+pan)};
 voice=(voice+1)%voices.Length;
 }}
 public static void Mix(short[] output,int frames){
 if(scratch.Length<frames*2)Array.Resize(ref scratch,frames*2);
 Array.Clear(scratch,0,2*frames);
 lock(guard){
 for(int i=0;i<voices.Length;i++){
 Voice v=voices[i];if(v.data==null)continue;
 int n=Math.Min(frames,v.data.Length-v.pos);float levelBus=Preferences.Gain(v.channel);
 for(int j=0;j<n;j++){float f=v.data[v.pos++]*levelBus;scratch[j*2]+=f*v.l;scratch[j*2+1]+=f*v.r;}
 if(v.pos==v.data.Length)v.data=null;voices[i]=v;
 }}
 Ambience.Mix(scratch,frames);float k=level*.01f;
 for(int j=0;j<2*frames;j++){
 double a=scratch[j]*k;
 if(Math.Abs(a)>24500)a=Math.Sign(a)*(24500+8100*Math.Tanh((Math.Abs(a)-24500)/8100));
 output[j]=(short)a;
 }}
 [StructLayout(LayoutKind.Sequential,Pack=2)]
 struct Format{public ushort type,channels;public uint rate,avg;public ushort align,bits,extra;}
 [StructLayout(LayoutKind.Sequential)]
 struct Header{public IntPtr data;public uint size,recorded;public IntPtr user;public uint flags,loops;public IntPtr next,reserved;}
 [DllImport("winmm.dll")]static extern int waveOutOpen(out IntPtr device,uint id,ref Format format,IntPtr callback,IntPtr instance,uint flags);
 [DllImport("winmm.dll")]static extern int waveOutPrepareHeader(IntPtr d,IntPtr h,int size);
 [DllImport("winmm.dll")]static extern int waveOutWrite(IntPtr d,IntPtr h,int size);
 [DllImport("winmm.dll")]static extern int waveOutReset(IntPtr d);
 [DllImport("winmm.dll")]static extern int waveOutUnprepareHeader(IntPtr d,IntPtr h,int size);
 [DllImport("winmm.dll")]static extern int waveOutClose(IntPtr d);
 static Thread worker;
 static volatile bool live;
 public static void Start(){
 if(worker!=null)return;
 Prepare();Clear();Preferences.Load();LoadVolume();
 live=true;worker=new Thread(Feed);worker.IsBackground=true;worker.Name="EmberGrove audio";worker.Start();
 }
 public static void Stop(){
 Ambience.playing=false;live=false;if(worker!=null&&worker.Join(1200))worker=null;Clear();
 }
 static void Feed(){
 Format fmt=new Format{type=1,channels=2,rate=Rate,avg=Rate*4,align=4,bits=16};
 IntPtr dev=IntPtr.Zero;
 IntPtr[] header=new IntPtr[3],data=new IntPtr[3];int size=Marshal.SizeOf(typeof(Header)),flags=(int)Marshal.OffsetOf(typeof(Header),"flags");
 short[] buffer=new short[Chunk*2];
 using(var notify=new AutoResetEvent(false)){
 try{
 int open=waveOutOpen(out dev,0xffffffff,ref fmt,notify.SafeWaitHandle.DangerousGetHandle(),IntPtr.Zero,0x50000); driver="waveOutOpen "+open; if(open!=0)return;
 for(int i=0;i<3;i++){
 header[i]=Marshal.AllocHGlobal(size);data[i]=Marshal.AllocHGlobal(Chunk*4);
 Marshal.StructureToPtr(new Header{data=data[i],size=Chunk*4},header[i],false);
 int prepare=waveOutPrepareHeader(dev,header[i],size);if(prepare!=0){driver="prepare "+prepare;return;}
 }
 ready=true;
 for(int i=0;live;i=(i+1)%3){
 while(live&&(Marshal.ReadInt32(header[i],flags)&16)!=0)notify.WaitOne(30);
 if(!live)break;
 Mix(buffer,Chunk);Marshal.Copy(buffer,0,data[i],buffer.Length);
 int write=waveOutWrite(dev,header[i],size);if(write!=0){driver="write "+write;break;}
 System.Threading.Interlocked.Increment(ref framesWritten);
 }
 }catch(Exception ex){driver=ex.Message;}
 finally{
 ready=false;
 if(dev!=IntPtr.Zero){
 waveOutReset(dev);
 for(int i=0;i<3;i++)if(header[i]!=IntPtr.Zero){
 waveOutUnprepareHeader(dev,header[i],size);Marshal.FreeHGlobal(header[i]);Marshal.FreeHGlobal(data[i]);}
 waveOutClose(dev);
 }
 }
 }}
}

