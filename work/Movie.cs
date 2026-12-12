using System;
using System.IO;
using System.Runtime.InteropServices;
class Movie{
 [DllImport("mfplat.dll")]static extern int MFStartup(int version,int flags);
 [DllImport("mfplat.dll")]static extern int MFShutdown();
 [DllImport("mfreadwrite.dll",CharSet=CharSet.Unicode)]static extern int MFCreateSinkWriterFromURL(string url,IntPtr stream,IntPtr attrs,out IntPtr writer);
 [DllImport("mfplat.dll")]static extern int MFCreateMediaType(out IntPtr type);
 [DllImport("mfplat.dll")]static extern int MFCreateSample(out IntPtr obj);
 [DllImport("mfplat.dll")]static extern int MFCreateMemoryBuffer(int length,out IntPtr buffer);
 delegate int SetGuid(IntPtr ptr,ref Guid k,ref Guid value);
 delegate int SetU(IntPtr ptr,ref Guid k,int value);
 delegate int SetL(IntPtr ptr,ref Guid k,long value);
 delegate int AddStream(IntPtr ptr,IntPtr type,out int index);
 delegate int Input(IntPtr ptr,int index,IntPtr type,IntPtr attrs);
 delegate int Single(IntPtr ptr);
 delegate int Lock(IntPtr ptr,out IntPtr data,IntPtr max,IntPtr size);
 delegate int SetSize(IntPtr ptr,int n);
 delegate int SetLong(IntPtr ptr,long n);
 delegate int Add(IntPtr ptr,IntPtr buffer);
 delegate int Write(IntPtr ptr,int index,IntPtr sample);
 static Delegate Fn(IntPtr p,int i,Type t){return Marshal.GetDelegateForFunctionPointer(Marshal.ReadIntPtr(Marshal.ReadIntPtr(p),i*IntPtr.Size),t);}
 static void Test(int hr){if(hr<0)Marshal.ThrowExceptionForHR(hr);}
 static void GuidAttr(IntPtr p,string k,string v){Guid key=new Guid(k),g=new Guid(v);Test(((SetGuid)Fn(p,24,typeof(SetGuid)))(p,ref key,ref g));}
 static void Attr(IntPtr p,string k,int v){Guid key=new Guid(k);Test(((SetU)Fn(p,21,typeof(SetU)))(p,ref key,v));}
 static void Pair(IntPtr p,string k,int a,int b){Guid key=new Guid(k);Test(((SetL)Fn(p,22,typeof(SetL)))(p,ref key,((long)a<<32)|(uint)b));}
 static IntPtr TypeOf(bool video,bool output){
 IntPtr p;Test(MFCreateMediaType(out p));
 const string tail="-0000-0010-8000-00AA00389B71";
 GuidAttr(p,"48EBA18E-F8C9-4687-BF11-0A74C9F96A8F",(video?"73646976":"73647561")+tail);
 GuidAttr(p,"F7E34C9A-42E8-4714-B74B-CB29D72C35E5",(video?(output?"34363248":"00000016"):(output?"00001610":"00000001"))+tail);
 if(video){
 Pair(p,"1652C33D-D6B2-4012-B834-72030849A37D",960,540);
 Pair(p,"C459A2E8-3D2C-4E44-B132-FEE5156C7BB0",60,1);
 Pair(p,"C6376A1E-8D0A-4027-BE45-6D9A0AD39BB6",1,1);
 Attr(p,"E2724BB8-E676-4806-B4B2-A8D6EFB44CCD",2);
 if(output)Attr(p,"20332624-FB0D-4D9E-BD0D-CBF6786C102E",6300000);
 else Attr(p,"644B4E48-1E02-4516-B0EB-C01CA9D49AC6",960*4);
 }else{
 Attr(p,"37E48BF5-645E-4C5B-89DE-ADA9E29B696A",2);
 Attr(p,"5FAEEAE7-0290-4C31-9E8A-C534F68D9DBA",48000);
 Attr(p,"F2DEB57F-40FA-4764-AA33-ED4F2D1FF669",16);
 Attr(p,"1AAB75C8-CFEF-451C-AB95-AC034B8E1731",output?20000:192000);
 if(!output)Attr(p,"322DE230-9EEB-43BD-AB7A-FF412251541D",4);
 }
 return p;
 }
 static void Put(IntPtr writer,int track,byte[] data,int frame){
 IntPtr buffer,p,s;Test(MFCreateMemoryBuffer(data.Length,out buffer));
 Test(((Lock)Fn(buffer,3,typeof(Lock)))(buffer,out p,IntPtr.Zero,IntPtr.Zero));
 Marshal.Copy(data,0,p,data.Length);
 Test(((Single)Fn(buffer,4,typeof(Single)))(buffer));Test(((SetSize)Fn(buffer,6,typeof(SetSize)))(buffer,data.Length));
 Test(MFCreateSample(out s));Test(((Add)Fn(s,42,typeof(Add)))(s,buffer));Marshal.Release(buffer);
 long a=(long)frame*10000000/60,b=(long)(frame+1)*10000000/60;
 Test(((SetLong)Fn(s,36,typeof(SetLong)))(s,a));Test(((SetLong)Fn(s,38,typeof(SetLong)))(s,b-a));
 Test(((Write)Fn(writer,6,typeof(Write)))(writer,track,s));Marshal.Release(s);
 }
 static void Main(){
 bool observer=Environment.GetCommandLineArgs().Length>1;try{
 Test(MFStartup(0x20070,0));
 IntPtr w;Test(MFCreateSinkWriterFromURL(Path.GetFullPath(observer?"Observer.mp4":"EmberGrove.mp4"),IntPtr.Zero,IntPtr.Zero,out w));
 int[] idx=new int[2];for(int i=0;i<2;i++){
 var media=TypeOf(i==0,true);Test(((AddStream)Fn(w,3,typeof(AddStream)))(w,media,out idx[i]));Marshal.Release(media);Console.WriteLine("Output "+i);}
 for(int i=0;i<2;i++){var input=TypeOf(i==0,false);Test(((Input)Fn(w,4,typeof(Input)))(w,idx[i],input,IntPtr.Zero));Marshal.Release(input);Console.WriteLine("Input "+i);}
 Test(((Single)Fn(w,5,typeof(Single)))(w));
 using(var video=new BinaryReader(File.OpenRead(observer?"observer.bgr":"frames.bgr")))using(var sound=new BinaryReader(File.OpenRead(observer?"observer.wav":"game.wav"))){
 sound.ReadBytes(44);
 for(int i=0;i<video.BaseStream.Length/(960*540*4);i++){
 Put(w,idx[0],video.ReadBytes(960*540*4),i);Put(w,idx[1],sound.ReadBytes(3200),i);
 }}
 Test(((Single)Fn(w,11,typeof(Single)))(w));Marshal.Release(w);MFShutdown();Console.WriteLine("Done");
 }catch(Exception x){Console.WriteLine(x.HResult.ToString("X")+" "+x.Message+" "+x.StackTrace);Environment.ExitCode=1;}
 }
}


