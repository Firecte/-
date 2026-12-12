using System;
using System.IO;
using System.Collections.Generic;
using System.Drawing;

// All seat transitions run under the same realm lock as player movement.
// Replace passenger snapshots as a unit. Other clients may be writing an older frame.
partial class Realm {
    static void WriteDriver(BinaryWriter w,string id){
        w.Write(id!=null);if(id!=null)Net.WriteId(w,id);
    }
    public static string ReadDriver(BinaryReader r){return r.ReadBoolean()?Net.ReadId(r):null;}
    static bool CanCarry(Peer p){
        return p.health>0 && p.driver==null && (p.ride==1||p.ride==2);
    }
    string Passenger(string driver){
        foreach(var p in players.Values)if(p.driver==driver)return p.id;
        return null;
    }
    void ReleaseRider(string driver){
        string id=Passenger(driver);
        if(id==null)return;
        Peer old=players[id];
        players[id]=new Peer(id,old.x,old.y,old.z){health=old.health,facing=old.facing};
    }
    static Peer Seated(Peer rider,Peer driver){
        return new Peer(rider.id,driver.x,driver.y,driver.z){
            health=rider.health,driver=driver.id,facing=driver.facing,
            ride=driver.ride,energy=driver.energy
        };
    }
    bool Boardable(Peer p,Peer car){
        if(p.id==car.id||p.health==0||p.ride!=0||p.jumping||!CanCarry(car)||
            car.energy>.08f||car.jumping||Passenger(car.id)!=null)return false;
        double dx=car.x-p.x,dz=car.z-p.z,dy=car.y-p.y;
        if(dx*dx+dz*dz>3.6*3.6||Math.Abs(dy)>1.7)return false;
        for(int i=1;i<12;i++){
            double t=i/12.0;
            if(simulation.routes.At((int)Math.Floor(p.x+t*dx),(int)(p.y+1.12+t*dy),
                                   (int)Math.Floor(p.z+t*dz))!=0)return false;
        }
        return true;
    }
    void AssignSeats(Peer p,byte action,string request,Frame frame){
        string previous=players[p.id].driver;
        Peer car;
        if(previous!=null){
            p.ride=0;
            if(action==2||p.health==0||!players.TryGetValue(previous,out car)||!CanCarry(car))
                frame.seatReply=3;
            else p.driver=previous;
        }else if(action==1){
            if(players.TryGetValue(request,out car)&&Boardable(p,car)){
                p.driver=car.id;frame.seatReply=1;
            }else frame.seatReply=2;
        }else if(action==2)frame.seatReply=3;
        if(p.driver!=null){
            car=players[p.driver];
            p.x=car.x;p.y=car.y;p.z=car.z;p.facing=car.facing;
            p.ride=car.ride;p.energy=car.energy;p.tool=0;p.jumping=false;
            p.left=p.right=p.stride=p.run=0;
        }
        frame.driver=p.driver;
        string rider=Passenger(p.id);
        if(rider!=null){
            if(CanCarry(p))players[rider]=Seated(players[rider],p);
            else ReleaseRider(p.id);
        }
    }
}

partial class Grove {
    static string passengerOf,seatRequest;
    static bool seatPending;
    static string SelfID{get{return link==null?"SOL":link.id;}}
    static Peer ByName(string id){
        foreach(var p in peers)if(p.id==id)return p;
        return null;
    }
    static string RiderID(string id){
        if(id==passengerOf)return SelfID;
        foreach(var p in peers)if(p.driver==id&&p.health>0)return p.id;
        return null;
    }
    static Peer NearbyDriver(){
        Peer nearest=null;double best=3.6*3.6;
        foreach(var p in peers){
            if(p.health==0||p.driver!=null||p.ride<1||p.ride>2||p.energy>.08||Math.Abs(p.y-Y)>1.7||RiderID(p.id)!=null)continue;
            double dx=p.x-X,dz=p.z-Z,d=dx*dx+dz*dz;
            if(d<=best){nearest=p;best=d;}
        }
        return nearest;
    }
    static void AskForSeat(){
        if(Dead||seatPending)return;
        if(link==null){Note("같은 서버에서 동료와 함께 탈 수 있습니다.");return;}
        if(passengerOf!=null){seatRequest="";seatPending=true;return;}
        if(ride!=0||!ground||waitingHunt||pending!=null||sent!=null){
            Note("바닥에 서서 동료의 차나 배에 접근하세요.");return;
        }
        var driver=NearbyDriver();
        if(driver==null){Note("빈자리가 있는 동료의 멈춘 차나 배로 다가가세요.");return;}
        seatRequest=driver.id;seatPending=true;dig=false;progress=0;
        Note(driver.id+" 동승 확인 중");
    }
    static void ApplySeats(Frame f){
        if(f.seatReply!=0)seatPending=false;
        if(f.seatReply==2)Note("동승할 수 없습니다. 거리·빈자리·정차 여부를 확인하세요.");
        if(Dead)return;
        Peer d=f.driver==null?null:ByName(f.driver);
        if(d!=null&&d.health>0&&(d.ride==1||d.ride==2)){
            if(passengerOf!=d.id){
                formerView=third;third=true;cameraDistance=-1;pitch=-.24;angle=d.facing;
                passengerOf=d.id;ClearMotion();dig=false;progress=0;
                Note(d.id+" 님과 동승했습니다.  X  내리기");
            }
            FollowSeat();
        }else if(passengerOf!=null){
            ClearTravel();ClearMotion();cameraDistance=-1;vy=vxMove=vzMove=0;
            Stream();
            // Prefer a free cell beside the vehicle, otherwise use the seat's safe centre.
            for(int side=1;side>=-1;side-=2){
                double x=X+1.85*side*Math.Cos(angle),z=Z-1.85*side*Math.Sin(angle);
                if(!Solid(x,Y,z)&&Solid(x,Y-.08,z)){X=x;Z=z;break;}
            }
            ground=Solid(X,Y-.06,Z);Note("동승을 종료했습니다.");
        }
    }
    static void FollowSeat(){
        Peer p=ByName(passengerOf);
        if(p==null)return;
        ride=p.ride;
        X=p.x;Y=p.y;Z=p.z;vy=vxMove=vzMove=stepRise=0;ground=true;
        pace=p.energy;driveSpeed=pace*(p.ride==1?14.5:11.7);
        Stream();
    }
    // Both clients draw the passenger at the same local offset from the driver's pose.
    static Peer SeatAnchor(Peer p){
        if(p.driver==null)return p;
        if(p.driver==SelfID)return Me(SelfID);
        return ByName(p.driver)??p;
    }
    static double Lateral(Peer p){
        if(p.driver!=null)return .51;
        return (p.ride==1||p.ride==2)&&RiderID(p.id)!=null?-.51:0;
    }
    static Peer RenderSelf(){
        Peer p=Me(SelfID);p.driver=passengerOf;
        if(passengerOf!=null)p.ride=ride;
        return p;
    }
    static void SeatCamera(){
        if(ride==0||ride==3)return;
        double off=passengerOf!=null?.51:RiderID(SelfID)!=null?-.51:0;
        var car=passengerOf==null?null:ByName(passengerOf);
        double heading=car==null?angle:car.facing;
        double x=eyeX+off*Math.Cos(heading),z=eyeZ-off*Math.Sin(heading);
        if(FreeCamera(x,eyeY,z)){eyeX=x;eyeZ=z;}
    }
}
