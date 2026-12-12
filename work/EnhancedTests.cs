using System;
using System.IO;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Drawing;
using System.Net;
using System.Windows.Forms;
using System.Threading;

partial class Grove {
    static void ImprovedTour(){
        Stage.Prepare();ResetPlay();link=null;mode=1;Stream();SetPixels(960);
        Score.Selected=4;Preferences.values[1]=88;
        Z=-3.5;age=95;next=age+30;
        Put(-2,25,3,0);Put(-3,25,3,0);Wildlife(0);localWild.UseReactionSeed(1);
        X=-.46;Z=-1.45;
        using(var sound=new MemoryStream())using(var video=File.Create("frames.bgr"))
        using(var frame=new Bitmap(960,540,PixelFormat.Format32bppRgb))using(var g=Graphics.FromImage(frame)){
            byte[] pixelsOut=new byte[960*540*4];
            for(int i=0;i<1200;i++){
                if(i==36)keys.Add(Keys.W);
                if(i==138)keys.Clear();
                if(i<159)AimAt(fauna.Find(c=>c.kind==1));
                if(i==30){Render();HuntNow();Check(impacts.Count==1,"rabbit in preview");Check(impacts[0].hit.startled,"escape in preview");}
                if(i==176){
                    ResetPlay();mode=1;SetPixels(960);X=.5;Z=16.5;Y=21;age=195;next=age+30;
                    Stream();ToggleRide();until=0;
                    peers.Add(new Peer("해솔",X,Y,Z){driver=SelfID,ride=1});
                }
                if(i==207)keys.Add(Keys.W);
                if(i==262)keys.Add(Keys.A);
                if(i==318)keys.Remove(Keys.A);
                if(i==342)Check(ride==2,"both seats transfer in preview");
                if(i==439){keys.Clear();keys.Add(Keys.Space);}
                if(i==467){
                    ResetPlay();mode=1;SetPixels(960);age=27;next=age+30;Stream();ToggleFlight();
                    Check(ride==3,"launch in preview");until=0;
                }
                if(i==514)keys.Add(Keys.Space);
                if(i==536)keys.Add(Keys.W);
                if(i==594)keys.Remove(Keys.Space);
                if(i==601)keys.Add(Keys.A);
                if(i==660)keys.Remove(Keys.A);
                if(i==719)keys.Add(Keys.D);
                if(i==753)keys.Remove(Keys.D);
                if(i==865){
                    ResetPlay();mode=1;SetPixels(960);X=.5;Z=.5;Y=42;age=SunCycle.Day+39;
                    next=age+30;Stream();pitch=.09;angle=.16;
                }
                if(i==1027){
                    ResetPlay();mode=1;SetPixels(960);age=SunCycle.Day+90;next=age+30;
                    Stream();pitch=-.14;angle=0;Put(0,25,4,5);Fire();
                }
                if(i>=1027)angle=.09*Math.Sin((i-1027)*.013);
                if(i>=865&&i<1027){age+=1.0/60;angle+=.0013;}
                else StepN(1);
                Render();
                Draw(g,960,540);
                var data=frame.LockBits(new Rectangle(0,0,960,540),ImageLockMode.ReadOnly,PixelFormat.Format32bppRgb);
                Marshal.Copy(data.Scan0,pixelsOut,0,pixelsOut.Length);frame.UnlockBits(data);video.Write(pixelsOut,0,pixelsOut.Length);
                byte[] chunk=Samples(800);
                if(i>=1140)for(int j=0;j<chunk.Length;j+=2){
                    short val=(short)(BitConverter.ToInt16(chunk,j)*(1199-i)/59.0);
                    chunk[j]=(byte)val;chunk[j+1]=(byte)(val>>8);
                }
                sound.Write(chunk,0,chunk.Length);
                if(i==15||i==37||i==60||i==103||i==220||i==357||i==632||i==894||i==1155)frame.Save("clip"+i+".png",ImageFormatForTest());
            }
            Wav("game.wav",sound.ToArray());
        }
    }
    static void EnhancedTests(){
        var original=folder;
        try{
            Stage.Prepare();link=null;folder=Path.Combine(Net.root,"Enhanced");
            Directory.CreateDirectory(folder);ResetPlay();Stream();mode=1;
            // Upgrade a real 103 record, retaining the old calendar phase and bonus timer.
            age=180+132;next=age+23;quail=4;Save();
            byte[] legacy=File.ReadAllBytes(save);
            BitConverter.GetBytes(103).CopyTo(legacy,0);File.WriteAllBytes(save,legacy);
            Join(null);
            Check(age>SunCycle.Period+SunCycle.Day&&Math.Abs(SunCycle.Phase(age)-132)<.01&&
                  Math.Abs(next-age-23)<.01&&quail==4,"1.6 night save retains phase, contents and bonus");
            Save();double now=age;Join(null);
            Check(Math.Abs(age-now)<.01,"1.6.1 clock migration is not repeated");
            ResetPlay();mode=1;Stream();SetPixels(960);
            Put(0,28,0,3);ToggleFlight();
            Check(ride==0,"no launch under a low ceiling");
            Put(0,28,0,0);ToggleFlight();
            Check(ride==3&&third,"board floatplane");
            StepN(145);Check(Y>34&&Me("SOL").ride==3,"vertical takeoff");
            keys.Add(Keys.Space);StepN(62);keys.Clear();Check(Y>39,"pilot climbs");
            keys.Add(Keys.W);StepN(70);keys.Add(Keys.A);StepN(14);
            Check(Z>12&&driveSpeed>16&&bankAngle>.12,"flight moves and banks");
            until=0;Shot("flight");
            double h=Y;keys.Clear();keys.Add(Keys.ControlKey);StepN(40);keys.Clear();
            Check(Y<h-1,"pilot descends");
            keys.Add(Keys.Space);StepN(330);keys.Clear();
            Check(Y<=Ceiling&&Y>72,"flight ceiling");
            ToggleFlight();Check(landing,"landing request");
            ToggleFlight();Check(!landing&&ride==3,"landing cancellation");
            ResetPlay();mode=1;Stream();ToggleFlight();StepN(135);
            ToggleFlight();StepN(210);
            Check(ride==0&&ground&&Math.Abs(Y-25)<.01&&!third,"safe touchdown, dismount and view restore");
            ResetPlay();X=.5;Z=30.5;Y=17;mode=1;Stream();ToggleFlight();StepN(155);
            ToggleFlight();StepN(175);
            Check(ride==0&&ground&&Under()==11,"lake landing");
            ToggleRide();Check(ride==2,"board boat after water touchdown");
            ToggleFlight();Check(ride==2,"prevent flight while riding boat");
            ClearTravel();
            // Show the two seats and the nighttime fire in the actual renderer.
            ResetPlay();mode=1;Stream();SetPixels(1280);Wildlife(0);
            ToggleRide();until=0;pitch=-.32;
            var guest=new Peer("달빛",X,Y,Z){ride=1,driver=SelfID};
            peers.Add(guest);Shot("two-car");
            X=.5;Z=28.5;Y=17;angle=-1.18;ride=2;guest.ride=2;age=612;next=age+30;
            Stream();FreshWild();Shot("two-boat");
            ResetPlay();Stream();mode=1;SetPixels(1280);
            age=SunCycle.Day+165;next=age+30;pitch=-.12;
            Put(0,25,4,5);Fire();Wildlife(0);Shot("camp");
        }finally{folder=original;ResetPlay();}
    }

