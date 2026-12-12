using System;
using System.Drawing;
using System.Collections.Generic;

partial class Grove {
 static bool third,external;
 static double eyeX,eyeY,eyeZ,aimU=640,aimV=360;
 struct P3 {public double x,y,d;public P3(double a,double b,double c){x=a;y=b;d=c;}}
 static P3 ScreenAt(double x,double y,double z){
 double dx=x-eyeX,dy=y-eyeY,dz=z-eyeZ,a=dx*si+dz*co,d=a*cp+dy*sp;
 double k=W/1.65/Math.Max(.04,d);
 return new P3(W*.5+(dx*co-dz*si)*k,B*.5-(dy*cp-a*sp)*k,d);
 }
 // Perspective-correct depth is shared with the terrain ray marcher.
 static void Triangle(P3 a,P3 b,P3 c,int col){
 double den=(b.y-c.y)*(a.x-c.x)+(c.x-b.x)*(a.y-c.y);
 if(Math.Abs(den)<.00001||a.d<.045||b.d<.045||c.d<.045)return;
 int x0=Math.Max(0,(int)Math.Ceiling(Math.Min(a.x,Math.Min(b.x,c.x)))),x1=Math.Min(W-1,(int)Math.Max(a.x,Math.Max(b.x,c.x)));
 int y0=Math.Max(0,(int)Math.Ceiling(Math.Min(a.y,Math.Min(b.y,c.y)))),y1=Math.Min(B-1,(int)Math.Max(a.y,Math.Max(b.y,c.y)));
 double ux=(b.y-c.y)/den,uy=(c.x-b.x)/den,vx=(c.y-a.y)/den,vy=(a.x-c.x)/den;
 double ia=1/a.d,ib=1/b.d,ic=1/c.d;
 for(int y=y0;y<=y1;y++){
 double u=ux*(x0-c.x)+uy*(y-c.y),v=vx*(x0-c.x)+vy*(y-c.y);
 for(int x=x0;x<=x1;x++,u+=ux,v+=vx){
 if(u<-.00001||v<-.00001||u+v>1.00001)continue;
 int j=y*W+x;double dz=1/(u*ia+v*ib+(1-u-v)*ic);
 if(drawingSelf&&bodyAlpha<1&&dither[(x&3)+(y&3)*4]>=16*bodyAlpha)continue;
 if(depth[j]>dz){depth[j]=(float)dz;pixels[j]=col;actorPixels[j]=painting;}
 }}
 }
 static P3[] verts=new P3[8];
 static double wide=1,rollCos=1,rollSin,tiltCos=1,tiltSin;
 static double mx,my,mz,sn,cs,brightness,lean;
 static void Model(double x,double y,double z,double heading){
 wide=rollCos=tiltCos=1;rollSin=tiltSin=0;lean=0;mx=x;my=y;mz=z;sn=Math.Sin(heading);cs=Math.Cos(heading);
 brightness=.42+.58*day;
 if(hasFire&&Math.Abs(x-fx)<6&&Math.Abs(z-fz)<6)brightness=Math.Max(.91,brightness);
 }
 static void Quad(int a,int b,int c,int d,int color,double light){
 double k=color<0?1:light*brightness;
 int col=RGB(((color>>16)&255)*k,((color>>8)&255)*k,(color&255)*k);
 if(flash>0)col=Blend(col,0xffcf89,flash);
 Triangle(verts[a],verts[b],verts[c],col);Triangle(verts[c],verts[d],verts[a],col);
 }
 static void Cube(double x,double y,double z,double w,double h,double l,int col,double bend=0){
 double r=Math.Cos(bend),s=Math.Sin(bend);
 for(int i=0;i<8;i++){
 double a=x+((i&1)==0?-.5:.5)*w,b=((i&2)==0?-.5:.5)*h,c=((i&4)==0?-.5:.5)*l;
 double forward=z+c*r-b*s+lean*Math.Max(0,y+b*r+c*s-.48);
 a*=wide;
 double height=y+b*r+c*s-lean*lean*y*.44;
 if(rollSin!=0||tiltSin!=0){
    double q=height-.9;
    double v=q*tiltCos+forward*tiltSin;forward=forward*tiltCos-q*tiltSin;
    height=.9+v*rollCos+a*rollSin;a=a*rollCos-v*rollSin;
 }
 verts[i]=ScreenAt(mx+cs*a+sn*forward,my+height,mz-sn*a+cs*forward);
 }
 Quad(0,1,3,2,col,.88);Quad(4,5,7,6,col,.99);Quad(0,2,6,4,col,.72);
 Quad(1,3,7,5,col,.81);Quad(0,1,5,4,col,.59);Quad(2,3,7,6,col,1.08);
 }
 static void Explorer(Peer p,bool own){
 double walk=own?sway:p.shownStride,l=own?leftReach:p.shownLeft,r=own?rightReach:p.shownRight;
 double run=own?jog:p.shownRun,strength=own?pace:p.energy;
 bool airborne=own?!ground:p.jumping;
 double bob=.016*Math.Sin(Clock*3)*(1-strength)+Math.Abs(walk)*(.035+.078*run);
 if(p.ride!=0){
   if(p.driver==null)Vehicle(p);
   bob=Seat(p.ride);airborne=false;walk=run=l=r=0;
 }
 Peer anchor=SeatAnchor(p);double lateral=Lateral(p);
 Model(anchor.x+lateral*Math.Cos(anchor.facing),anchor.y+bob,anchor.z-lateral*Math.Sin(anchor.facing),anchor.facing);
 if(p.ride==3){rollSin=Math.Sin(p.stride);rollCos=Math.Cos(p.stride);tiltSin=Math.Sin(p.left);tiltCos=Math.Cos(p.left);}
 lean=p.ride!=0?.12:run*.244;
 const int fur=0xffe7b7,mask=0xd39553,ink=0x19313b,coat=0x1c9085,hem=0x135563,scarf=0xf16a34;
 Cube(0,.727,0,.61,.69,.44,coat);Cube(0,.48,0,.67,.14,.48,hem);
 Cube(0,.74,.24,.09,.38,.05,0xf7bc58);Cube(0,.78,-.29,.48,.5,.22,0x814a35);
 Cube(0,.87,-.415,.51,.18,.064,0xd88044);Cube(0,.79,-.458,.085,.13,.045,0xffd36a);
 Cube(0,1.09,.0,.72,.18,.57,p.driver!=null?0x54e7ef:scarf);Cube(0,1.13,0,.737,.055,.583,0xffb147);
 Cube(-.21,.97,.275,.135,.26,.085,scarf);
 Cube(0,1.45,0,.85,.62,.694,fur);Cube(0,1.586,-.339,.84,.24,.041,mask);
 Cube(0,1.33,.374,.363,.173,.166,0xfff3d5);Cube(0,1.398,.462,.13,.086,.053,ink);
 Cube(0,.52,-.43,.17,.21,.46,mask,.25);Cube(0,.61,-.733,.195,.21,.24,0xffebc4,.4);
 for(int i=-1;i<=1;i+=2){
 Cube(i*.296,1.78,0,.213,.226,.223,mask);Cube(i*.296,1.78,.108,.118,.123,.036,0xf8a478);
 Cube(i*.331,1.61,.343,.189,.14,.036,mask);Cube(i*.422,1.59,.005,.034,.175,.71,mask);
 Cube(i*.198,1.483,.36,.084,.119,.046,ink);Cube(i*.19,1.512,.39,.029,.035,.013,0xfffdf0);
 double a=p.ride!=0?1.28:airborne?i*.62:walk*i*(.67+.48*run);
 Cube(i*.175,.278,Math.Sin(a)*.15,.24,.38,.239,0x264554,a);
 double lift=airborne?.12:Math.Abs(walk)*.045+run*Math.Max(0,-a)*.143;
 Cube(i*.175,.105+lift,.043+Math.Sin(a)*(.308+.095*run),.265,.184,.33,0x643f33,a*(.35+.3*run));
 double hand=i<0?l:r,b=hand*1.86-(.64+.24*run)*a+(airborne?.37:0);
 if(p.ride!=0)b=1.27;
 Cube(i*.419,.98-.232*Math.Cos(b),Math.Sin(b)*.232,.218,.49,.248,coat,b);
 Cube(i*.419,.98-.43*Math.Cos(b),Math.Sin(b)*.43,.252,.103,.27,scarf,b);
 double bend=b+(.12+run*1.03)*(1-Math.Min(1,Math.Abs(hand)));
 double wristY=.98-.39*Math.Cos(b)-.19*Math.Cos(bend),wristZ=.39*Math.Sin(b)+.19*Math.Sin(bend);
 Cube(i*.419,wristY,wristZ,.232,.231,.252,fur,bend);
 if(i==1&&p.tool!=0){
 double cy=wristY,cz=wristZ;
 Cube(.43,cy+.13,cz+.125,.072,.65,.08,0x835235,.28);
 Cube(.43,cy+.415,cz+.22,.14,.157,p.tool==1?.337:.59,0xa3bec3);
 if(p.tool==1)Cube(.43,cy+.39,cz+.416,.099,.246,.11,0xd7e9df);
 else for(int e=-1;e<=1;e+=2)Cube(.43,cy+.34,cz+.22+e*.3,.093,.146,.128,0xd7e9df);
 }
 }
 }
 static void Models(){
 Array.Clear(actorPixels,0,W*B);painting=0;
 if(external){drawingSelf=true;Explorer(RenderSelf(),true);drawingSelf=false;}
 else if(ride!=0&&passengerOf==null)Vehicle(RenderSelf());
 foreach(Peer p in peers){
 if(p.health==0)continue;
 P3 at=ScreenAt(p.x,p.y+.96,p.z);if((at.d>.42&&at.d<60&&at.x>-W*.3&&at.x<1.3*W)||p.id==passengerOf||p.driver==SelfID)Explorer(p,false);}
 foreach(var c in fauna){painting=c.id;Animal(c);flash=0;}painting=0;
 }
 static void People(Graphics g){
 foreach(var p in peers){
 if(p.health==0)continue;
 Peer seat=SeatAnchor(p);double side=Lateral(p);
 P3 a=ScreenAt(seat.x+side*Math.Cos(seat.facing),seat.y+2.01+Seat(p.ride),seat.z-side*Math.Sin(seat.facing));if(a.d<.7||a.d>55||a.x<0||a.x>=W||a.y<0||a.y>=B)continue;
 if(depth[(int)a.y*W+(int)a.x]<a.d-.55)continue;
 int tw=p.id.Length*18+20,top=(int)(a.y*720/B)-30,u=(int)(a.x*1280/W);
 Box(g,panel,u-tw/2,top,tw,35);
 HealthBar(g,u-tw/2+4,top+28,tw-8,4,p.health,100);
 using(var ft=new Font("Malgun Gothic",17,FontStyle.Bold,GraphicsUnit.Pixel))
 using(var sf=new StringFormat()){sf.Alignment=StringAlignment.Center;g.DrawString(p.id,ft,Brushes.White,new PointF(u,top+3),sf);}
 }}
}
