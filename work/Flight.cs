using System;
using System.Drawing;
using System.Windows.Forms;

partial class Grove {
    static double ascent,liftGoal,bankAngle,nosing;
    static bool landing;
    const double Ceiling=74;

    // Ground and water both support the floatplane. Clearance is checked over
    // the whole fuselage, and along both wings before every small motion.
    static bool PlaneClear(double x,double y,double z,double yaw){
        if(y<1||y>Ceiling||Math.Abs(x)>999996||Math.Abs(z)>999996)return false;
        double s=Math.Sin(yaw),c=Math.Cos(yaw);
        for(int i=-3;i<=3;i++)for(int j=-4;j<=4;j++){
            double u=i*.215,v=j*.39;
            int a=(int)Math.Floor(x+u*c+v*s),b=(int)Math.Floor(z-u*s+v*c);
            for(int k=(int)y;k<=y+(Math.Abs(j)<3?2.4:1.6);k++)
                if(vox[I(a,k,b)]!=0)return false;
        }
        for(int i=-8;i<=8;i++)for(int j=0;j<3;j++){
            double u=i*.345,v=j*.46-.14;
            int a=(int)Math.Floor(x+u*c+v*s),b=(int)Math.Floor(z-u*s+v*c);
            for(int k=(int)(y+.45);k<=y+1.43;k++)
                if(vox[I(a,k,b)]!=0)return false;
        }
        return true;
    }
    static bool ClearLaunchPath(double x,double z){
        if(!Solid(x,Y-.05,z))return false;
        for(double h=Y;h<=Y+10;h+=.5)
            if(!PlaneClear(x,h,z,angle))return false;
        return true;
    }
    static bool LaunchPad(){
        if(ClearLaunchPath(X,Z))return true;
        // In a forest clearing the edge of a crown may overhang one wing.
        // Unfold just behind or beside the pilot only on the same clear surface.
        for(int k=0;k<8;k++){
            double a=angle+Math.PI+k*Math.PI/4;
            for(int j=1;j<=8;j++){
                double x=X+Math.Sin(a)*j*.25,z=Z+Math.Cos(a)*j*.25;
                if(!PlaneClear(x,Y,z,angle)||!Solid(x,Y-.05,z))break;
                if(ClearLaunchPath(x,z)){X=x;Z=z;return true;}
            }
        }
        return false;
    }
    static void ToggleFlight(){
        if(Dead||seatPending)return;
        if(ride==3){
            landing=!landing;liftGoal=0;
            Note(landing?"자동 착륙 중    ·    B 취소":"착륙 취소    ·    Space 상승");
            return;
        }
        if(ride!=0){Note("먼저 V로 차나 배에서 내리세요.");return;}
        if(!ground||waitingHunt||pending!=null||sent!=null||!PlaneClear(X,Y,Z,angle)){
            Note("평평하고 넓은 곳에서 B로 비행기에 타세요.");return;
        }
        for(double h=Y+.25;h<=Y+3;h+=.25){
            if(!PlaneClear(X,h,Z,angle)){Note("머리 위에 여유 공간이 부족합니다.");return;}
        }
        if(!LaunchPad()){Note("나뭇가지가 없는 탁 트인 곳으로 이동하세요.");return;}
        formerView=third;third=true;cameraDistance=-1;pitch=-.25;
        dig=false;ClearMotion();ride=3;driveSpeed=vy=vxMove=vzMove=progress=0;
        ascent=bankAngle=nosing=stepRise=0;liftGoal=Math.Min(Ceiling,Y+10);
        ground=false;landing=false;
        Note("비행기 탑승    ·    Space 상승    Ctrl 하강    B 자동 착륙");
    }
    static double Approach(double from,double to,double step){
        return from+Math.Max(-step,Math.Min(step,to-from));
    }
    static void Fly(double dt){
        int turn=K(Keys.D)-K(Keys.A);
        int climb=K(Keys.Space)-K(Keys.ControlKey);
        int throttle=K(Keys.W)-K(Keys.S);
        if(climb!=0)liftGoal=0;
        if(climb>0)landing=false;
        double desired=landing?0:throttle>0?23:throttle<0?-5:0;
        driveSpeed=Approach(driveSpeed,desired,dt*(landing?28:throttle==0?15:19));
        double up=landing?(Math.Abs(driveSpeed)<.25?-6:0):climb*9;
        if(liftGoal>0){
            up=Math.Min(8,Math.Max(0,(liftGoal-Y)*3));
            if(Y>=liftGoal-.1)liftGoal=0;
        }
        ascent=Approach(ascent,up,dt*25);
        double yaw=angle+turn*dt*1.51;
        if(PlaneClear(X,Y,Z,yaw))angle=yaw;
        bankAngle=Mix(bankAngle,-turn*.30*Math.Min(1,Math.Abs(driveSpeed)/9),1-Math.Exp(-5*dt));
        nosing=Mix(nosing,ascent*.015,1-Math.Exp(-5*dt));
        double n=Math.Ceiling(Math.Max(1,Math.Max(Math.Abs(driveSpeed),Math.Abs(ascent))*dt/.12));
        for(int j=0;j<n;j++){
            double y=Y+ascent*dt/n;
            if(PlaneClear(X,y,Z,angle))Y=y;
            else if(ascent<0){
                double floor=Math.Floor(Y+.00001);
                if(PlaneClear(X,floor,Z,angle)&&Solid(X,floor-.05,Z)){
                    Y=floor;ClearTravel();ClearMotion();ground=true;
                    stepRise=vy=vxMove=vzMove=0;cameraDistance=-1;
                    Note("착륙 완료   ·   B로 다시 이륙하세요.");return;
                }
                if(landing)Note("착륙할 자리가 좁습니다. 평평한 곳으로 이동하세요.");
                landing=false;ascent=0;
            }else if(ascent>0){ascent=liftGoal=0;}
            double d=driveSpeed*dt/n;
            double x=X+Math.Sin(angle)*d,z=Z+Math.Cos(angle)*d;
            if(d!=0){
                if(PlaneClear(x,Y,z,angle)){X=x;Z=z;}
                else{driveSpeed=0;Note("앞에 장애물이 있습니다. Space로 높이 올라가세요.");}
            }
        }
        pace=(float)Math.Min(1,Math.Abs(driveSpeed)/23);Stream();
    }
    static void FlightHUD(Graphics g){
        TextAt(g,"비행기   "+Math.Abs(driveSpeed).ToString("0.0")+" 칸/초    고도 "+(int)Y,31,197,16,teal);
        Box(g,panel,215,646,850,42);
        TextAt(g,"W/S  전진·후진     A/D  선회     Space  상승     Ctrl  하강     B  "+(landing?"착륙 취소":"자동 착륙")+"     F5  시점",240,655,17,white);
    }

