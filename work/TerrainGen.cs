using System;
sealed class TerrainGen {
 const int H=80;public int seed;byte[] vox;
 public TerrainGen(int n){seed=n;}
 static int I(int x,int y,int z){return (x&15)|((z&15)<<4)|(y<<8);}
  public int Hash(int x,int z){
 unchecked{uint a=(uint)(x*19990303+z*815891+seed);a=(a^(a>>16))*0x7feb352d;a=(a^(a>>15))*0x846ca68b;return (int)((a^(a>>16))&2147483647);}
 }
 public double Mix(double a,double b,double t){return a+(b-a)*t;}
 public double Noise(int x,int z,int s){
 int i=(int)Math.Floor((double)x/s),k=(int)Math.Floor((double)z/s);
 double a=(x-i*s)/(double)s,b=(z-k*s)/(double)s;
 a=a*a*(3-2*a);b=b*b*(3-2*b);
 return Mix(Mix(Hash(i,k),Hash(i+1,k),a),Mix(Hash(i,k+1),Hash(i+1,k+1),a),b)/2147483648.0;
 }
 public int Terrain(int x,int z){
 double n=Noise(x,z,96),ridge=Math.Max(0,n-.51);
 double h=10+16*n+Noise(x,z,32)*9+Noise(x,z,9)*3+ridge*ridge*120;
 double d=Math.Sqrt((double)x*x+(double)z*z);
 if(d<95){
 double hill=24-Math.Min(9,Math.Max(0,d-6)*.45)+Math.Max(0,26-Math.Abs(x+18)*.85-Math.Abs(z-57)*1.1)+Math.Max(0,19-Math.Abs(x-29)*.69-Math.Abs(z-65)*.75);
 h=Mix(hill,h,Math.Max(0,(d-68)/27));}
 return (int)Math.Min(61,Math.Round(h));
 }
 public void Column(int x,int z){
 int h=Terrain(x,z),r=Hash(x,z),m=h>=34?9:h<=17?10:6;
 for(int j=0;j<H;j++)vox[I(x,j,z)]=(byte)(j==0?8:j==h?m:j<h?(j<h-2?2:1):j<=16?11:0);
 if((Math.Abs(x)>5||Math.Abs(z)>5)&&h>=17&&r%41==0)vox[I(x,h+1,z)]=2;
 if((Math.Abs(x)>5||Math.Abs(z)>5)&&m==6&&r%48==1)vox[I(x,h+1,z)]=7;
 if(z==3&&(x==-3||x==-2))vox[I(x,25,z)]=2;
 if(z==4&&x==1)vox[I(x,25,z)]=7;
 }
 public void ObjectAt(int x,int z,int a,int b){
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
 public void Ruin(int x,int z){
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

 public byte[] Generate(int a,int b){
 vox=new byte[256*H];
  for(int x=a;x<a+16;x++)for(int z=b;z<b+16;z++)Column(x,z);
 for(int x=a-2;x<a+18;x++)for(int z=b-2;z<b+18;z++)ObjectAt(x,z,a,b);
 for(int x=a;x<a+16;x++)for(int z=b;z<b+16;z++)Ruin(x,z);
 return vox;
 }
}