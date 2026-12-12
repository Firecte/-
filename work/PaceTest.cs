using System;
using System.IO;
using System.Windows.Forms;
using System.Drawing;
using System.Threading;
partial class Grove {
 static bool frameCheck;
 static int frameTotal;
 static void Paced(){
 frameCheck=true;ResetPlay();mode=1;Stream();Render();
 using(var scene=new Grove()){
 scene.StartPosition=FormStartPosition.Manual;scene.Location=new Point(-8000,-8000);scene.ShowInTaskbar=false;scene.Show();
 while(scene.watch.Elapsed.TotalSeconds<4.25){Application.DoEvents();Thread.Sleep(1);}
 Console.WriteLine("Offscreen window, target 60, frames "+frameTotal+" elapsed "+scene.watch.Elapsed.TotalSeconds.ToString("F3")+" recent "+fps+" width "+W);
 scene.Close();
 Check(frameTotal>=50,"paced UI frame pump");
 }
 }
}
