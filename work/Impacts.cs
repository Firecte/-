using System;
using System.IO;
using System.Drawing;
using System.Collections.Generic;

// Host-only events survive removal of the last creature in a frame.
sealed class Impact {
    public string owner;
    public int id;
    public bool final,startled;
    public double x,y,z;
    public Impact(Peer who,Critter c){
        owner=who.id;id=c.id;final=c.health==0;x=c.x;y=c.y+.42;z=c.z;
    }
    Impact(){}
    public bool Near(Peer p){
        return (x-p.x)*(x-p.x)+(z-p.z)*(z-p.z)<22*22;
    }
    public void Write(BinaryWriter w){
        Net.WriteId(w,owner);w.Write(id);w.Write(final);w.Write(startled);w.Write(x);w.Write(y);w.Write(z);
    }
    public static Impact Read(BinaryReader r){
        var a=new Impact{owner=Net.ReadId(r),id=r.ReadInt32(),final=r.ReadBoolean(),startled=r.ReadBoolean(),
            x=r.ReadDouble(),y=r.ReadDouble(),z=r.ReadDouble()};
        if(a.startled&&a.final)throw new InvalidDataException();
        if(!(a.id>0&&Math.Abs(a.x)<1000256&&Math.Abs(a.z)<1000256&&a.y>0&&a.y<81))
            throw new InvalidDataException();
        return a;
    }
}
partial class Wilds { public Impact lastImpact; }

partial class Grove {
    class Contact {public Impact hit;public double start;public bool mine;}
    static List<Contact> impacts=new List<Contact>();
    static int flash;
    static void ReceiveImpact(Impact a,bool mine){
        if(impacts.Count>=48)impacts.RemoveAt(0);
        impacts.Add(new Contact{hit=a,start=age,mine=mine});
        if(mine)Stage.Play(5,a.final?2:1,1.02f,0);
        else Here(5,a.final?2:1,a.x,a.y,a.z,.87f);
    }
    static void UpdateImpacts(){
        for(int i=impacts.Count-1;i>=0;i--)
            if(age-impacts[i].start>.52||age<impacts[i].start)impacts.RemoveAt(i);
    }
    static void ImpactPose(ref Critter c,ref double h){
        foreach(var pulse in impacts){
            bool bolt=pulse.hit.startled;
            double t=(age-pulse.start)/(bolt?.36:.27);
            if(pulse.hit.id!=c.id||t<0||t>=1)continue;
            double hop=Math.Sin(t*Math.PI);
            h+=(bolt?.56:.19)*hop;
            flash=(int)(215*Math.Max(0,1-t*1.45));
            // Visual recoil never changes host movement or path planning.
            c=c.Copy();c.dir+=(bolt?.57:.32)*hop;
            break;
        }
    }
    static double ImpactLift(){
        for(int i=impacts.Count-1;i>=0;i--){
            double t=(age-impacts[i].start)/.135;
            if(impacts[i].mine&&t>=0&&t<1)return .048*Math.Sin(Math.PI*2*t)*(1-t);
        }
        return 0;
    }
    static void DrawImpacts(Graphics g){
        foreach(var pulse in impacts){
            var a=pulse.hit;
            double t=age-pulse.start;
            if(t<0||t>=.5)continue;
            var pos=ScreenAt(a.x,a.y,a.z);
            if(pos.d<.2||pos.x<0||pos.x>=W||pos.y<0||pos.y>=B)continue;
            if(depth[(int)pos.y*W+(int)pos.x]<pos.d-.83)continue;
            float u=(float)(pos.x*1280/W),v=(float)(pos.y*720/B);
            int alpha=(int)(255*(1-2*t));
            Color glow=Color.FromArgb(alpha,a.final?Color.Gold:Color.Ivory);
            int count=a.final?16:10;
            for(int i=0;i<count;i++){
                double q=i*2.4+.17*a.id,r=10+t*(125+i%4*65);
                float px=u+(float)(Math.Cos(q)*r),py=v+(float)(Math.Sin(q)*r+215*t*t-100*t);
                float size=(float)((1-2*t)*(5+i%3*2));
                Box(g,i%3==0?Color.FromArgb(alpha,255,143,42):glow,px,py,size,size);
            }
            if(!pulse.mine)continue;
            if(t<.23)using(var pen=new Pen(glow,4)){
                for(int x=-1;x<=1;x+=2)for(int y=-1;y<=1;y+=2){
                    float m=(float)(7+t*34);
                    g.DrawLine(pen,(float)aimU+x*m,(float)aimV+y*m,(float)aimU+x*(m+10),(float)aimV+y*(m+10));
                }
            }
            TextAt(g,a.final?"사냥 성공":"−1",u+28,v-38-(float)t*108,23,glow);
        }
    }
}

partial class Stage {
    // Synthesized one-shots share the ordinary spatial mixer and volume sliders.
    static void NatureClips(){
        var random=new Random(1636);
        for(int k=1;k<=5;k++)for(int v=0;v<4;v++){
            int len=(int)(Rate*(k<=2?.235:k==3?.28:k==4?.35:.54));
            short[] clip=new short[len];double f=0,slow=0;
            for(int j=0;j<len;j++){
                double t=j/(double)Rate,q=t*(1+.026*v),tau=2*Math.PI;
                double white=random.NextDouble()*2-1;
                f+=.21*(white-f);slow+=.034*(white-slow);
                double value;
                if(k<=2){
                    double thump=Math.Sin(tau*(72*q+6.4*(1-Math.Exp(-32*q))))*Math.Exp(-20*q);
                    value=.83*thump+1.6*f*Math.Exp(-65*q)+.17*Math.Sin(tau*850*q)*Math.Exp(-92*q);
                    if(k==2)value+=.27*Math.Sin(tau*148*q)*Math.Exp(-14*q);
                }else if(k==3){
                    value=.39*Math.Sin(tau*(66+3*v)*t)+.2*Math.Sin(tau*(132+6*v)*t)+.73*slow;
                }else if(k==4){
                    value=(1.85*slow+.42*f)*Math.Sin(Math.PI*j/len)+.13*Math.Sin(tau*(270*t+360*t*t))*Math.Exp(-15*t);
                }else{
                    double p=q% .19;
                    value=.39*Math.Sin(tau*((1250+v*80)*p+165*p*p+28*p*Math.Sin(p*40)))*Math.Pow(Math.Sin(Math.PI*p/.19),4);
                }
                value*=Math.Min(1,j/(k<=2?38.0:1180))*Math.Min(1,(len-j)/1520.0);
                clip[j]=(short)(26000*Math.Tanh(value));
            }
            bank[(75+k)*4+v]=clip;
        }
    }
}
