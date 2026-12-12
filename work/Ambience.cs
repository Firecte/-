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
 static double[] tune={76,0,79,0,81,79,76,72,74,0,79,0,83,0,79,0,81,0,77,76,72,0,74,0,76,79,0,76,72,0,0,0,79,0,76,79,84,0,83,79,74,0,71,0,74,79,0,0,77,0,81,79,77,76,74,0,72,0,76,79,72,0,0,0};
 static int[] bass={48,55,53,48,48,55,53,48};
 static double[][] harp=new double[128][],pad=new double[128][];
 struct Note{public double[] table;public int index;public double left,right;}
 static Note[] voices=new Note[14];static int voice;
 static bool initialized;
 public static void Prepare(){
 if(initialized)return;
 Score.Prepare();
 foreach(int root in bass){Wave(root,true);Wave(root+7,true);Wave(root+4,true);Wave(root+12,false);}
 foreach(int n in tune)if(n!=0){Wave(n,false);Wave(n-12,false);}
 initialized=true;
 }
 static void Wave(int n,bool soft){
 double[][] set=soft?pad:harp;
 if(set[n]==null){
 double hz=440*Math.Pow(2,(n-69)/12.0),step=2*Math.PI*hz/Hz;
 int count=soft?Hz*2:Hz*2;
 double[] val=new double[count];
 for(int i=0;i<count;i++){
 double t=(double)i/Hz,a=i*step;
 val[i]=soft?Math.Min(1,t*75)*Math.Exp(-3.62*t)*(.73*Math.Sin(a)+.24*Math.Sin(a*2)+.11*Math.Sin(a*3.001)):
 Math.Min(1,t*120)*Math.Exp(-4.2*t)*(.83*Math.Sin(a)+.25*Math.Sin(2.001*a)*Math.Exp(-4*t)+.17*Math.Sin(4.014*a)*Math.Exp(-11*t));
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
 double ambience=Preferences.Gain(2),song=Preferences.Gain(1);
 if(warn){alarm=1;warn=false;}
 for(int i=0;i<frames;i++,phase++){
 double t=(double)phase/Hz;
 if(phase%14400==0){
 int beat=(int)(phase/14400%64),root=bass[beat/8];bool night=light<.5;
 if(beat%4==0){NoteOn(root,true,1320,-.17);NoteOn(root+7,true,770,.21);}
 if(beat%4==2){NoteOn(root+4,true,817,-.33);NoteOn(root+12,false,722,.31);}
 int n=(int)tune[beat];if(n>0)NoteOn(n,false,night?1510:1940,Math.Sin(beat*1.7)*.29);
 if(beat%8==7&&!night)NoteOn(root+19-7,false,575,.38);
 }
 volume+=(target-volume)*.00035;score+=((music?song:0)-score)*.00068;
 double l=0,r=0;
 for(int k=0;k<voices.Length;k++){
 var v=voices[k];if(v.table==null)continue;
 double a=v.table[v.index++];l+=a*v.left;r+=a*v.right;
 if(v.index==v.table.Length)v.table=null;voices[k]=v;
 }
 Score.Mix(ref l,ref r);
 double n1=noise.NextDouble()*2-1,n2=noise.NextDouble()*2-1;
 low+=.015*(n1-low);mid+=.093*(n1-mid);high+=.43*(n2-high);
 if(phase%480==0)gust=.76+.23*Math.Sin(.81*t)+.18*Math.Sin(t*1.76);
 double wind=(low*1210+mid*375)*gust;
 if(t>=nextBird){birdStart=t;nextBird=t+3.3+noise.NextDouble()*5.8;}
 double d=t-birdStart,call=0;
 if(d>=0&&d<.68&&birdStart>0){
 double u=(d%.226)/.226;
 whistle+=(1670+670*Math.Sin(2.6*u)+240*Math.Sin(14*d))*Math.PI*2/Hz;
 call=Math.Sin(whistle)*Math.Pow(Math.Sin(Math.PI*u),4)*880*light*(1-wet*.84);
 }
 if(light<.8){chirp+=.59;call+=Math.Sin(chirp)*Math.Max(0,Math.Sin(t*45))*Math.Max(0,Math.Sin(t*4))*150*(1-light);}
 if(n1>.99972)snap=.45+.55*noise.NextDouble();
 if(n2>.9982)pulse=noise.NextDouble();
 snap*=.995;pulse*=.992;
 double flames=glow*(mid*1640+low*2900+snap*(n2-high)*8200);
 double drops=wet*((n1-mid)*672+high*860+pulse*high*2400);
 double warning=alarm*1670*(Math.Sin(t*4142)+.48*Math.Sin(t*6213));alarm*=.99979;
 output[i*2]+=(float)(volume*(l*score+ambience*(wind+call*(.9+.51*Math.Sin(t))+flames*(1-balance)+drops+warning)));
 output[i*2+1]+=(float)(volume*(r*score+ambience*(wind*.82+mid*409+call*(.9-.51*Math.Sin(t))+flames*(1+balance)+drops*.82+wet*n2*414+warning)));
 }
 }
}
partial class Grove {
 static double Wet{get{double t=SunCycle.Phase(Clock);return Math.Max(0,Math.Min(1,Math.Min((t-49)/5,(83-t)/5)));}}
 static void Soundscape(){
 double x=fx+.5-X,z=fz+.5-Z,y=fy-Y,dist=Math.Sqrt(x*x+z*z+y*y);
 Ambience.fire=hasFire?(float)Math.Max(0,1-dist/10):0;
 Ambience.pan=(float)(.77*(x*co-z*si)/Math.Max(1,dist));
 Ambience.sun=(float)day;Ambience.rain=(float)Wet;
 for(int j=(int)Y+2;j<H;j++)if(vox[I((int)Math.Floor(X),j,(int)Math.Floor(Z))]!=0){Ambience.rain*=.24f;break;}
 Ambience.playing=mode==1||mode==5||mode==6;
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
