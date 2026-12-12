using System;
using Windows.Storage;
using Windows.Media.Editing;
using System.IO;
using System.Threading;
class Verify {
 static T Wait<T>(Windows.Foundation.IAsyncOperation<T> a){while(a.Status==Windows.Foundation.AsyncStatus.Started)Thread.Sleep(20);return a.GetResults();}
 static void Main(){try{Check();}catch(Exception ex){Console.WriteLine(ex.Message);}}
 static void Check(){
 var source=Wait(StorageFile.GetFileFromPathAsync(Path.GetFullPath(Environment.GetCommandLineArgs().Length>1?"Observer.mp4":"EmberGrove.mp4")));
 var clip=Wait(MediaClip.CreateFromFileAsync(source));
 Console.WriteLine(clip.OriginalDuration+" audio tracks "+clip.EmbeddedAudioTracks.Count);
 var comp=new MediaComposition();comp.Clips.Add(clip);
 using(var frame=Wait(comp.GetThumbnailAsync(TimeSpan.FromSeconds(2.1),640,360,VideoFramePrecision.NearestFrame))){
 var r=new Windows.Storage.Streams.DataReader(frame.GetInputStreamAt(0));
 Wait(r.LoadAsync((uint)frame.Size));byte[] buf=new byte[(int)frame.Size];r.ReadBytes(buf);File.WriteAllBytes("check.jpg",buf);}
 }
}

