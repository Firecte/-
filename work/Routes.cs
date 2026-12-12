using System;
using System.Collections.Generic;

// Navigation queries use the same immutable terrain rules as the player.
sealed class Routes {
 readonly TerrainGen gen;
 readonly Dictionary<long,byte[]> tiles=new Dictionary<long,byte[]>();
 readonly Queue<long> order=new Queue<long>();
 readonly Dictionary<long,byte> changed=new Dictionary<long,byte>();
 public int revision;
 public Routes(int seed){gen=new TerrainGen(seed);}
 public void Set(long k,int m){changed[k]=(byte)m;revision++;}
 public byte At(int x,int y,int z){
 if(y<0||y>=80)return 8;
 long k=((long)(x+2000000)<<32)|((long)(z+2000000)<<8)|(byte)y;
 byte v;if(changed.TryGetValue(k,out v))return v;
 long id=((long)(x>>4)<<32)|(uint)(z>>4);
 byte[] tile;
 if(!tiles.TryGetValue(id,out tile)){
 tile=gen.Generate(x&~15,z&~15);
 if(tiles.Count>=192)tiles.Remove(order.Dequeue());
 tiles[id]=tile;order.Enqueue(id);
 }
 return tile[(x&15)+((z&15)<<4)+(y<<8)];
 }
 public bool Stand(int x,int y,int z){
 if(y<1||y>78)return false;
 byte m=At(x,y-1,z);
 return m!=0&&m!=5&&At(x,y,z)==0&&At(x,y+1,z)==0;
 }
 public int SpawnHeight(int x,int z){
 int y=Math.Max(16,gen.Terrain(x,z))+1;
 for(int i=0;i<=5;i++){
 if(Stand(x,y-i,z))return y-i;
 if(i>0&&i<=1&&Stand(x,y+i,z))return y+i;
 }
 return -1;
 }
 public int Step(int x,int y,int z,int dx,int dz){
 if(Stand(x+dx,y,z+dz))return y;
 if(At(x,y+2,z)==0&&Stand(x+dx,y+1,z+dz))return y+1;
 if(At(x+dx,y+1,z+dz)==0&&Stand(x+dx,y-1,z+dz))return y-1;
 return -1;
 }
 static int[] xs={0,1,0,-1},zs={-1,0,1,0};
 public struct Cell{
 public int x,y,z;
 public Cell(int a,int b,int c){x=a;y=b;z=c;}
 public long Key{get{return ((long)(x+2000000)<<32)|((long)(z+2000000)<<8)|(byte)y;}}
 }
 class Node {
 public Cell p;public Node parent;public int g,h,id;
 }
 class Priority:IComparer<Node>{
 public int Compare(Node a,Node b){
 int delta=(a.g+a.h)-(b.g+b.h);if(delta!=0)return delta;
 if(a.h!=b.h)return a.h-b.h;return a.id-b.id;
 }}
 static int Distance(Cell p,int x,int y,int z){return Math.Abs(x-p.x)+Math.Abs(z-p.z)+Math.Abs(y-p.y);}
 public Queue<Cell> Search(Cell start,int x,int y,int z){
 var open=new SortedSet<Node>(new Priority());var cost=new Dictionary<long,int>();
 Node best=new Node{p=start,h=Distance(start,x,y,z)};
 open.Add(best);cost[start.Key]=0;int uid=0;
 for(int n=0;n<480&&open.Count>0;n++){
 Node cur=open.Min;open.Remove(cur);Cell a=cur.p;
 if(cur.g!=cost[a.Key])continue;
 if(cur.h<best.h)best=cur;
 if(cur.h==0)break;
 for(int i=0;i<4;i++){
 int h=Step(a.x,a.y,a.z,xs[i],zs[i]);if(h<0)continue;
 var b=new Cell(a.x+xs[i],h,a.z+zs[i]);
 int g=cur.g+1+Math.Abs(h-a.y),old;
 if(g>48||cost.TryGetValue(b.Key,out old)&&old<=g)continue;
 cost[b.Key]=g;open.Add(new Node{p=b,parent=cur,g=g,h=Distance(b,x,y,z),id=++uid});
 }}
 var stack=new Stack<Cell>();
 for(var n=best;n.parent!=null;n=n.parent)stack.Push(n.p);
 return new Queue<Cell>(stack);
 }
 public void Follow(Critter c,double now,double dt,double targetX,int targetY,double targetZ,double rate){
 int i=(int)Math.Floor(c.x),k=(int)Math.Floor(c.z),j=c.floor;
 int gx=(int)Math.Floor(targetX),gz=(int)Math.Floor(targetZ);
 c.moving=false;
 if(!Stand(i,j,k)){
 int h=SpawnHeight(i,k);if(h<0){c.floor=-1;return;}c.floor=j=h;c.path=null;
 }
 if(rate==0){c.path=null;return;}
 if(c.path==null||revision!=c.revision||now>=c.nextPlan&&(gx!=c.gx||gz!=c.gz||targetY!=c.gy||c.path.Count==0)){
 c.gx=gx;c.gz=gz;c.gy=targetY;c.revision=revision;c.nextPlan=now+.48;
 c.path=Search(new Cell(i,j,k),gx,targetY,gz);
 }
 if(c.path.Count==0)return;
 var goal=c.path.Peek();double x=goal.x+.5,z=goal.z+.5,dx=x-c.x,dz=z-c.z;
 double d=Math.Sqrt(dx*dx+dz*dz),step=dt*rate;
 if(d<step+.00001){c.x=x;c.z=z;c.path.Dequeue();}else{c.x+=step*dx/d;c.z+=step*dz/d;}
 if((int)Math.Floor(c.x)==goal.x&&(int)Math.Floor(c.z)==goal.z)c.floor=goal.y;
 if(d>.001)c.dir=Math.Atan2(dx,dz);c.moving=step>0;
 }
}
