using System;
using System.IO;
using System.Drawing;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Windows.Forms;
partial class Grove {
    static void NetworkRide(Link first, Link second, Peer me,Peer friend){
        me.ride=1;me.energy=.75f;
        var frame=first.Poll(me,null);
        Check(frame.wild.Exists(c=>c.kind==4)&&frame.wild.Exists(c=>c.kind==5),"both birds in LAN snapshot");
        var observer=second.Poll(friend,null);
        Check(observer.peers[0].ride==1&&observer.peers[0].energy>.7,"remote car moving");
        me.ride=2;first.Poll(me,null);
        Check(second.Poll(friend,null).peers[0].ride==2,"remote boat");
        me.ride=0;me.energy=0;first.Poll(me,null);
        Check(second.Poll(friend,null).peers[0].ride==0,"remote dismount");
    }
    static void Expedition(){
        Stage.Prepare();ResetPlay();link=null;mode=1;Stream();Wildlife(0);
        localWild.UseReactionSeed(0);
        Score.Selected=1;Preferences.values[1]=85;SetPixels(960);
        using(var sound=new MemoryStream())using(var video=File.Create("frames.bgr"))
        using(var frame=new Bitmap(960,540,PixelFormat.Format32bppRgb))using(var g=Graphics.FromImage(frame)){
            byte[] pixelsOut=new byte[960*540*4];
            for(int i=0;i<960;i++){
                if(i==0){X=.45;Z=1.25;}
                if(i<81)AimAt(fauna.Find(c=>c.kind==1));
                if(i==30||i==80){Render();HuntNow();}
                if(i==81)Check(rabbitMeat==1,"rabbit hit sequence");
                if(i==146){ResetPlay();mode=1;Stream();Wildlife(0);SetPixels(960);}
                if(i>=146&&i<300)AimAt(fauna.Find(c=>c.kind==5));
                if(i==300){ResetPlay();mode=1;Stream();Wildlife(0);SetPixels(960);}
                if(i>=300&&i<365)AimAt(fauna.Find(c=>c.kind==4));
                if(i==364){Render();HuntNow();}
                if(i==365)Check(quail==1,"quail contact");
                if(i==424){ResetPlay();mode=1;SetPixels(960);X=.5;Z=-3.5;Y=25;Stream();ToggleRide();until=0;}
                if(i==449)keys.Add(Keys.W);
                if(i==501){keys.Clear();keys.Add(Keys.Space);}
                if(i==533)keys.Add(Keys.A);
                if(i==582){
                    ResetPlay();mode=1;SetPixels(960);X=.5;Z=16.5;Y=21;
                    Stream();ToggleRide();until=0;keys.Add(Keys.W);
                    Check(ride==1,"start on the bank");
                }
                if(i==637)keys.Add(Keys.A);
                if(i==693)keys.Remove(Keys.A);
                if(i==712)Check(ride==2,"arrive in lake");
                if(i==788){keys.Clear();keys.Add(Keys.Space);}
                if(i==838){mode=6;audioRow=1;}
                if(i==922)mode=1;
                if(mode==1){StepN(1);Render();}
                Draw(g,960,540);
                var data=frame.LockBits(new Rectangle(0,0,960,540),ImageLockMode.ReadOnly,PixelFormat.Format32bppRgb);
                Marshal.Copy(data.Scan0,pixelsOut,0,pixelsOut.Length);frame.UnlockBits(data);video.Write(pixelsOut,0,pixelsOut.Length);
                byte[] chunk=Samples(800);
                if(i>=900)for(int j=0;j<chunk.Length;j+=2){
                    short val=(short)(BitConverter.ToInt16(chunk,j)*(959-i)/59.0);
                    chunk[j]=(byte)val;chunk[j+1]=(byte)(val>>8);
                }
                sound.Write(chunk,0,chunk.Length);
                if(i==34||i==188||i==330||i==486||i==613||i==733||i==801||i==898)frame.Save("clip"+i+".png",ImageFormatForTest());
            }
            Wav("game.wav",sound.ToArray());
        }
    }
    static void MusicChecks(){
        Stage.Clear();
        Preferences.values[2]=0;Preferences.values[1]=90;
        Ambience.playing=Ambience.music=true;
        Score.Selected=0;
        for(int i=1;i<Score.Titles.Length;i++){
            NextTrack();
            Samples(60000);
            byte[] data=Samples(16000);
            Check(Score.Selected==i&&Array.Exists(data,b=>b!=0),"embedded stereo track "+i);
        }
        Score.Selected=0;Preferences.Load();
        Check(Score.Selected==4&&Score.Label=="04 불씨의 노래","restore selected ember theme");
        Ambience.music=false;Samples(50000);
        Check(Array.TrueForAll(Samples(3200),b=>b==0),"music mute independent of selection");
        Ambience.music=true;
        NextTrack();Check(Score.Selected==0,"cycle back to original music");
        Preferences.values[1]=68;Preferences.values[2]=65;Preferences.Save();
        Ambience.playing=false;Samples(64000);
        Stage.Clear();Stage.Play(5,1,1,0);
        byte[] hitClip=Samples(12000);Stage.Clear();Stage.Play(5,2,1,0);
        byte[] finalClip=Samples(12000);
        Check(Array.Exists(hitClip,c=>c!=0)&&Array.Exists(finalClip,c=>c!=0)&&
            Net.Hex(hitClip)!=Net.Hex(finalClip),"distinct contact and finishing sounds");
    }
    static void TravelTests(){
        string previous=folder;
        try{
            folder=Path.Combine(Net.root,"Travel"); link=null;
            Stage.Prepare();ResetPlay();mode=1;Stream();Wildlife(0);SetPixels(1280);
            var quailBird=fauna.Find(c=>c.kind==4);
            var singer=fauna.Find(c=>c.kind==5);
            Check(quailBird!=null&&singer!=null&&singer.y>25,"quail and songbird");
            AimAt(quailBird);Render();
            Check(Quarry()==quailBird,"quail targeting");
            Shot("quail");
            AimAt(singer);Shot("songbird");AimAt(quailBird);Render();
            HuntNow();
            Check(quail==1&&impacts.Count==1&&impacts[0].hit.final,"single quail reward and impact");
            age+=.08;Shot("burst");
            CookBird(false,false);Check(quail==1&&skewers==0,"skewer requires campfire");
            warm=true;CookBird(false,false);Save();Join(null);
            Check(skewers==1&&quail==0,"skewer survives reload");
            life=55;heat=36;Cook();
            Check(skewers==0&&life==80&&heat==56,"skewer restores warmth and life");
            byte[] modern=File.ReadAllBytes(save);
            Array.Resize(ref modern,modern.Length-8);
            BitConverter.GetBytes(102).CopyTo(modern,0);File.WriteAllBytes(save,modern);Join(null);
            Check(life==80&&heat==56&&quail==0,"1.5 complete save migration");
            ResetPlay();mode=1;Stream();SetPixels(1280);Wildlife(0);
            var rabbit=fauna.Find(c=>c.kind==1);AimAt(rabbit);Render();HuntNow();
            age+=.07;Shot("impact");
            Check(impacts.Count==1&&!impacts[0].hit.final&&rabbit.health==1,"wound feedback without loot");
            StepN(36);Check(impacts.Count==0,"short impact lifetime");
            var flying=fauna.Find(c=>c.kind==5);
            Check(flying!=null&&Math.Abs(flying.x-3)>.01,"bird moves in flight");
            ResetPlay();mode=1;Stream();SetPixels(1280);
            ToggleRide();Check(ride==1&&third&&Me("SOL").ride==1,"board car in chase view");
            keys.Add(Keys.W);StepN(24);keys.Clear();until=0;Shot("car");
            Check(driveSpeed>5&&Z>1.5,"car accelerates");
            keys.Add(Keys.Space);StepN(17);keys.Clear();
            Check(driveSpeed==0,"braking");
            Put(0,25,4,2);Put(0,26,4,2);keys.Add(Keys.W);StepN(65);keys.Clear();
            Check(Z<4,"solid wall blocks driving");
            ToggleRide();Check(ride==0&&!third,"dismount restores view");
            ResetPlay();mode=1;X=.5;Z=25.5;Y=17;Stream();SetPixels(1280);
            Check(Under()==11,"generated lake at base of hill");
            ToggleRide();Check(ride==2,"board boat");
            keys.Add(Keys.W);StepN(70);keys.Clear();until=0;
            Check(Z>31&&ride==2,"boat travels over water");Shot("boat");
            third=false;Shot("helm");third=true;
            keys.Add(Keys.S);StepN(300);keys.Clear();
            Check(Z<24&&ride==1,"automatic transition to shore");
            keys.Add(Keys.W);StepN(192);keys.Clear();Check(ride==2,"automatic launch from land");
            life=0;Die();Check(ride==0&&Me("SOL").ride==0,"death dismounts");
            MusicChecks();
        }finally{folder=previous;ResetPlay();}
    }
}
