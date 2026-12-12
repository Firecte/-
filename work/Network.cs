using System;
using System.Text;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Security.Cryptography;
using System.Collections.Generic;
using System.Diagnostics;
using System.Threading.Tasks;
using System.Text.RegularExpressions;
using System.Windows.Forms;
using System.Drawing;

class Net {
 public const int Protocol=0x45474D38; // 1.6.1 seat binding, shared flight and fleeing wildlife.
 public static string root=Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData),"EmberGroveMP");
 public static string[] titles={"솔바람 숲","서리 호수","노을 능선"};
 public static int port=31431;
 public static string Id(string v){
 string s=v.Trim().Normalize().ToUpperInvariant();
 if(!Regex.IsMatch(s,@"\A[가-힣A-Z0-9_]{2,12}\z"))throw new IOException("아이디는 한글, 영문, 숫자, _ 로 2~12자입니다.");
 return s;
 }
 public static bool Private(IPAddress ip){
 byte[] p=ip.GetAddressBytes();
 return p.Length==4&&(p[0]==127||p[0]==10||p[0]==172&&p[1]>=16&&p[1]<=31||p[0]==192&&p[1]==168);
 }
 public static byte[] Bytes(BinaryReader r,int n){
 if(n<0||n>2048)throw new InvalidDataException();
 byte[] v=r.ReadBytes(n);if(v.Length!=n)throw new EndOfStreamException();return v;
 }
 public static void WriteId(BinaryWriter w,string id){byte[] v=Encoding.UTF8.GetBytes(id);w.Write((byte)v.Length);w.Write(v);}
 public static string ReadId(BinaryReader r){return Id(Encoding.UTF8.GetString(Bytes(r,r.ReadByte())));}
 public static RSACryptoServiceProvider RSA(){
 var c=new CspParameters(24);c.Flags=CspProviderFlags.CreateEphemeralKey;
 return new RSACryptoServiceProvider(2048,c);
 }
 public static string Hex(byte[] p){using(var h=SHA256.Create())return BitConverter.ToString(h.ComputeHash(p)).Replace("-","");}
 public static string Slug(string id){return Hex(Encoding.UTF8.GetBytes(id));}
 public static byte[] Identity(string id){
 string dir=Path.Combine(root,"Keys");Directory.CreateDirectory(dir);
 string f=Path.Combine(dir,Slug(id)+".key");
 if(!File.Exists(f)){
 using(var rsa=RSA()){
 byte[] b=ProtectedData.Protect(rsa.ExportCspBlob(true),null,DataProtectionScope.CurrentUser);
 using(var stream=new FileStream(f,FileMode.CreateNew,FileAccess.Write))stream.Write(b,0,b.Length);
 }}
 return ProtectedData.Unprotect(File.ReadAllBytes(f),null,DataProtectionScope.CurrentUser);
 }
}
class Peer {
 public string id;
 public byte health=100,ride;
 public string driver; // Set by the realm, never accepted as a client claim.
 public float run,energy,shownRun;public bool jumping;public byte tool;public double x,y,z,tx,ty,tz,heading;public float left,right,stride,facing,shownLeft,shownRight,shownStride;
 public Peer(string name,double a,double b,double c){
 if(!(Math.Abs(a)<=1000000&&Math.Abs(c)<=1000000&&b>=0&&b<=78.25))throw new InvalidDataException();
 id=name;x=a;y=b;z=c;
 }
 public void Write(BinaryWriter w){w.Write(x);w.Write(y);w.Write(z);w.Write(left);w.Write(right);w.Write(stride);w.Write(facing);w.Write(tool);w.Write((byte)(run*255));w.Write((byte)(energy*255));w.Write(jumping);w.Write(health);w.Write(ride);}
 public static Peer Read(BinaryReader r,string id){var p=new Peer(id,r.ReadDouble(),r.ReadDouble(),r.ReadDouble());
 p.left=r.ReadSingle();p.right=r.ReadSingle();p.stride=r.ReadSingle();p.facing=r.ReadSingle();p.tool=r.ReadByte();p.run=r.ReadByte()/255f;p.energy=r.ReadByte()/255f;p.jumping=r.ReadBoolean();p.health=r.ReadByte();p.ride=r.ReadByte();if(p.ride>3||p.tool>2||p.health>100)throw new InvalidDataException();
 if(!(Math.Abs(p.left)<=1.01&&Math.Abs(p.right)<=1.01&&Math.Abs(p.stride)<=1.01&&Math.Abs(p.facing)<3.15))throw new InvalidDataException();
 return p;}
}
class Block {
 public int x,y,z;public byte m,old;
 public Block(int a,int b,int c,byte d,byte prev){x=a;y=b;z=c;m=d;old=prev;
 if(!ValidEdit(a,b,c,m)||old>14&&old!=16||old==8)throw new InvalidDataException();}
 public static bool ValidEdit(int x,int y,int z,byte material){
 return x>=-1000006&&x<=1000006&&z>=-1000006&&z<=1000006&&y>=1&&y<=79&&(material<=5||material==16);
 }
 public long Key{get{return ((long)(x+2000000)<<32)|((long)(z+2000000)<<8)|(byte)y;}}
 public void Write(BinaryWriter w){w.Write(x);w.Write((byte)y);w.Write(z);w.Write(m);w.Write(old);}
 public static Block Read(BinaryReader r){return new Block(r.ReadInt32(),r.ReadByte(),r.ReadInt32(),r.ReadByte(),r.ReadByte());}
}
class Frame {
 public string driver;
 public byte seatReply;
 public List<Impact> impacts=new List<Impact>();
 public List<Critter> wild=new List<Critter>();public double time;public byte status;public Strike strike;public List<Cue> cues=new List<Cue>();
 public List<Peer> peers=new List<Peer>();public List<Block> changes=new List<Block>();
}
class Hub {
 public string dir;
 public byte[] uid;FileStream exclusive;
 public HashSet<string> online=new HashSet<string>();
 public Realm[] worlds=new Realm[3];
 public Hub(IPAddress addr){
 dir=Path.Combine(Net.root,"Host");Directory.CreateDirectory(dir);
 string file=Path.Combine(dir,"cluster.bin");
 if(!File.Exists(file))File.WriteAllBytes(file,Guid.NewGuid().ToByteArray());
 uid=File.ReadAllBytes(file);if(uid.Length!=16)throw new InvalidDataException();
 try{exclusive=new FileStream(Path.Combine(dir,"running.lock"),FileMode.OpenOrCreate,FileAccess.ReadWrite,FileShare.None);for(int i=0;i<3;i++)worlds[i]=new Realm(this,i,addr);}catch{Stop();throw;}
 }
 public void Stop(){foreach(var w in worlds)if(w!=null)w.Stop();if(exclusive!=null)exclusive.Dispose();}
 public byte Login(string id,byte[] key){
 lock(online){
 string f=Path.Combine(dir,Net.Slug(id)+".id");
 if(File.Exists(f)){if(File.ReadAllText(f)!=Net.Hex(key))return 1;}
 else File.WriteAllText(f,Net.Hex(key));
 if(!online.Add(id))return 2;return 0;
 }}
}
partial class Realm {
 Wilds simulation;Hub hub;TcpListener socket;string file;
 Dictionary<string,Queue<Impact>> impacts=new Dictionary<string,Queue<Impact>>();
 Dictionary<string,Queue<Cue>> sounds=new Dictionary<string,Queue<Cue>>();
 Dictionary<string,Peer> players=new Dictionary<string,Peer>();
 Dictionary<long,Block> latest=new Dictionary<long,Block>();
 List<Block> log=new List<Block>();
 Stopwatch watch=Stopwatch.StartNew();
 public int Count{get{lock(players)return players.Count;}}
 int connections;
 public Realm(Hub h,int i,IPAddress addr){
 simulation=new Wilds(4589+i*1417);
 #if TEST
 simulation.UseReactionSeed(0);
 #endif
 hub=h;file=Path.Combine(h.dir,"realm"+i+".bin");
 if(File.Exists(file))using(var r=new BinaryReader(File.OpenRead(file))){
 while(r.BaseStream.Position+11<=r.BaseStream.Length){Block b=Block.Read(r);latest[b.Key]=b;}
 if(r.BaseStream.Position!=r.BaseStream.Length)throw new IOException("월드 기록이 손상됐습니다.");
 }
 log.AddRange(latest.Values);foreach(var b in latest.Values)simulation.Change(b.Key,b.m);
 socket=new TcpListener(addr,Net.port+i);
 #if TEST
 // Mono on Unix keeps closed loopback connections in TIME_WAIT between test hosts.
 if(Environment.OSVersion.Platform==PlatformID.Unix&&IPAddress.IsLoopback(addr))
     socket.Server.SetSocketOption(SocketOptionLevel.Socket,SocketOptionName.ReuseAddress,true);
 else
 #endif
     socket.ExclusiveAddressUse=true;
 socket.Start(20);
 Task.Run((Action)Listen);
 }
 public void Stop(){socket.Stop();}
 void Listen(){
 try{for(;;){TcpClient c=socket.AcceptTcpClient();
 if(System.Threading.Interlocked.Increment(ref connections)>24){System.Threading.Interlocked.Decrement(ref connections);c.Close();continue;}
 Task.Run(()=>Serve(c));}}catch(SocketException){}catch(ObjectDisposedException){}catch(InvalidOperationException){}
 }
 void Serve(TcpClient client){
 string joined=null;
 try{using(client){
 client.NoDelay=true;client.ReceiveTimeout=12000;client.SendTimeout=6000;
 var stream=client.GetStream();var r=new BinaryReader(stream);var w=new BinaryWriter(stream);
 if(r.ReadInt32()!=Net.Protocol)return;
 string id=Net.ReadId(r);byte[] pub=Net.Bytes(r,r.ReadUInt16());
 byte[] challenge=new byte[32];using(var rng=RandomNumberGenerator.Create())rng.GetBytes(challenge);
 w.Write(challenge);byte[] sig=Net.Bytes(r,256);
 using(var rsa=Net.RSA()){
 if(pub.Length!=276||pub[0]!=6)return;
 rsa.ImportCspBlob(pub);if(!rsa.VerifyData(challenge,"SHA256",sig))return;
 }
 byte code=hub.Login(id,pub);if(code!=0){w.Write(code);return;}
 joined=id;
 lock(players){
 if(players.Count>=16){w.Write((byte)3);return;}
 int slot=0;double[] sx={.5,-.55,1.8,-1.7},sz={.5,4.7,-1.8,-3.2};
 while(slot<16){
 double a=sx[slot%4],b=sz[(slot%4+slot/4)%4];
 bool free=true;foreach(Peer p in players.Values)if(p.health>0&&Math.Abs(p.x-a)<1&&Math.Abs(p.z-b)<1)free=false;
 if(free)break;slot++;
 }
 impacts[id]=new Queue<Impact>();sounds[id]=new Queue<Cue>();players[id]=new Peer(id,sx[slot%4],25,sz[(slot%4+slot/4)%4]);
 w.Write((byte)0);w.Write(hub.uid);players[id].Write(w);
 }
 int cursor=-1;double nextHunt=0;
 for(;;){
 Peer p=Peer.Read(r,id);int quarry=r.ReadInt32();
 byte action=r.ReadByte();if(action>2)throw new InvalidDataException();
 string board=action==1?Net.ReadId(r):null;
 Block b=r.ReadBoolean()?Block.Read(r):null;
 Frame frame=new Frame();
 int cueCount=r.ReadByte();if(cueCount>8)throw new InvalidDataException();
 var fresh=new List<Cue>();while(cueCount-->0){Cue sound=Cue.Read(r);sound.actor=id;fresh.Add(sound);}
 lock(players){
 AssignSeats(p,action,board,frame);
 players[id]=p;
 foreach(Peer other in players.Values){
 if(p.health==0||p.driver!=null||other.id==id||Math.Abs(other.x-p.x)>22||Math.Abs(other.z-p.z)>22)continue;
 Queue<Cue> q=sounds[other.id];
 foreach(var sound in fresh){if(q.Count>=48)q.Dequeue();q.Enqueue(sound);}
 }
 frame.cues.AddRange(sounds[id]);sounds[id].Clear();
 if(b!=null&&cursor>=0){
 bool valid=p.ride==0&&p.driver==null&&action==0&&p.health>0&&b.old!=11&&Math.Abs(p.x-b.x-.5)<7&&Math.Abs(p.y-b.y)<8&&Math.Abs(p.z-b.z-.5)<7&&((b.m==0)!=(b.old==0));
 // Routes includes the generated terrain and every accepted edit, including air.
 if(valid&&simulation.routes.At(b.x,b.y,b.z)!=b.old)valid=false;
 if(b.m!=0)foreach(var q in players.Values)if(q.health>0&&Math.Abs(q.x-b.x-.5)<.78&&Math.Abs(q.z-b.z-.5)<.78&&q.y<b.y+1&&q.y+1.74>=b.y)valid=false;
 if(valid&&latest.Count<250000){
 using(var outp=new BinaryWriter(new FileStream(file,FileMode.Append,FileAccess.Write,FileShare.Read)))b.Write(outp);
 latest[b.Key]=b;simulation.Change(b.Key,b.m);log.Add(b);frame.status=1;
 }else frame.status=2;
 }
 frame.time=watch.Elapsed.TotalSeconds;simulation.Tick(frame.time,players.Values);
 if(quarry>0&&p.driver==null&&action==0&&p.ride==0&&frame.time>=nextHunt){
 frame.strike=simulation.Hunt(p,quarry,frame.time);
 // Leave a small margin for jitter between the client's 0.7-second swings.
 if(frame.strike.Hit){
 nextHunt=frame.time+.6;
 var impact=simulation.lastImpact;
 foreach(Peer listener in players.Values)if(impact.Near(listener)){
 var events=impacts[listener.id];if(events.Count>=32)events.Dequeue();events.Enqueue(impact);
 }
 }
 }
 frame.impacts.AddRange(impacts[id]);impacts[id].Clear();
 frame.wild=simulation.Near(p);
 foreach(var q in players.Values)if(q.id!=id)frame.peers.Add(q);
 if(cursor<0)frame.changes.AddRange(latest.Values);
 else if(log.Count>cursor)frame.changes.AddRange(log.GetRange(cursor,log.Count-cursor));
 cursor=log.Count;
 }
 using(var ms=new MemoryStream()){
 var t=new BinaryWriter(ms);t.Write(frame.time);t.Write(frame.seatReply);WriteDriver(t,frame.driver);t.Write(frame.status);frame.strike.Write(t);t.Write((byte)frame.impacts.Count);foreach(var fx in frame.impacts)fx.Write(t);t.Write((byte)frame.wild.Count);foreach(var beast in frame.wild)beast.Write(t);t.Write((byte)frame.peers.Count);
 foreach(Peer q in frame.peers){Net.WriteId(t,q.id);q.Write(t);WriteDriver(t,q.driver);}
 t.Write((byte)frame.cues.Count);foreach(Cue cue in frame.cues){Net.WriteId(t,cue.actor);cue.Write(t);}
 t.Write(frame.changes.Count);foreach(Block v in frame.changes)v.Write(t);
 ms.WriteTo(stream);}
 System.Threading.Thread.Sleep(20);
 }
 }}catch(Exception ex){Debug.WriteLine(ex.Message);}
 finally{if(joined!=null){lock(players){ReleaseRider(joined);players.Remove(joined);sounds.Remove(joined);impacts.Remove(joined);}lock(hub.online)hub.online.Remove(joined);}System.Threading.Interlocked.Decrement(ref connections);}
 }
}
class Link : IDisposable {
 TcpClient socket=new TcpClient();BinaryReader r;BinaryWriter w;
 public string id,cluster;public int realm;public Peer spawn;
 public Link(IPAddress ip,int room,string name,byte[] key){
 id=Net.Id(name);realm=room;
 try{
 if(!Net.Private(ip)||room<0||room>2)throw new IOException("사설 IPv4 주소를 입력하세요.");
 var op=socket.BeginConnect(ip,Net.port+room,null,null);
 if(!op.AsyncWaitHandle.WaitOne(5000))throw new IOException("연결 시간 초과. 서버 주소를 확인해 주세요.");
 socket.EndConnect(op);socket.NoDelay=true;socket.ReceiveTimeout=9000;socket.SendTimeout=4000;
 var s=socket.GetStream();r=new BinaryReader(s);w=new BinaryWriter(s);
 using(var rsa=Net.RSA()){
 rsa.ImportCspBlob(key);byte[] pub=rsa.ExportCspBlob(false);
 w.Write(Net.Protocol);Net.WriteId(w,id);w.Write((ushort)pub.Length);w.Write(pub);
 try{w.Write(rsa.SignData(Net.Bytes(r,32),"SHA256"));}catch(EndOfStreamException){throw new IOException("호스트와 참가자 모두 1.6.1 버전인지 확인하세요.");}}
 byte status=r.ReadByte();
 if(status!=0)throw new IOException(status==1?"다른 사용자가 등록한 아이디입니다.":status==2?"이미 접속 중인 아이디입니다.":"서버 인원이 가득 찼습니다.");
 cluster=new Guid(Net.Bytes(r,16)).ToString("N");spawn=Peer.Read(r,id);
 }catch{socket.Close();throw;}
 }
 public Frame Poll(Peer p,Block change,Cue[] events=null,int quarry=0,string board=null){
 using(var ms=new MemoryStream()){
 var t=new BinaryWriter(ms);p.Write(t);t.Write(quarry);t.Write((byte)(board==null?0:board.Length==0?2:1));if(!string.IsNullOrEmpty(board))Net.WriteId(t,board);t.Write(change!=null);if(change!=null)change.Write(t);t.Write((byte)(events==null?0:events.Length));if(events!=null)foreach(Cue cue in events)cue.Write(t);ms.WriteTo(w.BaseStream);}
 Frame f=new Frame();f.time=r.ReadDouble();f.seatReply=r.ReadByte();if(f.seatReply>3)throw new InvalidDataException();f.driver=Realm.ReadDriver(r);f.status=r.ReadByte();f.strike=Strike.Read(r);if(f.status>2||(quarry==0&&f.strike.Hit))throw new InvalidDataException();
 if(!(f.time>=0&&f.time<1e10))throw new InvalidDataException();
 int eventsCount=r.ReadByte();if(eventsCount>32)throw new InvalidDataException();while(eventsCount-->0)f.impacts.Add(Impact.Read(r));
 int n=r.ReadByte();if(n>96)throw new InvalidDataException();while(n-->0)f.wild.Add(Critter.Read(r));
 n=r.ReadByte();if(n>16)throw new InvalidDataException();
 while(n-->0){Peer q=Peer.Read(r,Net.ReadId(r));q.driver=Realm.ReadDriver(r);f.peers.Add(q);}
 n=r.ReadByte();if(n>48)throw new InvalidDataException();while(n-->0){string name=Net.ReadId(r);Cue cue=Cue.Read(r);cue.actor=name;f.cues.Add(cue);}
 n=r.ReadInt32();if(n<0||n>250000)throw new InvalidDataException();
 while(n-->0)f.changes.Add(Block.Read(r));return f;
 }
 public void Dispose(){socket.Close();}
}