    static void SeatTests(Link first,Link second,Link otherWorld,Peer me,Peer friend){
        var car=new Peer(first.id,.5,25,.5){ride=1};
        var rider=new Peer(second.id,-.7,25,.5);
        var distant=new Peer(second.id,14,25,.5);
        first.Poll(car,null);
        Check(otherWorld.Poll(rider,null,null,0,first.id).seatReply==2,"seat isolated between realms");
        Check(second.Poll(distant,null,null,0,first.id).seatReply==2,"seat distance");
        car.energy=.8f;first.Poll(car,null);
        Check(second.Poll(rider,null,null,0,first.id).seatReply==2,"no boarding at speed");
        car.energy=0;first.Poll(car,null);
        var seat=second.Poll(rider,null,null,0,first.id);
        Check(seat.driver==first.id&&seat.seatReply==1,"board stopped car");
        using(var third=new Link(IPAddress.Loopback,0,"SUN",Net.Identity("SUN"))){
            var witness=third.Poll(rider,null,null,0,first.id);
            Check(witness.driver==null&&witness.seatReply==2&&witness.peers.FindAll(p=>p.driver==first.id).Count==1,
                  "one passenger only");
            car.x=1.5;car.z=27;car.y=17;car.ride=2;
            var update=first.Poll(car,null);
            Peer passenger=update.peers.Find(p=>p.id==second.id);
            Check(passenger.driver==first.id&&passenger.ride==2&&passenger.z==27,"driver carries passenger through shoreline");
            var denied=second.Poll(rider,new Block(1,25,4,0,7));
            Check(denied.status==2&&denied.driver==first.id,"passenger cannot mine");
            witness=third.Poll(rider,null);
            passenger=witness.peers.Find(p=>p.id==second.id);
            Check(passenger.ride==2&&passenger.z==car.z&&passenger.y==17,"observer sees pair, passenger cannot steer");
            Check(second.Poll(rider,null,null,0,"").seatReply==3,"passenger releases seat");
            var aboard=new Peer(second.id,2.5,17,27);
            Check(second.Poll(aboard,null,null,0,first.id).driver==first.id,"direct boat passenger");
            car.ride=0;first.Poll(car,null);
            Check(second.Poll(aboard,null).driver==null,"driver dismount releases rider");
            car.ride=3;car.stride=.24f;first.Poll(car,null);
            var airborne=second.Poll(aboard,null,null,0,first.id);
            var plane=airborne.peers.Find(p=>p.id==first.id);
            Check(airborne.seatReply==2&&plane.ride==3&&plane.stride>.2,"LAN aircraft pose and pilot-only cockpit");
            third.Poll(new Peer(third.id,.5,25,.5){ride=1},null);
            Check(second.Poll(rider,null,null,0,third.id).driver==third.id,"reassign vacated seat");
        }
        Frame closed=null;
        for(int i=0;i<20;i++){Thread.Sleep(24);closed=second.Poll(rider,null);if(closed.driver==null)break;}
        Check(closed.driver==null,"driver disconnect releases passenger");
        // Exercise the active client's join, steering isolation, transition and exit.
        double x0=X,y0=Y,z0=Z,theta=angle,tilt=pitch;
        second.Poll(new Peer(second.id,1.6,25,.5){ride=1},null);
        Apply(first.Poll(me,null));Interpolate(.54);ground=true;AskForSeat();
        Check(seatRequest==second.id&&seatPending,"local passenger asks for the nearest driver");
        string target=seatRequest;seatRequest=null;
        Apply(first.Poll(me,null,null,0,target));Interpolate(.5);FollowSeat();
        Check(passengerOf==second.id&&Grove.third&&ride==1&&Math.Abs(X-1.6)<.02,"client enters passenger camera");
        second.Poll(new Peer(second.id,1.6,17,27){ride=2,energy=.71f},null);
        Apply(first.Poll(Me(first.id),null));keys.Add(Keys.S);Tick(.01);keys.Clear();
        Check(ride==2&&Z==27&&Y==17,"passenger follows boat despite movement keys");
        Shot("passenger");
        AskForSeat();target=seatRequest;seatRequest=null;
        Apply(first.Poll(Me(first.id),null,null,0,target));
        Check(passengerOf==null&&ride==0&&!seatPending,"client dismounts beside boat");
        X=x0;Y=y0;Z=z0;angle=theta;pitch=tilt;ground=true;Stream();until=0;
        first.Poll(me,null);second.Poll(friend,null);
    }
}
