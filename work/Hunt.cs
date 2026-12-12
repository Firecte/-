using System;
using System.Collections.Generic;
using System.IO;

// A miss, a wound and a kill must stay distinct even after the animal leaves the snapshot.
struct Strike {
    public readonly byte kind, remaining;
    public bool Hit { get { return kind != 0; } }
    public bool Killed { get { return Hit && remaining == 0; } }

    public Strike(int species, int health) {
        if (species < 0 || species > 4 || species == 3 || health < 0 ||
            (species == 0 ? health != 0 : health >= Critter.MaxHealth(species)))
            throw new InvalidDataException();
        kind = (byte)species;
        remaining = (byte)health;
    }

    public void Write(BinaryWriter w) { w.Write(kind); w.Write(remaining); }
    public static Strike Read(BinaryReader r) { return new Strike(r.ReadByte(), r.ReadByte()); }
}

partial class Wilds {
    class Rest { public int kind; public double x, z, until; }
    readonly List<Rest> resting = new List<Rest>();
    Random reactions=new Random(Guid.NewGuid().GetHashCode());
    #if TEST
    public void UseReactionSeed(int seed){reactions=new Random(seed);}
    #endif

    // Score a fan of routes. Prefer getting clear over running straight into a wall.
    // The host chooses the course once and rechecks each step against new world edits.
    int DryStep(int x,int y,int z,int dx,int dz){
        int h=routes.Step(x,y,z,dx,dz);
        return h>0&&routes.At(x+dx,h-1,z+dz)!=11?h:-1;
    }
    int Passage(double x,int y,double z,double nextX,double nextZ){
        int ix=(int)Math.Floor(x), iz=(int)Math.Floor(z);
        int dx=(int)Math.Floor(nextX)-ix,dz=(int)Math.Floor(nextZ)-iz;
        if(dx!=0&&dz!=0&&(DryStep(ix,y,iz,dx,0)<0||DryStep(ix,y,iz,0,dz)<0))return -1;
        return DryStep(ix,y,iz,dx,dz);
    }
    bool PickCourse(Critter c,double away){
        double best=.42;
        bool found=false;
        for(int a=0;a<=12;a++){
            double turn=((a+1)/2)*(a%2==0?-.25:.25);
            double dir=away+turn;
            double dx=Math.Sin(dir)*.25,dz=Math.Cos(dir)*.25;
            double x=c.x,z=c.z;
            int y=c.floor;
            for(int j=0;j<56;j++){
                int next=Passage(x,y,z,x+dx,z+dz);
                if(next<0)break;
                x+=dx;z+=dz;y=next;
            }
            double score=Sq(x-c.x,z-c.z)*(.28+.72*Math.Cos(turn));
            if(score>best){best=score;c.escapeHeading=Math.IEEERemainder(dir,Math.PI*2);found=true;}
            if(best>195)break;
        }
        return found;
    }
    void Escape(Critter c,double time,double dt){
        c.moving=false;
        double t=time-c.escapeStart;
        if(t>=Critter.EscapeSeconds||t<0){c.escapeStart=-1;return;}
        double acceleration=Math.Max(0,Math.Min(1,(t-.09)/.23));
        double braking=Math.Min(1,(Critter.EscapeSeconds-t)/.44);
        double length=(c.kind==1?6.85:6.4)*acceleration*braking*dt;
        if(length<=0)return;
        int pieces=(int)Math.Ceiling(length/.16);
        for(int j=0;j<pieces;j++){
            double x=c.x+Math.Sin(c.escapeHeading)*length/pieces;
            double z=c.z+Math.Cos(c.escapeHeading)*length/pieces;
            int h=Passage(c.x,c.floor,c.z,x,z);
            if(h<0){
                if(!PickCourse(c,c.escapeHeading))c.escapeStart=-1;
                break;
            }
            c.floor=h;c.x=x;c.z=z;c.dir=c.escapeHeading;c.moving=true;
            c.homeX=x;c.homeZ=z;
        }
    }

