using System;
using System.Drawing;
// Original score and environmental textures, rendered beside the foreground mixer.
static class Ambience {
 const int Hz=48000;
 public static volatile bool playing,music=true;
 public static volatile float fire,pan,rain,sun=1;
 static volatile bool warn;
 static Random noise=new Random(1191);
 static long phase;
 static double volume,score,low,mid,high,gust,snap,pulse,whistle,chirp,nextBird=1.1,birdStart,alarm;
 static double[] tune={76,0,79,83,81,0,79,0,74,0,76,78,79,0,0,0,71,74,78,0,76,0,74,71,69,0,71,74,0,0,0,0,76,79,83,86,0,83,81,79,78,0,74,0,71,74,76,0,72,0,76,79,81,0,79,76,74,71,69,0,67,0,0,0};
 static int[] bass={48,55,52,50,48,47,45,50};
 static double[][] harp=new double[128][],pad=new double[128][];
 struct Note{public double[] table;public int index;public double left,right;}
 static Note[] voices=new Note[14];static int voice;
 static bool initialized;
 public static void Prepare(){
 if(initialized)return;
 foreach(int root in bass){Wave(root,true);Wave(root+7,true);Wave(root+12,false);}
 foreach(int n in tune)if(n!=0){Wave(n,false);Wave(n-12,false);}
 initialized=true;
 }
 static void Wave(int n,bool soft){
 double[][] set=soft?pad:harp;
 if(set[n]==null){
 double hz=440*Math.Pow(2,(n-69)/12.0),step=2*Math.PI*hz/Hz;
 int count=soft?Hz*5:Hz*2;
 double[] val=new double[count];
 for(int i=0;i<count;i++){
 double t=(double)i/Hz,a=i*step;
 val[i]=soft?Math.Min(1,t*2)*Math.Pow(Math.Sin(Math.PI*i/count),.75)*(.65*Math.Sin(a)+.25*Math.Sin(a*1.501)+.16*Math.Sin(a*2.006)):
 Math.Min(1,t*120)*Math.Exp(-3.1*t)*(.78*Math.Sin(a)+.24*Math.Sin(2.002*a)+.16*Math.Sin(3.008*a)*Math.Exp(-6*t)+.14*Math.Sin(.5*a));
 }
 set[n]=val;
 }
 } 
 static void NoteOn(int n,bool soft,double amp,double p){
 if(!initialized)Prepare();
 voices[voice]=new Note{table=(soft?pad:harp)[n],left=amp*(1-p),right=amp*(1+p)};voice=(voice+1)%voices.Length;
 }
 public static void Warn(){warn=true;}
 public static void Mix(float[] output,int frames){
 if(!playing&&volume<.0001)return;
 double target=playing?1:0,glow=fire,balance=pan,wet=rain,light=sun;
 if(warn){alarm=1;warn=false;}
 for(int i=0;i<frames;i++,phase++){
 double t=(double)phase/Hz;
 if(phase%19200==0){
 int beat=(int)(phase/19200%64),root=bass[beat/8];bool night=light<.5;
 if(beat%8==0){NoteOn(root, true,1230,-.21);NoteOn(root+7,true,724,.26);}
 int n=(int)tune[beat];if(n>0)NoteOn(n-(night?12:0),false,1890,Math.Sin(beat*1.7)*.29);
 if(beat%4==2&&!night)NoteOn(root+12,false,687,-.33);
 }
 volume+=(target-volume)*.00035;score+=((music?1:0)-score)*.00068;
 double l=0,r=0;
 for(int k=0;k<voices.Length;k++){
 var v=voices[k];if(v.table==null)continue;
 double a=v.table[v.index++];l+=a*v.left;r+=a*v.right;
 if(v.index==v.table.Length)v.table=null;voices[k]=v;
 }
 double n1=noise.NextDouble()*2-1,n2=noise.NextDouble()*2-1;
 low+=.015*(n1-low);mid+=.093*(n1-mid);high+=.43*(n2-high);
 if(phase%480==0)gust=.76+.23*Math.Sin(.81*t)+.18*Math.Sin(t*1.76);
 double wind=(low*3300+mid*460)*gust;
 if(t>=nextBird){birdStart=t;nextBird=t+3.3+noise.NextDouble()*5.8;}
 double d=t-birdStart,call=0;
 if(d>=0&&d<.68&&birdStart>0){
 double u=(d%.226)/.226;
 whistle+=(1670+670*Math.Sin(2.6*u)+240*Math.Sin(14*d))*Math.PI*2/Hz;
 call=Math.Sin(whistle)*Math.Pow(Math.Sin(Math.PI*u),4)*880*light*(1-wet*.84);
 }
 if(light<.8){chirp+=.59;call+=Math.Sin(chirp)*Math.Max(0,Math.Sin(t*45))*Math.Max(0,Math.Sin(t*4))*463*(1-light);}
 if(n1>.99972)snap=.45+.55*noise.NextDouble();
 if(n2>.9982)pulse=noise.NextDouble();
 snap*=.995;pulse*=.992;
 double flames=glow*(mid*1640+low*2900+snap*(n2-high)*8200);
 double drops=wet*((n1-mid)*672+high*860+pulse*high*2400);
 double warning=alarm*2540*(Math.Sin(t*412)+.42*Math.Sin(t*634));alarm*=.99989;
 output[i*2]+=(float)(volume*(l*score+wind+call*(.9+.51*Math.Sin(t))+flames*(1-balance)+drops+warning));
 output[i*2+1]+=(float)(volume*(r*score+wind*.82+mid*409+call*(.9-.51*Math.Sin(t))+flames*(1+balance)+drops*.82+wet*n2*414+warning));
 }
 }
}
partial class Grove {
 static double Wet{get{double t=Clock%180;return Math.Max(0,Math.Min(1,Math.Min((t-49)/5,(83-t)/5)));}}
 static void Soundscape(){
 double x=fx+.5-X,z=fz+.5-Z,y=fy-Y,dist=Math.Sqrt(x*x+z*z+y*y);
 Ambience.fire=hasFire?(float)Math.Max(0,1-dist/10):0;
 Ambience.pan=(float)(.77*(x*co-z*si)/Math.Max(1,dist));
 Ambience.sun=(float)day;Ambience.rain=(float)Wet;
 for(int j=(int)Y+2;j<H;j++)if(vox[I((int)Math.Floor(X),j,(int)Math.Floor(Z))]!=0){Ambience.rain*=.24f;break;}
 Ambience.playing=mode==1||mode==5;
 }
 static void Weather(Graphics g){
 double wet=Ambience.rain;
 if(wet<=0)return;
 Box(g,Color.FromArgb((int)(35*wet),25,58,83),0,0,1280,720);
 using(var pen=new Pen(Color.FromArgb((int)(120*wet),186,222,255),1.4f)){
 for(int i=0;i<165;i++){
 float x=(float)((i*831.31+Clock*107)%1310)-16,y=(float)((i*i*13.39+Clock*(770+i%4*110))%762)-29;g.DrawLine(pen,x,y,x+3,y+18);
 }}
 }
}