    static void PlaneModel(Peer p){
        Model(p.x,p.y,p.z,p.facing);
        double roll=p.stride,tilt=p.left;
        rollCos=Math.Cos(roll);rollSin=Math.Sin(roll);
        tiltCos=Math.Cos(tilt);tiltSin=Math.Sin(tilt);
        const int red=0xce4524,orange=0xff8426,trim=0xffeac2,navy=0x183446,sea=0x0e828a;
        Cube(0,.77,0,1.08,.68,2.62,red);
        Cube(0,.65,.26,1.15,.22,2.53,trim);
        Cube(0,.8,1.40,.96,.74,.54,orange);
        Cube(0,.765,1.73,.84,.62,.16,navy);
        Cube(0,.84,-1.58,.63,.51,1.18,orange);
        Cube(0,.98,-2,.428,.44,.85,red);
        Cube(0,1.04,-2.10,2.45,.11,.65,trim);
        Cube(0,1.46,-2.13,.18,.87,.5,red,-.19);
        Cube(0,1.72,-2.17,.204,.14,.57,trim);
        Cube(0,1.09,-.64,.92,.37,.25,navy);
        Cube(0,1.15,.77,.98,.32,.21,0x74dce2,-.24);
        Cube(0,.86,1.93,.21,.21,.33,navy);
        for(int s=-1;s<=1;s+=2){
            Cube(s*.57,.236,0,.245,.31,2.86,navy);
            Cube(s*.57,.236,1.51,.24,.25,.44,sea,.27);
            Cube(s*.57,.411,.08,.129,.36,1.12,sea);
            Cube(s*1.68,.86,.31,2.56,.19,1.14,orange);
            Cube(s*1.72,.914,.825,2.49,.174,.23,trim);
            Cube(s*2.14,.883,.316,.25,.251,1.194,red);
            Cube(s*2.77,.883,.316,.39,.251,1.194,red);
            Cube(s*2.96,.982,.24,.095,.29,.74,navy);
            Cube(s*2.977,1.133,.33,.109,.081,.18,s<0?unchecked((int)0xffff734c):unchecked((int)0xff59ffb6));
            Cube(s*.505,.85,1.50,.15,.21,.26,unchecked((int)0xffffdb76));
            // Vertical fans mounted on the wings drive takeoff and hovering.
            Cube(s*1.34,1.01,.23,.39,.33,1.12,sea);
            Cube(s*1.34,1.24,.23,.17,.23,.17,navy);
            double spin=Clock*23*s;
            for(int k=0;k<3;k++){
                double a=spin+2*Math.PI*k/3;
                for(int j=1;j<=5;j++)
                    Cube(s*1.34+Math.Cos(a)*j*.117,1.345,.23+Math.Sin(a)*j*.117,.137,.046,.137,j==5?trim:navy);
            }
        }
        for(int k=0;k<3;k++)for(int j=1;j<=5;j++){
            double a=Clock*28+k*2*Math.PI/3;
            Cube(Math.Sin(a)*j*.125,.86+Math.Cos(a)*j*.125,1.95,.146,.146,.075,j==5?trim:navy);
        }
        Cube(0,.86,2.01,.26,.26,.17,red);
    }
}
partial class Stage {
    static void FlightClips(){
        Random r=new Random(161);
        for(int j=0;j<4;j++){
            short[] pcm=new short[(int)(Rate*.29)];double air=0;
            for(int i=0;i<pcm.Length;i++){
                air+=(r.NextDouble()*2-1-air)*.048;
                double t=i/(double)Rate,p=t*(88+j)*Math.PI*2;
                double shape=Math.Min(1,Math.Min(t/.047,(.29-t)/.047));
                double v=.22*Math.Sin(p)+.09*Math.Sin(p*2.015)+.69*air;
                pcm[i]=(short)(v*(.86+.14*Math.Sin(2*Math.PI*22*t))*shape*21500);
            }
            bank[(75+6)*4+j]=pcm;
        }
    }
}
