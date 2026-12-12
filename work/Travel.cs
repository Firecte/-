using System;
using System.Drawing;
using System.Windows.Forms;

partial class Grove {
    // V unfolds the expedition vehicle. Its form follows the surface under the seat.
    static byte ride;
    static double driveSpeed,engineAt,birdAt;
    static bool formerView;
    static double Seat(byte vehicle){
        return vehicle==3?.48:vehicle==1?.38:vehicle==2?.21+.038*Math.Sin(Clock*3.4):0;
    }
    static int LakeColor(int x,int z,int u,int v,int side){
        if(side!=1)return 0x217691;
        double a=(x*16+u)*.092,b=(z*16+v)*.24;
        double wave=Math.Sin(b+Clock*2.2+Math.Sin(a+Clock*.54)*1.74)+
                    Math.Sin(.48*b-Clock*1.4+a*.8)*.69;
        return wave>1.55?0xb3efed:wave>1.15?0x5dd3d6:wave<-.81?0x237f9c:0x2a9fb5;
    }
    static byte RideForm(double x,double y,double z){
        int h=(int)Math.Floor(y-.04);
        return h>=0&&h<H&&vox[I((int)Math.Floor(x),h,(int)Math.Floor(z))]==11?(byte)2:(byte)1;
    }
    static void ClearTravel(){
        if(ride!=0)third=formerView;
        ride=0;driveSpeed=engineAt=birdAt=0;
        seatPending=landing=false;seatRequest=passengerOf=null;ascent=liftGoal=bankAngle=nosing=0;
    }
    static bool FitRide(double x,double h,double z){
        if(h<1||h>77||Math.Abs(x)>999999||Math.Abs(z)>999999)return false;
        for(int i=(int)Math.Floor(x-.56);i<=x+.56;i++)
        for(int j=(int)Math.Floor(z-.56);j<=z+.56;j++)
        for(int y=(int)h;y<h+2.13;y++)if(vox[I(i,y,j)]!=0)return false;
        return true;
    }
    static bool OnRoad(double x,double y,double z){
        if(y<1)return false;
        for(int i=(int)Math.Floor(x-.56);i<=x+.56;i++)
        for(int j=(int)Math.Floor(z-.56);j<=z+.56;j++)
            if(vox[I(i,(int)y-1,j)]!=0)return true;
        return false;
    }
    static void ToggleRide(){
        if(Dead||seatPending)return;
        if(passengerOf!=null){AskForSeat();return;}
        if(ride==3){ToggleFlight();return;}
        if(ride!=0){
            ClearTravel();ClearMotion();vxMove=vzMove=0;cameraDistance=-1;Note("내렸습니다.   V  다시 타기");return;
        }
        if(waitingHunt||pending!=null||sent!=null){Note("동작이 끝나면 탑승할 수 있습니다.");return;}
        if(!ground||!FitRide(X,Y,Z)){Note("공간이 넓은 평지나 호수에서 V를 누르세요.");return;}
        formerView=third;third=true;cameraDistance=-1;
        ride=RideForm(X,Y,Z);driveSpeed=vy=vxMove=vzMove=progress=0;
        dig=false;ClearMotion();
        pitch=-.29;
        Stage.Play(5,ride==1?3:4,.7f,0);
        Note("W/S 전진·후진   A/D 회전   Space 제동   V 내리기");
    }
    // Check a footprint and split fast moves so a frame hitch cannot skip a wall.
    static bool DriveTo(double x,double z){
        for(int n=0;n<3;n++){
            double y=Y+(n==1?1:n==2?-1:0);
            if(!FitRide(x,y,z)||n==1&&!FitRide(X,y,Z))continue;
            if(!OnRoad(x,y,z))continue;
            stepRise=Math.Max(-1,Math.Min(1,stepRise+y-Y));
            X=x;Y=y;Z=z;
            byte nextForm=RideForm(X,Y,Z);
            if(nextForm!=ride){
                ride=nextForm;Note(ride==2?"호수 진입   ·   나룻배":"해안 도착   ·   탐험차");
                Stage.Play(5,4,.81f,0);
            }
            return true;
        }
        return false;
    }
    static void Drive(double dt){
        if(!OnRoad(X,Y,Z)||!FitRide(X,Y,Z)){
            ClearTravel();ClearMotion();ground=false;Note("지형이 변해 탑승을 해제했습니다.");return;
        }
        int throttle=K(Keys.W)-K(Keys.S),turn=K(Keys.D)-K(Keys.A);
        double limit=ride==2?11.7:14.5;
        double desired=K(Keys.Space)>0?0:throttle*limit*(throttle<0?.47:1);
        double rate=K(Keys.Space)>0?50:throttle==0?12:ride==2?12:19;
        driveSpeed+=Math.Sign(desired-driveSpeed)*Math.Min(Math.Abs(desired-driveSpeed),dt*rate);
        angle+=dt*turn*(ride==2?1.88:2.32);
        double distance=driveSpeed*dt;
        int count=Math.Max(1,(int)Math.Ceiling(Math.Abs(distance)/.14));
        double dx=Math.Sin(angle)*distance/count,dz=Math.Cos(angle)*distance/count;
        for(int i=0;i<count;i++){
            if(!DriveTo(X+dx,Z+dz)){driveSpeed=0;break;}
        }
        pace=(float)Math.Min(1,Math.Abs(driveSpeed)/limit);
        Stream();
    }
    static void TravelAudio(double dt){
        if(age>=engineAt){
            if(passengerOf==null){
                if(ride==3)Stage.Play(5,6,.38f+pace*.24f,0);
                else if(ride!=0&&pace>.03)Stage.Play(5,ride==1?3:4,.26f+pace*.25f,0);
            }
            foreach(var p in peers)if(p.driver==null&&p.ride!=0&&p.health>0&&(p.energy>.05||p.ride==3))
                Here(5,p.ride==3?6:p.ride==1?3:4,p.x,p.y,p.z,.43f*p.energy+(p.ride==3?.28f:0));
            engineAt=age+.239;
        }
        if(age>=birdAt&&!SunCycle.IsNight(Clock)){
            birdAt=age+7.4;
            foreach(var c in fauna)if(c.kind==5){
                double d=Math.Sqrt((c.x-X)*(c.x-X)+(c.z-Z)*(c.z-Z));
                if(d<13)Stage.Play(5,5,.22f,(float)Math.Max(-.8,Math.Min(.8,((c.x-X)*co-(c.z-Z)*si)/12)));
                break;
            }
        }
    }
    static void TravelHUD(Graphics g){
        if(ride==0){
            TextAt(g,ToolLabel(),31,197,16,white);
            int top=stats?278:232;var near=link==null?null:NearbyDriver();
            Box(g,panel,24,top,273,near==null?36:67);
            TextAt(g,Under()==11?"V  나룻배      B  비행기":"V  탐험차      B  비행기",32,top+7,16,teal);
            if(near!=null)TextAt(g,"X  동승   "+near.id,32,top+34,15,gold);
        }else if(ride==3){
            FlightHUD(g);
        }else if(passengerOf!=null){
            TextAt(g,(ride==1?"탐험차":"나룻배")+"   동승 중   2 / 2",31,197,16,teal);
            Box(g,panel,385,646,510,42);
            TextAt(g,"운전   "+passengerOf+"      F5  시점     X  내리기",408,655,17,white);
        }else{
            if(link!=null){
                string rider=RiderID(SelfID);int top=stats?278:232;
                Box(g,panel,24,top,273,36);
                TextAt(g,rider==null?"1 / 2     정차 시 동료가 X로 탑승":"2 / 2     동승   "+rider,32,top+7,15,gold);
            }
            TextAt(g,(ride==1?"탐험차":"나룻배")+"   "+Math.Abs(driveSpeed).ToString("0.0")+" 칸/초    V 내리기",31,197,16,teal);
            Box(g,panel,344,646,592,42);
            TextAt(g,"W/S 전진·후진     A/D 방향     Space 제동    F5 시점    V 내리기",368,655,17,white);
        }
    }
    static void Vehicle(Peer p){
        if(p.ride==3){PlaneModel(p);return;}
        bool boat=p.ride==2;
        double v=p.energy;
        Model(p.x,p.y+(boat?.038*Math.Sin(Clock*3.4):0),p.z,p.facing);
        if(RiderID(p.id)!=null)wide=1.6;
        const int darkWood=0x673c27,wood=0xc58043,cream=0xffe4ab,steel=0x203a48;
        if(boat){
            Cube(0,.16,0,1.24,.24,2.17,darkWood);
            for(int j=-3;j<=3;j++)Cube(0,.29,j*.29,1.23,.075,.267,j%2==0?0xe0a05a:wood);
            for(int s=-1;s<=1;s+=2){
                Cube(.65*s,.38,0,.135,.4,2.36,0x168e90);
                Cube(.65*s,.58,0,.16,.085,2.4,cream);
                Cube(0,.39,1.1*s,1.23,.36,.22,darkWood,s*.21);
                Cube(0,.47,1.29*s,.87,.26,.22,wood,s*.21);
                Cube(0,.56,1.47*s,.56,.15,.19,cream);
                double sweep=Math.Sin(Clock*5.5)*v;
                Cube(s*.85,.35,.03,.08,.08,1.6,wood,sweep*.31+.22);
                Cube(s*.85,.18,-.72,.132,.22,.46,cream,sweep*.31+.22);
            }
            Cube(0,.51,0,1.19,.11,.38,cream);
        }else{
            Cube(0,.385,0,1.32,.316,1.94,steel);
            Cube(0,.705,.76,1.27,.365,.65,0xe96226);
            Cube(0,.739,-.787,1.31,.447,.472,0xc34121);
            Cube(0,.9,.75,.25,.03,.64,cream);
            Cube(0,.625,1.1,.54,.197,.051,steel);
            Cube(0,.506,-1.102,1.5,.103,.16,steel);
            Cube(0,.619,0,.98,.123,.712,0x733429);
            Cube(0,.914,-.514,.96,.685,.149,0x803c2a);
            Cube(0,1.057,.565,.97,.081,.082,steel);
            for(int s=-1;s<=1;s+=2){
                Cube(s*.63,.65,0,.13,.24,1.86,0xf77826);
                Cube(s*.461,.738,1.112,.26,.18,.056,unchecked((int)0xffffefaf));
                Cube(s*.481,.708,-1.05,.287,.124,.06,unchecked((int)0xffff4025));
                for(int j=-1;j<=1;j+=2){
                    double spin=Clock*18*v;
                    Cube(s*.718,.33,j*.672,.298,.56,.56,0x1a2430);
                    Cube(s*.722,.33,j*.672,.303,.533,.533,0x1a2430,.7854);
                    Cube(s*.878,.33,j*.672,.058,.297,.297,0xa1b9ae,spin);
                    Cube(s*.916,.33,j*.672,.04,.127,.127,0xffb63c,spin);
                }
            }
            Cube(.48,1.29,-.833,.052,1.06,.052,steel);
            Cube(.48,1.78,-.994,.069,.22,.344,0x16cdc0);
        }
        if(v>.1)for(int s=-1;s<=1;s+=2)for(int i=0;i<7;i++){
            double t=(Clock*1.87+i/7.0)%1,sz=.12*(1-t);
            Cube(s*(.62+t*.47),.114+.32*Math.Sin(t*3.14),-1-t*v*2.6,sz,.062,sz*2,
                boat?0xd6fff6:0xd0aa77);
        }
        wide=1;
    }
}
