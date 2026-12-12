using System;
using System.Collections.Generic;
using System.Drawing;
partial class Grove {
 // Keep a short interpolation interval so individual network frames don't snap the wrists.
 static void UpdatePeers(List<Peer> incoming){
 foreach(Peer n in incoming)foreach(Peer p in peers)if(n.id==p.id){
 n.shownLeft=p.shownLeft;n.shownRight=p.shownRight;n.shownStride=p.shownStride;
 break;
 }
 peers=incoming;
 }
 static void Interpolate(double dt){
 float k=(float)(1-Math.Exp(-dt*33));
 foreach(Peer p in peers){
 p.shownLeft+=(p.left-p.shownLeft)*k;p.shownRight+=(p.right-p.shownRight)*k;p.shownStride+=(p.stride-p.shownStride)*k;
 }}
 static void RemoteArm(Graphics g,float u,float v,int s,float side,float t,float stride,float forward,float depthFactor){
 float x=u+side*s*4,y=v+s;
 float endX=x+s*(side*(1.52f-2.4f*t)+forward*t*6.2f+forward*stride*.9f);
 float endY=y+s*(3.6f-5.5f*t+stride*1.4f);
 float half=s*(1.28f+t*(.32f+.5f*depthFactor));
 for(int pass=0;pass<2;pass++)for(int i=0;i<9;i++){
 float f=i/9f;
 float tx=x+(endX-x)*f+side*s*1.2f*4*f*(1-f),ty=y+(endY-y)*f;
 if(pass==0)Tile(g,0x154247,tx-s*1.52f,ty-s*1.45f,s*3.04f,s*2.9f);
 else Tile(g,i<6?0x1c9988:0xff8141,tx-s*1.25f,ty-s*1.13f,s*2.5f,s*2.26f);
 }
 Tile(g,0x503e35,endX-half*1.1f,endY-half*1.1f,half*2.2f,half*2.2f);
 Tile(g,0xedbf83,endX-half,endY-half,half*2,half*2);Tile(g,0xffe6b5,endX-half,endY-half,half*1.84f,half*1.72f);for(int n=0;n<3;n++)Tile(g,0xfff6d4,endX-half+n*.64f*half,endY-half,half*.57f,half*.74f);
 }
 static void Partner(Graphics g,Peer p,int u,int v,int size,double d){
 double a=p.facing-angle;float side=(float)Math.Sin(a),face=(float)-Math.Cos(a);
 bool back=face<-.05;
 float t=p.shownStride,one=back?p.shownLeft:p.shownRight,two=back?p.shownRight:p.shownLeft;
 int y0=v-(int)(Math.Abs(t)*size*.59f);
 if(back&&Math.Abs(side)<.55f){
 RemoteArm(g,u,y0,size,-1,one,t,side,face);RemoteArm(g,u,y0,size,1,two,-t,side,face);}
 for(int j=0;j<sol.Length;j++)for(int i=0;i<sol[j].Length;i++){
 int x=u-size*8+i*size,y=y0-size*9+j*size;
 if(j>=15)y-=(int)(Math.Max(0,i<8?t:-t)*size*1.55f);
 int m="kworgyt".IndexOf(sol[j][i]);if(m<0)continue;
 if(j>=10&&j<=13&&(i<4||i>10&&i<=12))continue;
 if(back&&j>=3&&j<=7&&i>=3&&i<=12)m=j>5?1:2;
 if(back&&j>=10&&j<=13&&i>=5&&i<=9)m=(j==11&&i==7)?5:4;
 if(x<0||x>=1280||y<0||y>=720||depth[(y*B/720)*W+x*W/1280]<d-.2)continue;
 Color c=skin[m];float light=(float)(.5+.5*day);
 if(hasFire&&Math.Abs(p.x-fx)<5&&Math.Abs(p.z-fz)<5)light=.94f;
 Box(g,Color.FromArgb((int)(c.R*light),(int)(c.G*light),(int)(c.B*light)),x,y,size,size);
 }
 if(!back||Math.Abs(side)>=.55f){
 RemoteArm(g,u,y0,size,-1,one,t,side,face);RemoteArm(g,u,y0,size,1,two,-t,side,face);}
 }
}
