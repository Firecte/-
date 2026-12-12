using System;
using System.IO;

partial class Grove {
    static Wilds EscapeField(Peer hunter,int roll) {
        var world=new Wilds();
        world.UseReactionSeed(roll);
        // A level field isolates the movement rules from terrain generation.
        for(int x=-16;x<=16;x++)for(int z=-12;z<=22;z++){
            world.Change(Key(x,24,z),6);
            for(int y=25;y<=28;y++)world.Change(Key(x,y,z),0);
        }
        world.Tick(0,new[]{hunter});
        return world;
    }

    static void EscapeTests(){
        var hunter=new Peer("SOL",.5,25,.5);
        var normal=EscapeField(hunter,0);
        var rabbit=normal.Near(hunter).Find(c=>c.kind==1);
        var first=normal.Hunt(hunter,rabbit.id,0);
        Check(first.remaining==1&&!normal.lastImpact.startled&&
              normal.Near(hunter).Find(c=>c.id==rabbit.id).escapeStart<0,
              "ordinary hit still available");

        var field=EscapeField(hunter,1);
        var struck=field.Hunt(hunter,rabbit.id,0);
        Check(struck.Hit&&!struck.Killed&&field.lastImpact.startled,"nonfatal hit can trigger escape");
        field.Tick(.11,new[]{hunter});
        var moving=field.Near(hunter).Find(c=>c.id==rabbit.id);
        using(var data=new MemoryStream()){
            using(var w=new BinaryWriter(data,System.Text.Encoding.UTF8,true)){
                moving.Write(w);field.lastImpact.Write(w);
            }
            data.Position=0;
            using(var r=new BinaryReader(data)){
                Critter copy=Critter.Read(r);
                Impact pulse=Impact.Read(r);
                Check(pulse.startled&&copy.id==pulse.id&&copy.escapeStart==0&&copy.moving&&
                      copy.x==moving.x&&copy.z==moving.z&&data.Position==data.Length,
                      "escape motion and reaction shared in host snapshot");
            }
        }
        for(int i=2;i<=22;i++)field.Tick(i*.11,new[]{hunter});
        var far=field.Near(hunter).Find(c=>c.id==rabbit.id);
        double dx=far.x-rabbit.x,dz=far.z-rabbit.z;
        Check(dx*dx+dz*dz>100&&dz>7&&far.escapeStart<0&&far.health==1,
              "escape covers ground away from attacker then settles");
        Check(!field.Hunt(hunter,rabbit.id,3).Hit,"distant quarry cannot be hit");
        var follow=new Peer("SOL",far.x,far.y,far.z-1.5);
        Check(field.Hunt(follow,rabbit.id,3).Killed&&!field.lastImpact.startled&&
              !field.Hunt(follow,rabbit.id,4).Hit,"successful pursuit gives one final hit");

        // Edits made after takeoff invalidate the planned course.
        foreach(bool water in new[]{true,false}){
            var trapped=EscapeField(hunter,1);
            trapped.Hunt(hunter,rabbit.id,0);
            for(int x=-16;x<=16;x++){
                if(water)trapped.Change(Key(x,24,6),11);
                else for(int y=25;y<=27;y++)trapped.Change(Key(x,y,6),2);
            }
            bool avoided=true;
            for(int j=1;j<=26;j++){
                trapped.Tick(j*.10,new[]{hunter});
                var fleeing=trapped.Near(hunter).Find(c=>c.id==rabbit.id);
                avoided&=fleeing.z<6&&fleeing.health==1;
            }
            Check(avoided,water?"avoid water during escape":"avoid new solid wall during escape");
        }

        var den=EscapeField(hunter,1);
        var fox=den.Near(hunter).Find(c=>c.kind==2);
        var tracker=new Peer("SOL",fox.x,fox.y,fox.z-1.8);
        var wound=den.Hunt(tracker,fox.id,0);
        for(int i=1;i<=22;i++)den.Tick(i*.11,new[]{tracker});
        var escaped=den.Near(tracker).Find(c=>c.id==fox.id);
        Check(wound.remaining==2&&den.lastImpact.startled&&escaped.z-fox.z>9,
              "fox escape preserves remaining health");
    }
}
