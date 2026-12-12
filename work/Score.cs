using System;
using System.IO;
using System.Reflection;

// The audio thread owns positions and fades. The UI only changes Selected.
static class Score {
    public static readonly string[] Titles={"불씨의 숲 · 기본곡","01 햇살 오솔길","02 별빛 호수","03 귤빛 드라이브"};
    public static volatile int Selected;
    public static string Label {get {return Titles[Selected];}}
    static readonly short[][] music=new short[4][];
    static readonly int[] frame=new int[4];
    static readonly double[] level={1,0,0,0};
    static int previous;
    public static void Prepare(){
        if(music[3]!=null)return;
        using(var s=Assembly.GetExecutingAssembly().GetManifestResourceStream("Score.pcm"))
        using(var r=new BinaryReader(s)){
            for(int k=1;k<=3;k++){
                int n=r.ReadInt32();
                if(n<24000||n>24000*180)throw new InvalidDataException("Invalid score duration");
                short[] pcm=new short[n*2];
                byte[] bytes=r.ReadBytes(n*4);
                if(bytes.Length!=n*4)throw new InvalidDataException("Truncated score");
                Buffer.BlockCopy(bytes,0,pcm,0,bytes.Length);
                music[k]=pcm;
            }
        }
    }
    public static void Load(){
        Selected=0;
        try{
            int n;
            if(int.TryParse(File.ReadAllText(Path.Combine(Net.root,"score16.txt")),out n)&&n>=0&&n<4)
                Selected=n;
        }catch(IOException){}catch(UnauthorizedAccessException){}
    }
    public static void Save(){File.WriteAllText(Path.Combine(Net.root,"score16.txt"),Selected.ToString());}
    public static void Mix(ref double l,ref double r){
        int song=Selected;
        if(song!=previous){if(level[song]<.001)frame[song]=0;previous=song;}
        level[0]+=((song==0?1:0)-level[0])*.00019;
        l*=level[0];r*=level[0];
        for(int k=1;k<=3;k++){
            level[k]+=((k==song?1:0)-level[k])*.00019;
            if(level[k]<.00001)continue;
            short[] data=music[k];
            int i=frame[k],j=i&~1;
            double vol=level[k]*.30;
            if((i&1)==0){
                l+=data[j]*vol;r+=data[j+1]*vol;
            }else{
                int next=j+2==data.Length?0:j+2;
                l+=(data[j]+data[next])*.5*vol;
                r+=(data[j+1]+data[next+1])*.5*vol;
            }
            frame[k]=i+1==data.Length?0:i+1;
        }
    }
}
