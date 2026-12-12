using System;

partial class Wilds {
    // The host steers a songbird along a figure eight over its nesting ground.
    void Flight(Critter c, double time, double dt) {
        double a=time*.59+c.id*2.1;
        double x=c.homeX+4.3*Math.Sin(a), z=c.homeZ+2.2*Math.Sin(2*a);
        double dx=x-c.x,dz=z-c.z;
        double f=Math.Min(1,dt*5/Math.Max(.001,Math.Sqrt(dx*dx+dz*dz)));
        c.dir=Math.Atan2(dx,dz);
        double nextX=c.x+dx*f,nextZ=c.z+dz*f;
        int ix=(int)Math.Floor(nextX),iz=(int)Math.Floor(nextZ);
        double top=c.floor+2.8+.85*Math.Sin(1.8*a);
        for(int i=Math.Min(76,(int)c.y+5);i>=Math.Max(1,(int)c.y-3);i--){
            if(routes.At(ix,i,iz)!=0){top=Math.Max(top,i+1.8);break;}
        }
        c.y=Gently(c.y,Math.Min(77,top),dt*5.2);
        if(routes.At(ix,(int)c.y,iz)==0&&routes.At(ix,(int)c.y+1,iz)==0){
            c.x=nextX;c.z=nextZ;
        }
        c.moving=true;
    }
    static double Gently(double value,double target,double limit){
        return value+Math.Max(-limit,Math.Min(limit,target-value));
    }
}

partial class Grove {
    static void Bird(Critter c,double h,double t){
        bool blue=c.kind==5;
        int back=blue?0x197bb8:0x965027, wing=blue?0x30c8dd:0xe69338;
        double flap=blue?Math.Sin(t*16):0;
        double step=c.moving?Math.Sin(t*14):0;
        Model(c.x,h+(blue?.045*flap:Math.Abs(step)*.053),c.z,c.dir);
        Cube(0,.31,0,.42,.356,.57,back);
        Cube(0,.254,.097,.392,.224,.453,0xffebbb);
        Cube(0,.513,.192,.354,.32,.324,wing);
        Cube(0,.457,.406,.143,.095,.151,0xffb535);
        Cube(0,.37,-.39,.24,.092,blue?.43:.24,back,-.29);
        if(!blue){
            Cube(0,.72,.19,.065,.154,.076,0x391926,.38);
            Cube(0,.79,.12,.103,.082,.115,0x391926);
        }
        for(int side=-1;side<=1;side+=2){
            Cube(side*.117,.547,.359,.059,.07,.04,0x182033);
            Cube(side*.154,.601,.302,.061,.043,.123,0xfff2ce);
            if(!blue){
                Cube(side*.211,.348,-.077,.079,.194,.387,wing,-.27);
                Cube(side*.213,.337,-.135,.086,.052,.138,0xffe8be);
                Cube(side*.117,.104,step*side*.062,.059,.18,.057,0xed962d,step*side*.6);
                Cube(side*.117,.038,.052+step*side*.078,.076,.052,.165,0xfcb741);
            }else{
                for(int j=0;j<5;j++){
                    double y=.39+(.061+j*.092)*flap;
                    Cube(side*(.234+j*.092),y,-.042-j*.043,.118,.105,.422-j*.052,
                        j==4?0xfff4df:j<2?wing:0x24539c);
                }
            }
        }
    }

    static void CookBird(bool eat,bool quick){
        if(!eat){
            if(!warm)hint="모닥불 가까이에서 구울 수 있습니다.";
            else if(quail==0)hint="메추라기 고기가 없습니다.";
            else{
                quail--;skewers++;hint="메추라기 꼬치 +1";Stage.Play(5,0,.7f,0);
                if(quick){CookBird(true,false);return;}
            }
        }else if(skewers==0)hint="먼저 꼬치를 구워주세요.";
        else if(life>=100&&heat>=100)hint="이미 건강합니다. 꼬치를 보관합니다.";
        else{
            skewers--;life=Math.Min(100,life+25);heat=Math.Min(100,heat+20);
            hint="메추라기 꼬치  ·  생명 +25   체온 +20";Stage.Play(2,7,.6f,0);
        }
        Note(hint);Save();
    }
}
