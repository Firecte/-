using System;
using System.IO;
using System.Drawing;
using System.Drawing.Imaging;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
using System.Collections.Generic;
using System.Threading.Tasks;
using System.Diagnostics;
using System.Runtime.InteropServices;
[assembly:System.Reflection.AssemblyVersion("1.3.0.0")]
[assembly:System.Reflection.AssemblyProduct("Ember Grove")]
partial class Grove : Form {
 const int H=80,R=256;
 static byte[] vox=new byte[65536*H];
 static int I(int x,int y,int z){return (x&255)|((z&255)<<8)|(y<<16);}
 static long Key(int x,int y,int z){return ((long)(x+2000000)<<32)|((long)(z+2000000)<<8)|(byte)y;}
 static Dictionary<long,byte> edits=new Dictionary<long,byte>();
 static int cx=int.MinValue,cz;
 static double X=.5,Y=25,Z=.5,angle=0,pitch=-.055,vy,age,life=100,heat=100;
 static int seed=4589;
 static int Hash(int x,int z){
 unchecked{uint a=(uint)(x*19990303+z*815891+seed);a=(a^(a>>16))*0x7feb352d;a=(a^(a>>15))*0x846ca68b;return (int)((a^(a>>16))&2147483647);}
 }
 static double Mix(double a,double b,double t){return a+(b-a)*t;}
 static double Noise(int x,int z,int s){
 int i=(int)Math.Floor((double)x/s),k=(int)Math.Floor((double)z/s);
 double a=(x-i*s)/(double)s,b=(z-k*s)/(double)s;
 a=a*a*(3-2*a);b=b*b*(3-2*b);
 return Mix(Mix(Hash(i,k),Hash(i+1,k),a),Mix(Hash(i,k+1),Hash(i+1,k+1),a),b)/2147483648.0;
 }
 static int Terrain(int x,int z){
 double n=Noise(x,z,96),ridge=Math.Max(0,n-.51);
 double h=10+16*n+Noise(x,z,32)*9+Noise(x,z,9)*3+ridge*ridge*120;
 double d=Math.Sqrt((double)x*x+(double)z*z);
 if(d<95){
 double hill=24-Math.Min(9,Math.Max(0,d-6)*.45)+Math.Max(0,26-Math.Abs(x+18)*.85-Math.Abs(z-57)*1.1)+Math.Max(0,19-Math.Abs(x-29)*.69-Math.Abs(z-65)*.75);
 h=Mix(hill,h,Math.Max(0,(d-68)/27));}
 return (int)Math.Min(61,Math.Round(h));
 }
 static void Column(int x,int z){
 int h=Terrain(x,z),r=Hash(x,z),m=h>=34?9:h<=17?10:6;
 for(int j=0;j<H;j++)vox[I(x,j,z)]=(byte)(j==0?8:j==h?m:j<h?(j<h-2?2:1):j<=16?11:0);
 if((Math.Abs(x)>5||Math.Abs(z)>5)&&h>=17&&r%41==0)vox[I(x,h+1,z)]=2;
 if((Math.Abs(x)>5||Math.Abs(z)>5)&&m==6&&r%48==1)vox[I(x,h+1,z)]=7;
 if(z==3&&(x==-3||x==-2))vox[I(x,25,z)]=2;
 if(z==4&&x==1)vox[I(x,25,z)]=7;
 }
 static void ObjectAt(int x,int z,int a,int b){
 int r=Hash(x,z),h=Terrain(x,z);
 bool close=Math.Abs(x)<7&&Math.Abs(z)<10;
 if((!close&&r%39==0&&h>17&&h<39)||(x==3&&z==3)||(x==-6&&z==6)){
 int top=h+5+r%4;
 for(int i=-2;i<=2;i++)for(int k=-2;k<=2;k++){
 if(x+i<a||x+i>=a+16||z+k<b||z+k>=b+16)continue;
 for(int j=h+1;j<=top+2;j++){
 int rad=j==top+2?0:j>=top?1:2;
 if(i==0&&k==0&&j<=top)vox[I(x,j,z)]=3;
 else if(j>=top-2&&Math.Abs(i)+Math.Abs(k)<=rad+1&&Math.Max(Math.Abs(i),Math.Abs(k))<=rad)
 vox[I(x+i,j,z+k)]=(byte)(h>=32&&j>=top?9:r%7==0?12:4);
 }
 }}
 }
 static void Ruin(int x,int z){
 int u=((x+128)&255)-128-10,v=((z+128)&255)-128-28;
 if(Math.Abs(u)>4||v>4||v< -21)return;
 int floor=Terrain(x-u,z-v)+1;
 int w=Math.Max(Math.Abs(u),Math.Abs(v));
 if(w<=3){
 for(int j=1;j<=14;j++){
 bool post=Math.Abs(u)==3&&Math.Abs(v)==3;
 if(post||j==1||j==12||j==14&&w==3&&(u+v)%2==0)
 vox[I(x,floor+j,z)]=(byte)(post?3:13);
 else vox[I(x,floor+j,z)]=0;
 }
 if(w==0)vox[I(x,floor+13,z)]=14;
 }
 if(v<=-5&&v>=-21&&Math.Abs(u)<=1&&((v+21)%3)<2){
 int j=(v+21)/3;
 int level=(int)Math.Round(Mix(Terrain(x-u,z-v-21)+1,floor+12,j/6.0));
 vox[I(x,level,z)]=13;
 for(int t=1;t<=4;t++)vox[I(x,level+t,z)]=0;
 }
 }
 static void Stream(){
 int nx=(int)Math.Floor(X/16),nz=(int)Math.Floor(Z/16);
 if(nx==cx&&nz==cz)return;
 for(int i=nx-8;i<nx+8;i++)for(int k=nz-8;k<nz+8;k++){
 if(cx!=int.MinValue&&i>=cx-8&&i<cx+8&&k>=cz-8&&k<cz+8)continue;
 int a=i*16,b=k*16;
 for(int x=a;x<a+16;x++)for(int z=b;z<b+16;z++)Column(x,z);
 for(int x=a-2;x<a+18;x++)for(int z=b-2;z<b+18;z++)ObjectAt(x,z,a,b);
 for(int x=a;x<a+16;x++)for(int z=b;z<b+16;z++)Ruin(x,z);
 }
 cx=nx;cz=nz;
 foreach(var p in edits){
 int x=(int)(p.Key>>32)-2000000,z=(int)((p.Key>>8)&0xffffff)-2000000;
 if(x>=nx*16-128&&x<nx*16+128&&z>=nz*16-128&&z<nz*16+128)vox[I(x,(byte)p.Key,z)]=p.Value;
 }
 }
 static void Put(int x,int y,int z,byte m){vox[I(x,y,z)]=m;edits[Key(x,y,z)]=m;localWild.Change(Key(x,y,z),m);}
 static int W=480,B=270;
 static int[] pixels=new int[W*B];
 static Bitmap bmp=new Bitmap(W,B,PixelFormat.Format32bppRgb);
 static int[] colors={0,0x996346,0x88929f,0xa96a42,0x328366,0xff9428,0x94c74f,0x46834b,0x393b4d,0xe3f6ff,0xeeca83,0x54bbdf,0xe48534,0x53838b,0xffcc41,0xdba46b,0xa2663e};
 static double day,si,co,sp,cp;
 static int skyR,skyG,skyB;
 static int RGB(double r,double g,double b){return Math.Min(255,(int)r)<<16|Math.Min(255,(int)g)<<8|Math.Min(255,(int)b);}
 static int hx,hy,hz,px,py,pz,hit;
 static int Ray(double dx,double dy,double dz,bool probe){
 double ox=probe?X:eyeX,oy=probe?Y+1.55:eyeY,oz=probe?Z:eyeZ;
 int x=(int)Math.Floor(ox),y=(int)oy,z=(int)Math.Floor(oz);
 int a=dx<0?-1:1,b=dy<0?-1:1,c=dz<0?-1:1;
 double rx=1/Math.Max(.0000001,Math.Abs(dx)),ry=1/Math.Max(.0000001,Math.Abs(dy)),rz=1/Math.Max(.0000001,Math.Abs(dz));
 double tx=(a>0?x+1-ox:ox-x)*rx,ty=(b>0?y+1-oy:oy-y)*ry,tz=(c>0?z+1-oz:oz-z)*rz;
 rayDist=999;double lim=probe?5.5:100/Math.Max(1,Math.Max(Math.Abs(dx),Math.Abs(dz)));
 for(;;){
 int side;double t;
 if(tx<ty&&tx<tz){side=0;x+=a;t=tx;tx+=rx;}
 else if(ty<tz){side=1;y+=b;t=ty;ty+=ry;}
 else{side=2;z+=c;t=tz;tz+=rz;}
 if(t>lim||y>=H||y<0)break;
 int m=vox[I(x,y,z)];if(m==0)continue;
 if(probe){hx=x;hy=y;hz=z;px=x-(side==0?a:0);py=y-(side==1?b:0);pz=z-(side==2?c:0);return m;}
 rayDist=(float)t;int u=((int)Math.Floor((side==0?oz+dz*t:ox+dx*t)*16))&15,v=((int)Math.Floor((side==1?oz+dz*t:oy+dy*t)*16))&15;
 int noise=Hash(u+x*7,v+y*3+z*11);
 if(m==6&&side!=1&&v<12+noise%3)m=1;
 if(m==3&&side==1)m=15;
 int col=colors[m];
 if(m==16)col=side==1?(u%5==0||v%5==0?0x693e2e:0xeabc72):v>=12?0xe1a762:u<=2||u>=13?0x633725:v==9&&(u==7||u==8)?0xffdd70:v<7?0x663824:0x9e5936;
 if(m==7&&u%7<3&&v%6<3)col=0xff4444;
 if(m==5)col=v<4?0x864328:v+noise%5<12?0xffeb66:0xff7726;
 if(m==13&&(v%8==0||(u+v/8*8)%16==0))col=0x345260;
 if(hit>0&&x==hx&&y==hy&&z==hz&&(u==0||v==0||u==15||v==15))col=0xffeda2;
 double shade=(side==0?.74:side==2?.86:b<0?1:.58)*(.9+noise%20*.01);
 if(m==3)shade*=.83+(u*7%5)*.07;
 if(y<H-1&&vox[I(x,y+1,z)]!=0)shade*=.89;
 double glow=0;
 if(hasFire){double dist=(x-fx)*(x-fx)+(y-fy)*(y-fy)+(z-fz)*(z-fz);if(dist<48)glow=(1-dist/48)*.85;}
 double light=(m==5||m==14)?1:shade*(.22+.78*day);
 double fog=Math.Min(1,t*t*.000104);
 return RGB(Mix((col>>16)*(light+glow),skyR,fog),Mix(((col>>8)&255)*(light+.53*glow),skyG,fog),Mix((col&255)*(light+.18*glow),skyB,fog));
 }
 if(probe)return 0;
 double q=1/Math.Sqrt(dx*dx+dy*dy+dz*dz),up=Math.Max(0,dy*q);
 if(Math.Abs(dx*q+.32)<.061&&Math.Abs(up-.245)<.061&&dz>0)return day>.5?0xfff5bd:0xe4faff;
 if(day<.4&&Hash((int)(dx*q*350),(int)(dy*q*350))%900==1)return 0xddeaff;
 if(up>.04&&Noise((int)Math.Floor(dx/dy*21+age*.4+X*.07),(int)Math.Floor(dz/dy*21+Z*.07),8)>.66)return RGB(52+200*day,65+188*day,97+158*day);
 double f=Math.Min(1,up*1.9);
 return RGB(skyR-f*(10+127*day),skyG-f*(19+55*day),skyB-f*(34-12*day));
 }
 static void Render(){
 double t=Clock%180;day=Math.Min(1,Math.Max(0,Math.Max((115-t)/23,(t-162)/18)));
 skyR=(int)(27+day*177);skyG=(int)(43+day*192);skyB=(int)(86+day*165);
 si=Math.Sin(angle);co=Math.Cos(angle);sp=Math.Sin(pitch);cp=Math.Cos(pitch);
 hit=Ray(si*cp,sp,co*cp,true);Camera();Soundscape();
 Parallel.For(0,B,delegate(int j){
 double v=(B*.5-j)*1.65/W,f=cp-v*sp;
 for(int i=0;i<W;i++){double u=(i-W*.5)*1.65/W;
 pixels[j*W+i]=Ray(si*f+co*u,sp+v*cp,co*f-si*u,false);depth[j*W+i]=rayDist;}
 });
 Models();BitmapData data=bmp.LockBits(new Rectangle(0,0,W,B),ImageLockMode.WriteOnly,PixelFormat.Format32bppRgb);
 Marshal.Copy(pixels,0,data.Scan0,pixels.Length);bmp.UnlockBits(data);
 }
 static string folder=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"EmberGrove");
 static string save=Path.Combine(folder,"world.dat");
 static int[] bag=new int[7];
 static int berries=2,pim=30,round,slot=1,mode=0,fx,fy,fz;
 static bool offer,hasFire,warm,ground=true,dig,saved,hiddenMouse;
 static double progress,until,next=30;
 static long oldHit;
 static string msg="",result="";
 static Random rng=new Random();
 static HashSet<Keys> keys=new HashSet<Keys>();
 static string[] names={"","흙","돌","나무","잎","모닥불","잔디","열매","기반암","눈","모래","얼음","단풍","탑 벽돌","빛나는 보물","나이테","작업대"};
 static void Note(string s){msg=s;until=age+3.5;}
 static void Save(){
 try{
 Directory.CreateDirectory(folder);
 using(BinaryWriter w=new BinaryWriter(File.Create(save+".tmp"))){
 w.Write(102);w.Write(seed);w.Write(X);w.Write(Y);w.Write(Z);w.Write(angle);w.Write(pitch);w.Write(age);w.Write(life);w.Write(heat);
 w.Write(pim);w.Write(berries);w.Write(round);w.Write(offer);w.Write(next);foreach(int n in bag)w.Write(n);w.Write(gear);w.Write((byte)toolMode);
 w.Write(link==null?edits.Count:0);if(link==null)foreach(var e in edits){w.Write(e.Key);w.Write(e.Value);}
 }
 if(File.Exists(save))File.Replace(save+".tmp",save,save+".bak");else File.Move(save+".tmp",save);saved=true;
 }catch(Exception){Note("저장 실패 · 폴더 접근 권한을 확인하세요");}
 }
 static void ReadWorld(string path){
 using(BinaryReader r=new BinaryReader(File.OpenRead(path))){
 int ver=r.ReadInt32();if(ver!=101&&ver!=102)throw new InvalidDataException();
 seed=r.ReadInt32();X=r.ReadDouble();Y=r.ReadDouble();Z=r.ReadDouble();angle=r.ReadDouble();pitch=r.ReadDouble();age=r.ReadDouble();life=r.ReadDouble();heat=r.ReadDouble();
 pim=r.ReadInt32();berries=r.ReadInt32();round=r.ReadInt32();offer=r.ReadBoolean();next=r.ReadDouble();for(int i=0;i<(ver==101?6:7);i++)bag[i]=r.ReadInt32();if(ver==102){gear=r.ReadByte();toolMode=r.ReadByte();}
 int n=r.ReadInt32();edits.Clear();for(int i=0;i<n;i++)edits.Add(r.ReadInt64(),r.ReadByte());
 foreach(var edit in edits)if(edit.Value==5)localWild.Change(edit.Key,5);saved=true;cx=int.MinValue;
 if(ver==101&&!File.Exists(save+".v12"))File.Copy(path,save+".v12");
 }}
 static void Fire(){
 double nearest=625;hasFire=false;
 foreach(var e in edits)if(e.Value==5){
 int x=(int)(e.Key>>32)-2000000,z=(int)((e.Key>>8)&0xffffff)-2000000,y=(byte)e.Key;
 double d=(x+.5-X)*(x+.5-X)+(z+.5-Z)*(z+.5-Z)+(y-Y)*(y-Y);
 if(d<nearest){nearest=d;fx=x;fy=y;fz=z;hasFire=true;}
 }
 warm=nearest<25;
 }
 static bool Solid(double x,double y,double z){
 if(Math.Abs(x)>1000000||Math.Abs(z)>1000000||y<0||y>=H-1.75)return true;
 for(int i=(int)Math.Floor(x-.28);i<=x+.28;i++)for(int k=(int)Math.Floor(z-.28);k<=z+.28;k++)
 for(int j=(int)y;j<=y+1.74;j++)if(vox[I(i,j,k)]!=0)return true;
 return false;
 }
 static void Mine(){
 if(hit<=0||hit==8)return;
 if(link!=null){if(pending==null&&sent==null)pending=new Block(hx,hy,hz,0,(byte)hit);progress=0;return;}
 Put(hx,hy,hz,0);Reward(hit);hit=0;progress=0;
 }
 static void Reward(int hit){
 Stage.Play(2,hit==16?3:hit,.96f,0);
 if(hit==7){berries+=2;Note("열매 +2");}
 else if(hit==14){pim+=50;berries+=3;Note("전망탑 보물 발견!   +50 PIM   열매 +3");}
 else{int m=hit==16?6:hit<=5?hit:hit==12?4:hit==13||hit==11?2:1;bag[m]++;Note(names[Mat(m)]+" +1");}
 }
 static void Place(){
 if(hit==0||bag[slot]==0||py<1||py>=H){Note("가진 블록을 선택하고 가까운 면을 겨냥하세요");return;}
 int id=I(px,py,pz);if(vox[id]!=0)return;vox[id]=(byte)Mat(slot);
 if(Solid(X,Y,Z)){vox[id]=0;Note("조금 떨어져서 설치하세요");return;}
 if(link!=null){vox[id]=0;if(pending==null&&sent==null)pending=new Block(px,py,pz,(byte)Mat(slot),0);return;}
 Put(px,py,pz,(byte)Mat(slot));BlockSound(new Block(px,py,pz,(byte)Mat(slot),0),true);bag[slot]--;if(slot==5)Note("모닥불을 피웠어요 · 반경 5칸 안에서 체온 회복");
 }
 static void Craft(){
 if(sent!=null||pending!=null)return;
 if(bag[3]<3||bag[2]<2){Note("나무 3개와 돌 2개가 필요해요");return;}
 bag[3]-=3;bag[2]-=2;bag[5]++;slot=5;Note("모닥불 완성! 바닥을 보고 오른쪽 클릭");
 }
 static void Bet(int i){
 if(!offer||pim<10)return;
 int n=rng.Next(6);bool win=n%2==i,dice=round%2==1;
 offer=false;pim+=win?10:-10;
 if(win){if(dice)berries+=2;else{bag[3]+=3;bag[2]+=2;}}
 result=(dice?"주사위 "+(n+1):n%2==0?"왼쪽 카드":"오른쪽 카드")+"   /   "+(win?"성공!  +10 PIM  "+(dice?"열매 +2":"나무 +3  돌 +2"):"실패  -10 PIM");
 Save();
 }
 static int K(Keys k){return keys.Contains(k)?1:0;}
 static void Look(double a,double b){angle+=a;pitch=Math.Max(-1.52,Math.Min(1.52,pitch-b));}
 static void MoveAxis(double x,double z){
 if(!Solid(x,Y,z)){X=x;Z=z;}
 else if(ground&&!Solid(x,Y+1,z)&&!Solid(X,Y+1,Z)){X=x;Z=z;Y+=1;}
 }
 static void Tick(double dt){
 int before=(int)age;age+=dt;Interpolate(dt);double oldX=X,oldZ=Z,fall=vy;bool stood=ground;
 if(age>=next){next+=60;round++;pim+=10;offer=true;Note("여행 보너스 +10 PIM   ·   G 행운의 쉼터");}
 Look((K(Keys.Right)-K(Keys.Left))*dt*2,(K(Keys.Down)-K(Keys.Up))*dt*2);
 int a=K(Keys.W)-K(Keys.S),b=K(Keys.D)-K(Keys.A);
 double speed=(K(Keys.ShiftKey)>0?8.8:4.7)*dt/Math.Max(1,Math.Sqrt(a*a+b*b));
 MoveAxis(X+speed*(a*Math.Sin(angle)+b*Math.Cos(angle)),Z);
 MoveAxis(X,Z+speed*(a*Math.Cos(angle)-b*Math.Sin(angle)));
 Stream();
 if(ground&&K(Keys.Space)>0){vy=8.1;Emit(4,0,.93f,0);Emit(0,Under(),.54f,0);}
 vy=Math.Max(-18,vy-20*dt);ground=false;
 if(!Solid(X,Y+vy*dt,Z))Y+=vy*dt;
 else{if(vy<0){ground=true;Y=Math.Round(Y);}vy=0;}
 Gait(oldX,oldZ,stood,fall,dt);Motion(dt);
 Fire();Wildlife(dt);heat=Math.Max(0,Math.Min(100,heat+dt*(warm?12:Clock%180>=110?-2.4:5)));
 if(heat<=0)life-=dt*4.5;
 if(life<=0){life=heat=100;X=Z=.5;Y=25;vy=0;Stream();while(Y<78&&Solid(X,Y,Z))Y++;if(link==null){age=Math.Ceiling(age/180)*180;next=age+30;}Note("기력을 잃어 출발지로 돌아왔어요");}
 if(before!=(int)age&&(int)age%20==0)Save();
 }
 static Color gold=Color.FromArgb(255,209,121),white=Color.FromArgb(255,251,232),panel=Color.FromArgb(207,11,32,41);
 static void Box(Graphics g,Color c,float x,float y,float w,float h){using(Brush b=new SolidBrush(c))g.FillRectangle(b,x,y,w,h);}
 static void TextAt(Graphics g,string text,float x,float y,float size,Color col){
 using(Font f=new Font("Malgun Gothic",size,FontStyle.Bold,GraphicsUnit.Pixel))
 using(Brush b=new SolidBrush(col)){g.DrawString(text,f,Brushes.Black,x+1,y+2);g.DrawString(text,f,b,x,y);}
 }
 static string[] sol={
 "..kkk......kkk..","..kwwkkkkkkwwk..",".kwoowwwwwoowwk.",".kwwwwwwwwwwwwk.",".kowwwoowwwwwok.",".kookwwwwwkwwok.",".kwwkwwwwwkwwwk.",".kwwwwwkkwwwwwk.","..kwwwwwwwwwwk..","...krrrrrrrrk...","...kgggyygrrk..k","..kgtgggggrrkkwk","..kwtggtggwwkwwk","..kyyggtggggkwk.","..kyykkkkkkkkk..","....kwwkkwwk....","....kkkkkkkk...."};
 static void Mascot(Graphics g,int x,int y,int s){
 Color[] pal={Color.FromArgb(21,44,51),white,Color.Peru,Color.Coral,Color.Teal,gold,Color.LightSeaGreen};
 for(int j=0;j<sol.Length;j++)for(int i=0;i<sol[j].Length;i++){int m="kworgyt".IndexOf(sol[j][i]);if(m>=0)Box(g,pal[m],x+s*i,y+s*j,s,s);}
 }
 static void Draw(Graphics g,int w,int h){
 g.InterpolationMode=InterpolationMode.NearestNeighbor;g.PixelOffsetMode=PixelOffsetMode.Half;
 g.DrawImage(bmp,0,0,w,h);
 g.ScaleTransform(w/1280f,h/720f);if(link!=null&&mode==1)People(g);
 if(mode==0||mode==2){
 using(var shade=new LinearGradientBrush(new Rectangle(0,0,1000,720),Color.FromArgb(238,9,26,36),Color.Transparent,0f))g.FillRectangle(shade,0,0,1000,720);
 TextAt(g,"E M B E R    G R O V E      /      1.3",82,118,18,gold);
 TextAt(g,mode==0?"불씨의 숲":"잠시 쉬기",74,145,78,white);
 TextAt(g,"눈 덮인 산 너머, 오래된 전망탑에 보물이 잠들어 있어요.",82,264,20,white);
 TextAt(g,"해가 지기 전에 나무 3개와 돌 2개로 불을 피우세요.",82,299,20,white);
 Box(g,Color.FromArgb(178,98,38),84,374,316,66);Box(g,Color.FromArgb(255,181,76),84,369,316,64);
 TextAt(g,mode==2||saved?"이어서 탐험하기   Enter":"숲으로 들어가기   Enter",109,385,22,white);
 TextAt(g,"WASD  이동     Shift  달리기     Space  점프     마우스  시점",82,494,17,white);
 TextAt(g,"왼쪽 길게  채집     오른쪽  설치     1–6  선택     F  모닥불",82,528,17,white);
 TextAt(g,"I  가방·제작    E  열매    G  쉼터    M  지도    F5  시점    F11  전체 화면",82,562,17,white);
 TextAt(g,"Esc  메뉴      L  메뉴에서 서버 선택으로 돌아가기",82,596,17,gold);
 TextAt(g,"F6  음악 "+(Ambience.music?"켜짐":"꺼짐")+"     F7  작게     F8  크게     F9  음소거     "+(Stage.ready?"효과음  "+Stage.Level+"%":"오디오 장치 확인"),82,630,17,white);
 Mascot(g,927,355,15);
 }else if(mode==5){Pack(g);
 }else if(mode==3){
 Box(g,panel,297,148,686,424);TextAt(g,"행운의 쉼터",341,183,38,gold);
 TextAt(g,"잔액 "+pim+" PIM     /     참가비 10 PIM     /     승률 50%",344,258,20,white);
 bool dice=round%2==1;
 TextAt(g,dice?"주사위 홀짝을 맞히면 20 PIM과 열매 2개":"불씨 카드를 찾으면 20 PIM과 나무 3개, 돌 2개",344,313,21,white);
 TextAt(g,"실패하면 참가비만 잃습니다.  한 번만 참여할 수 있어요.",344,356,18,white);
 TextAt(g,offer?(dice?"[1] 홀수         [2] 짝수":"[1] 왼쪽 카드         [2] 오른쪽 카드"):result,344,419,24,gold);
 TextAt(g,"Esc   탐험으로 돌아가기",344,506,18,white);
 }else if(mode==4){
 Box(g,panel,300,40,680,640);
 TextAt(g,"주변 지도    +Z ↑",340,57,24,gold);
 for(int i=-60;i<=60;i++)for(int k=-60;k<=60;k++){
 int x=(int)X+i*4,z=(int)Z+k*4,l=Terrain(x,z);
 Color c=l<=16?Color.SkyBlue:l>=34?white:Color.FromArgb(53+l*2,109+l*2,85);
 if(((x-8)&255)<4&&((z-26)&255)<4)c=Color.OrangeRed;
 Box(g,c,640+i*4,350-k*4,4,4);
 }
 Friends(g);Box(g,Color.Black,634,344,14,14);Box(g,gold,637,347,8,8);
 g.DrawLine(Pens.Yellow,641,351,641+(float)Math.Sin(angle)*16,351-(float)Math.Cos(angle)*16);
 TextAt(g,"노랑  내 위치    /    빨강  전망탑    /    M  닫기",368,616,19,white);
 }else{
 Weather(g);if(!external)Hands(g);Badge(g);Box(g,panel,24,22,273,114);Mascot(g,32,42,4);
 TextAt(g,"솔     "+pim+" PIM",111,30,20,gold);
 TextAt(g,"생명 "+(int)life+"   체온 "+(int)heat,111,65,18,white);
 TextAt(g,"E  열매 × "+berries+(warm?"   온기":""),111,97,17,white);
 Box(g,panel,938,22,318,114);
 TextAt(g,((int)Clock/180+1)+"일차    "+(Clock%180<110?"밤까지 "+(int)(110-Clock%180):"아침까지 "+(int)(180-Clock%180))+"초",955,32,19,gold);
 TextAt(g,"F  모닥불    나무 "+bag[3]+"/3    돌 "+bag[2]+"/2",955,66,18,white);
 TextAt(g,offer?"G  행운의 쉼터 열기":"다음 쉼터까지 "+(int)(next-age)+"초",955,98,16,white);
 Box(g,panel,24,140,273,86);TextAt(g,"M  지도     X "+(int)X+"    Y "+(int)Y+"    Z "+(int)Z,31,144,16,white);
 TextAt(g,"I   가방 · 제작     F5   시점",31,172,16,gold);
 TextAt(g,ToolLabel(),31,197,16,white);if(pace>.15f)TextAt(g,!ground?"공중":jog>.5f?"달리기":"걷기",211,197,16,teal);
 if(danger)TextAt(g,"서리귀 접근  ·  불빛을 찾으세요",482,119,21,Color.Salmon);
 var cross=g.Save();g.TranslateTransform((float)aimU-640,(float)aimV-360);
 Box(g,white,629,359,23,3);Box(g,white,639,349,3,23);
 if(hit!=0)TextAt(g,names[hit],615,382,16,white);
 if(progress>0)Box(g,gold,594,410,(float)progress*92,5);
 g.Restore(cross);if(until>age){Box(g,panel,360,544,560,42);TextAt(g,msg,376,551,18,gold);}
 for(int i=1;i<=6;i++){
 int p=272+(i-1)*124;Box(g,i==slot?gold:panel,p,612,116,82);Box(g,panel,p+3,615,110,76);
 TextAt(g,i+"   "+names[Mat(i)],p+11,621,17,white);ItemIcon(g,Mat(i),p+12,651,27);
 TextAt(g,"× "+bag[i],p+45,650,19,gold);
 }
 }
 g.ResetTransform();
 }
 Stopwatch watch=Stopwatch.StartNew();double last;
 Point Center(){return PointToScreen(new Point(ClientSize.Width/2,ClientSize.Height/2));}
 void Mode(int m){
 mode=m;Ambience.playing=m==1||m==5;dig=false;keys.Clear();if(m!=1){jog=0;pace=0;progress=0;leftReach=rightReach=0;sway=0;settle=0;Stage.Clear();}
 if(m==1){Cursor.Position=Center();if(!hiddenMouse){Cursor.Hide();hiddenMouse=true;}}
 else if(hiddenMouse){Cursor.Show();hiddenMouse=false;}
 last=watch.Elapsed.TotalSeconds;Invalidate();
 }
 void Step(object sender,EventArgs e){
 Pump();if(IsDisposed||mode!=1)return;
 double now=watch.Elapsed.TotalSeconds,dt=Math.Min(.12,now-last);last=now;
 Point p=Cursor.Position,q=Center();Look((p.X-q.X)*.0027,(p.Y-q.Y)*.0027);Cursor.Position=q;
 while(dt>0){Tick(Math.Min(dt,.02));dt-=.02;}
 Render();Invalidate();
 }
 protected override void OnPaint(PaintEventArgs e){Draw(e.Graphics,ClientSize.Width,ClientSize.Height);}
 protected override bool IsInputKey(Keys k){return k==Keys.Tab||base.IsInputKey(k);}
 protected override void OnKeyDown(KeyEventArgs e){
 if(!keys.Add(e.KeyCode))return;
 Keys k=e.KeyCode;
 if(k==Keys.F6){Ambience.music=!Ambience.music;Note(Ambience.music?"배경음악 켜짐":"배경음악 꺼짐");Invalidate();return;}
 if(mode==5){
 if(k==Keys.Escape||k==Keys.I||k==Keys.C||k==Keys.Enter)Mode(1);
 else if(k>=Keys.D1&&k<=Keys.D6)slot=(int)k-(int)Keys.D0;
 else if(k==Keys.E)Eat();
 Invalidate();return;}
 if(k==Keys.F7||k==Keys.F8||k==Keys.F9){Stage.LevelKey(k==Keys.F7?-5:k==Keys.F8?5:0);Note("효과음  "+Stage.Level+"%");Invalidate();return;}
 if(k==Keys.F11){bool full=FormBorderStyle==FormBorderStyle.None;WindowState=FormWindowState.Normal;FormBorderStyle=full?FormBorderStyle.Sizable:FormBorderStyle.None;if(!full)WindowState=FormWindowState.Maximized;return;}
 if(mode!=1){
 if(k==Keys.L&&mode==2){Close();return;}
 if(mode==3&&(k==Keys.D1||k==Keys.D2))Bet(k==Keys.D1?0:1);
 if(k==Keys.Enter||k==Keys.Escape||mode==4&&k==Keys.M)Mode(1);
 Invalidate();return;}
 if(k==Keys.Escape||k==Keys.P){Save();Mode(2);}
 if(k==Keys.M)Mode(4);
 if(k==Keys.F5){third=!third;Note(third?"3인칭 시점":"1인칭 시점");}
 if(k==Keys.I||k==Keys.C){hint="";Mode(5);return;}
 if(k==Keys.G){if(offer)Mode(3);else Note("다음 쉼터까지 "+(int)(next-age)+"초");}
 if(k==Keys.F)Craft();
 if(k==Keys.E)Eat();
 if(k>=Keys.D1&&k<=Keys.D6)slot=(int)k-(int)Keys.D0;
 }
 protected override void OnKeyUp(KeyEventArgs e){keys.Remove(e.KeyCode);}
 protected override void OnMouseDown(MouseEventArgs e){
 if(mode==5){if(e.Button==MouseButtons.Left)PackClick(e.X*1280/ClientSize.Width,e.Y*720/ClientSize.Height);Invalidate();return;}
 if(mode==0||mode==2){int u=e.X*1280/ClientSize.Width,v=e.Y*720/ClientSize.Height;if(u>=84&&u<=400&&v>=369&&v<=439)Mode(1);return;}
 if(mode!=1)return;if(e.Button==MouseButtons.Left)dig=true;if(e.Button==MouseButtons.Right)Place();
 }
 protected override void OnMouseUp(MouseEventArgs e){dig=false;}
 protected override void OnMouseWheel(MouseEventArgs e){slot=(slot+5-Math.Sign(e.Delta))%6+1;}
 protected override void OnDeactivate(EventArgs e){if(mode==1){Save();Mode(2);}base.OnDeactivate(e);}
 protected override void OnFormClosing(FormClosingEventArgs e){timer.Stop();if(poll!=null&&sent!=null){try{if(poll.Wait(600))Apply(poll.Result);}catch{}}if(mode!=0)Save();Mode(0);timer.Dispose();base.OnFormClosing(e);}
 Timer timer=new Timer();
 Grove(){
 Text="불씨의 숲  |  Ember Grove 1.3";DoubleBuffered=true;ResizeRedraw=true;StartPosition=FormStartPosition.CenterScreen;
 ClientSize=new Size(1152,648);MinimumSize=new Size(800,490);
 Shown+=(s,e)=>{Mode(1);};
 timer.Interval=10;timer.Tick+=Step;timer.Start();
 }
 [STAThread]static void Main(){
 #if TEST
 Test();
 #else
 Application.EnableVisualStyles();Application.SetCompatibleTextRenderingDefault(false);RunGame();
 #endif
 }
}

