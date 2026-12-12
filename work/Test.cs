using System;
using System.Drawing;
using System.Diagnostics;
partial class Grove{
 static void Check(bool value){if(!value)throw new Exception("Test failed");}
 static void Shot(string name){
 Render();using(Bitmap img=new Bitmap(960,540)){using(Graphics g=Graphics.FromImage(img))Draw(g,960,540);img.Save(name+".png",System.Drawing.Imaging.ImageFormat.Png);}
 }
 static void Test(){
 folder=Environment.CurrentDirectory;save=folder+"\\test.dat";Stream();Shot("title");mode=1;Shot("play");
 Stopwatch sw=Stopwatch.StartNew();for(int i=0;i<20;i++)Render();Console.WriteLine("ms/frame "+sw.ElapsedMilliseconds/20.0);
 Check(!Solid(X,Y,Z));
 for(int i=0;i<3;i++){hit=Ray(3/4.3,(25.5+i-Y-1.55)/4.3,3/4.3,true);Console.WriteLine(hit);Check(hit==3);Mine();}
 for(int i=-2;i>=-3;i--){hit=Ray(i/4.0,-1.05/4,3/4.0,true);Check(hit==2);Mine();}
 Craft();Check(bag[5]==1);hit=Ray(0,-.75,.66,true);Place();Fire();Check(warm);
 for(int i=0;i<9200;i++)Tick(.02);Check(life==100&&round==3);Bet(0);Check(!offer);
 X=-998765;Z=999991;Stream();Y=Terrain((int)X,(int)Z)+7;Shot("far");
 X=Z=.5;Y=25;Stream();Check(vox[I(3,25,3)]==0);Save();edits.Clear();ReadWorld(save);Stream();Check(vox[I(3,25,3)]==0&&warm);
 keys.Add(System.Windows.Forms.Keys.W);keys.Add(System.Windows.Forms.Keys.ShiftKey);
 for(int i=0;i<150;i++)Tick(.02);Console.WriteLine("walked "+Z);Check(Z>12);
 Console.WriteLine("OK");
 }
}

