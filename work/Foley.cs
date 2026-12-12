using System;
using System.IO;

// The build generates a deterministic mono PCM library. No external sound files.
class Foley {
 const int Rate=48000;
 static Random r=new Random(17443);
 static double[] s;
 static double Pick(double lo,double hi){return lo+(hi-lo)*r.NextDouble();}
 static double jitter;
 static int At(double t){return (int)(t*Rate);}
 static void Mode(double t,double hz,double gain,double decay,double slide=0,double rise=.0009){
 int start=At(t),end=Math.Min(s.Length,start+At(7*decay+rise));
 double p=0,f=2*Math.PI*hz*jitter/Rate,e=1,k=Math.Exp(-1/(Rate*decay)),b=1,fall=Math.Exp(-1/(Rate*.014));
 for(int i=start;i<end;i++){
 double att=Math.Min(1,(i-start)/(Rate*rise));
 s[i]+=gain*e*att*Math.Sin(p);p+=f*(1+slide*b);e*=k;b*=fall;
 }}
 // Difference of low-pass filters, transient envelope and tiny grains of friction.
 static void Noise(double t,double lo,double hi,double gain,double decay,double rise=.001){
 int start=At(t),end=Math.Min(s.Length,start+At(6*decay+rise));
 double l=0,h=0,kl=1-Math.Exp(-6.283*lo*jitter/Rate),kh=1-Math.Exp(-6.283*hi*jitter/Rate);
 double k=Math.Exp(-1/(Rate*decay)),e=1,a=0;
 for(int i=start;i<end;i++){
 double n=2*r.NextDouble()-1;l+=kl*(n-l);h+=kh*(n-h);
 if(a<1)a+=1/(Rate*rise);else e*=k;
 s[i]+=gain*(h-l)*e*Math.Min(1,a);
 }}
 static void Grains(int count,double t,double len,double lo,double level,double scale){
 for(int i=0;i<count;i++){
 double dt=Pick(0,len),f=lo*Pick(.65,1.65);
 Noise(t+dt,f,Math.Min(f*3.9,16000),level*(1-.65*dt/len)*Pick(.35,1),Pick(.002,.015)*scale,.0004);
 }}
 static void Wood(double t,double amp,double f){
 Noise(t,280,5300,amp,.012);Noise(t,80,800,.8*amp,.026);
 Mode(t,161*f,amp*.54,.042,.13);Mode(t,352*f,amp*.31,.056);
 Mode(t,617*f,amp*.27,.031);Mode(t,1248*f,amp*.18,.019);
 }
 static void Rock(double t,double a,double f){
 Noise(t,290,9200,a,.012);Noise(t,120,1400,.78*a,.028);
 Mode(t,194*f,a*.32,.024,.35);Mode(t,816*f,a*.22,.028);
 Mode(t,1712*f,a*.155,.034);Mode(t,2989*f,a*.07,.027);
 }
 static void Material(int m,int kind){
 bool foot=kind==0,br=kind==2;
 double t=.004;
 if(foot){
 Mode(t,Pick(92,121),.46,.026,.41,.003);Noise(t,38,400,2.7,.043,.003);
 double heel=Pick(.045,.071);Noise(heel,75,685,1.28,.029,.004);Mode(heel,139,.17,.027,.33);
 }
 switch(m){
 case 1: // packed earth
 Noise(t,84,1100,2.5,.035);Mode(t,97,.45,.037,.54);Grains(br?45:21,t,.125,1200,.36,1.1);
 if(br){Noise(.062,94,540,1.65,.052);Grains(40,.086,.13,670,.46,1.6);}
 break;
 case 2:case 8:case 13:
 double f=m==13?.81:m==8?.72:1;
 Rock(t,foot?.58:1,foot?.69:f);
 if(foot){Noise(.042,350,3100,.45,.029);Grains(13,t,.11,1700,.16,.6);}
 else{
 Mode(t,2197*f,.074,.059);Grains(25,t,.093,1660,.47,.9);Noise(.014,152,1520,1.21,.039);
 if(br)for(int n=0;n<7;n++)Rock(.038+n*.022+Pick(0,.016),.44*Math.Pow(.79,n),Pick(.61,1.46));}
 break;
 case 3:case 5:
 Wood(t,foot?.73:1,foot?.78:1);
 if(foot){Wood(.052,.27,.62);Noise(.02,210,1250,.42,.041);}
 else{
 Grains(11,.008,.052,1300,.45,.63);
 if(br){Wood(.047,.64,.65);Grains(27,.036,.12,1760,.68,.6);
 for(int i=0;i<5;i++){double k=.04+i*.017;Mode(k,Pick(490,1700),.21,.008,-.31);Noise(k,470,7300,.78,.008);}
 Noise(.089,95,900,1,.052);}
 }
 if(m==5)Grains(18,.068,.19,3800,.26,.25);
 break;
 case 4:case 6:case 7:case 12:
 if(m==6){Mode(t,105,.22,.026,.4);Noise(t,75,720,1.48,.044,.004);}
 if(m==6&&foot){
 Grains(15,.004,.054,1990,.3,.51);
 double roll=Pick(.047,.078);
 Noise(roll,740,4700,.28,.041,.015);Grains(31,roll,.091,2160,.27,.74);
 for(int j=0;j<4;j++){double dt=Pick(.025,.117);Noise(dt,2100,7100,.49,.003);Mode(dt,Pick(820,2100),.045,.004,-.53);}
 break;}
 double fr=m==12?3250:m==6?1270:2100;
 Noise(t,fr*.32,fr*2.4,.48,.053,.014);Grains(55,t,.122,fr,.35,.9);
 Noise(.046,660,5700,.32,.035,.023);
 if(br||m==12){Grains(50,.059,.12,fr,.57,1.01);Noise(.1,350,2940,.42,.05,.013);}
 if(m==7&&!foot){Mode(.01,435,.38,.033,-.58);if(br){Mode(.06,594,.33,.046,-.55);Mode(.12,756,.19,.045,-.32);}}
 break;
 case 9:
 if(foot){
 Noise(t,110,680,2,.065,.011);Grains(38,.006,.064,820,.58,.71);
 double drag=Pick(.04,.073);
 for(int k=0;k<12;k++){
 double pos=k/12.0;
 double fq=Pick(380,560)*(1+pos*.95);
 Noise(drag+pos*.09,fq*.66,fq*1.3,1.47,.02,.003);
 Mode(drag+pos*.09,fq,.069,.013,-.19,.003);
 }
 Grains(70,drag,.094,1540,.48,.77);break;}
 Noise(t,120,1700,1.55,.062,.007);Grains(77,t,.123,1150,.57,1.1);
 Noise(.042,310,1330,1.1,.042,.024);Mode(.016,392,.078,.047,.76,.009);
 if(br)Grains(69,.068,.115,2150,.52,1.2);break;
 case 10:
 if(foot){
 Noise(.011,230,2130,.93,.06,.039);Noise(.035,2300,11900,.37,.09,.056);
 Grains(144,.026,.2,3600,.24,.39);Grains(49,.099,.085,1340,.34,.44);break;}
 Noise(t,98,866,1.46,.041,.006);Noise(.018,900,9300,.45,.067,.028);
 Grains(br?135:70,t,br?.202:.13,2850,.27,.59);
 if(br)Noise(.075,660,6100,.44,.085,.018);break;
 case 11:
 Noise(t,615,7800,.85,.009);Mode(t,928,.23,.048,.18);Mode(t,1918,.19,.072);
 Mode(t,3518,.085,.078);Noise(.041,860,5520,.38,.039,.008);
 if(br)for(int i=0;i<11;i++){
 double j=Pick(.014,.164);Mode(j,Pick(1480,5340),Pick(.029,.112),.045);Noise(j,850,9100,.47,.006);}
 break;
 case 14:
 Rock(t,.51,1.2);Mode(t,784,.24,.115);Mode(t,1174,.21,.092);
 if(br){Mode(.073,987.77,.24,.12);Mode(.15,1568,.21,.128);Mode(.22,1975.53,.107,.11);}break;
 }
 if(!foot)Mode(t,128,.12,.031,.58);
 }
 static short[] Make(int kind,int m){
 jitter=Pick(.937,1.067);
 s=new double[At(m==14?.85:kind==0?.32:kind==1?.39:.55)];
 if(kind<3)Material(m,kind);
 if(kind==3){Noise(.001,120,950,1,.025,.057);Noise(.021,600,4100,.24,.022,.045);}
 if(kind==4){Noise(.003,120,770,1,.055,.038);Noise(.023,590,3500,.41,.045,.057);Grains(15,0,.08,780,.3,1);}
 if(kind==5){Noise(.004,167,1200,1.16,.092,.01);Grains(59,.015,.276,2000,.45,.71);Wood(.003,.6,.58);}
 double peak=1e-8;
 for(int i=0;i<s.Length;i++){
 s[i]*=Math.Min(1,(s.Length-i-1)/1200.0);peak=Math.Max(peak,Math.Abs(s[i]));
 }
 short[] pcm=new short[s.Length];
 for(int i=0;i<s.Length;i++)pcm[i]=(short)(Math.Tanh(s[i]*1.65/peak)*30800);
 return pcm;
 }
 static void Main(){
 using(var w=new BinaryWriter(File.Create("Foley.pcm"))){
 for(int k=0;k<6;k++)for(int m=k<3?1:0;m<=(k<3?14:0);m++)for(int v=0;v<4;v++){
 short[] a=Make(k,m);w.Write((byte)k);w.Write((byte)m);w.Write((byte)v);w.Write(a.Length);
 byte[] raw=new byte[a.Length*2];Buffer.BlockCopy(a,0,raw,0,raw.Length);w.Write(raw);
 }
 }}
}