    bool IsResting(Peer p, int kind, double t) {
        for (int i = resting.Count - 1; i >= 0; i--) {
            Rest a = resting[i];
            if (t >= a.until) { resting.RemoveAt(i); continue; }
            if (a.kind == kind && Sq(a.x - p.x, a.z - p.z) < 23 * 23) return true;
        }
        return false;
    }

    public Strike Hunt(Peer who, int id, double now) {
        if (who.health == 0 || who.ride != 0) return new Strike();
        for (int i = 0; i < all.Count; i++) {
            Critter c = all[i];
            if (c.id != id || Critter.MaxHealth(c.kind)==0) continue;
            double x = c.x - who.x, z = c.z - who.z, y = c.y + .45 - who.y - 1.55;
            double d = Math.Sqrt(x * x + z * z);
            if (d * d + y * y > 5.1 * 5.1 || x * Math.Sin(who.facing) + z * Math.Cos(who.facing) < d * .85)
                return new Strike();
            for (int j = 1; j < 24; j++) {
                double t = j / 24.0;
                if (routes.At((int)Math.Floor(who.x + x * t), (int)Math.Floor(who.y + 1.55 + y * t),
                              (int)Math.Floor(who.z + z * t)) != 0) return new Strike();
            }
            bool startled=false;
            if (--c.health == 0) {
                all.RemoveAt(i);
                resting.Add(new Rest { x = c.x, z = c.z, kind = c.kind, until = now + 26 });
            } else if(c.escapeStart<0 && reactions.NextDouble()<.45) {
                double away=(d>.01?Math.Atan2(x,z):who.facing)+(reactions.NextDouble()-.5)*.62;
                if(PickCourse(c,away)){c.escapeStart=now;startled=true;}
            }
            lastImpact = new Impact(who,c){startled=startled};
            return new Strike(c.kind, c.health);
        }
        return new Strike();
    }
}

partial class Grove {
    static int requestedHunt;
    static bool waitingHunt;
    static double huntAt, swing;
    const double SwingDuration = .28;

    static string Species(int kind) { return kind == 1 ? "토끼" : kind == 2 ? "여우" : "들메추라기"; }

    static Critter Quarry() {
        int u = (int)Math.Round(aimU * W / 1280), v = (int)Math.Round(aimV * B / 720);
        if (u < 0 || u >= W || v < 0 || v >= B) return null;
        int id = actorPixels[v * W + u];
        if (id == 0) return null;
        foreach (var c in fauna) if (c.id == id && Critter.MaxHealth(c.kind)>0) {
            double dx = c.x - X, dz = c.z - Z, dy = c.y + .46 - Y - 1.55;
            if (dx * dx + dz * dz + dy * dy <= 22.09) return c;
        }
        return null;
    }

    static void HuntResult(Strike strike) {
        waitingHunt = false;
        if (!strike.Hit) {
            Note("다시 조준하고 잠시 뒤 공격하세요.");
        } else if (!strike.Killed) {
            Note(Species(strike.kind) + " 적중   ·   남은 체력 " + strike.remaining + " / " +
                 Critter.MaxHealth(strike.kind));
        } else {
            Loot(strike.kind);
        }
    }

    static void HuntNow() {
        if (Dead || ride!=0 || waitingHunt || age < huntAt) return;
        Critter target = Quarry();
        if (target == null) { Note("가까이 있는 사냥할 동물을 조준하세요."); return; }
        huntAt = age + .7;
        swing = SwingDuration;
        progress = settle = 0;
        leftReach = rightReach = 0;
        Emit(3, 0, .95f, .28f);
        if (link == null) {
            Strike strike = localWild.Hunt(Me("SOL"), target.id, age);
            if(strike.Hit)ReceiveImpact(localWild.lastImpact,true);
            HuntResult(strike);
            if (strike.Killed) { fauna.Remove(target); Save(); }
            else if (strike.Hit) target.health = strike.remaining;
        } else {
            requestedHunt = target.id;
            waitingHunt = true;
        }
    }
}
