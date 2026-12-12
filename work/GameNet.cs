using System;
using System.IO;
using System.Net;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Windows.Forms;
using System.Collections.Generic;
using System.Threading.Tasks;
using System.Diagnostics;
using System.Net.NetworkInformation;

partial class Grove {
 static Link link;
 static List<Peer> peers=new List<Peer>();
 static Block pending,sent;
 static Task<Frame> poll;
 static double nextPoll,serverTime;
 static double Clock{get{return link==null?age:serverTime;}}
 static float[] depth=new float[480*270];
 [ThreadStatic]static float rayDist;
 static void Apply(Frame f){
 serverTime=f.time;peers=f.peers;
 foreach(var b in f.changes){
 edits[b.Key]=b.m;
 if(cx!=int.MinValue&&b.x>=cx*16-128&&b.x<cx*16+128&&b.z>=cz*16-128&&b.z<cz*16+128)vox[I(b.x,b.y,b.z)]=b.m;
 }
 if(sent!=null){
 if(f.status==1){
 if(sent.m==0)Reward(sent.old);
 else{bag[sent.m]--;if(sent.m==5)Note("모닥불을 피웠어요");}
 }else Note("다른 탐험가와 겹쳐서 변경할 수 없어요");
 sent=null;
 }
 }
 void Pump(){
 if(link==null)return;
 if(poll!=null&&poll.IsCompleted){
 try{Apply(poll.GetAwaiter().GetResult());poll=null;if(mode==4)Invalidate();}
 catch{timer.Stop();Mode(2);MessageBox.Show(this,"호스트 연결이 끊겼습니다. 입장 화면으로 돌아갑니다.");Close();return;}
 }
 if(poll==null&&watch.Elapsed.TotalSeconds>=nextPoll){
 Link l=link;Peer p=new Peer(l.id,X,Y,Z);sent=pending;pending=null;Block b=sent;
 poll=Task.Run(()=>l.Poll(p,b));nextPoll=watch.Elapsed.TotalSeconds+.075;
 }
 }
 static void ResetPlay(){
 X=Z=.5;Y=25;angle=vy=age=until=progress=0;pitch=-.055;life=heat=100;seed=4589;ground=true;
 bag=new int[6];slot=1;berries=2;pim=30;round=0;next=30;offer=hasFire=warm=saved=dig=false;
 edits.Clear();cx=int.MinValue;cz=0;keys.Clear();mode=0;pending=sent=null;poll=null;nextPoll=0;peers.Clear();save=Path.Combine(folder,"world.dat");
 }
 static void Join(Link l){
 ResetPlay();link=l;
 if(l!=null){
 seed+=l.realm*1417;
 save=Path.Combine(Net.root,"Saves",l.cluster,l.realm+"-"+Net.Slug(l.id)+".dat");
 Directory.CreateDirectory(Path.GetDirectoryName(save));
 X=l.spawn.x;Z=l.spawn.z;if(Z>2)angle=Math.Atan2(.5-X,.5-Z);
 }
 if(File.Exists(save)){
 try{ReadWorld(save);}catch{ReadWorld(save+".bak");}
 }
 if(l!=null){
 edits.Clear();Apply(l.Poll(new Peer(l.id,X,Y,Z),null));
 }
 Stream();while(Y<78&&Solid(X,Y,Z))Y++;
 Fire();Render();
 }
 static Color[] skin={Color.FromArgb(21,44,51),Color.FromArgb(255,251,232),Color.Peru,Color.Coral,Color.Teal,Color.FromArgb(255,209,121),Color.LightSeaGreen};
 static void People(Graphics g){
 List<Peer> group=new List<Peer>(peers);
 group.Sort((a,b)=>((b.x-X)*(b.x-X)+(b.z-Z)*(b.z-Z)).CompareTo((a.x-X)*(a.x-X)+(a.z-Z)*(a.z-Z)));
 foreach(Peer p in group){
 double dx=p.x-X,dz=p.z-Z,dy=p.y+.9-Y-1.55;
 double ahead=dx*si+dz*co,d=ahead*cp+dy*sp;
 if(d<.84||d>70)continue;
 float scale=(float)(1280/1.65/d);
 int u=(int)(640+(dx*co-dz*si)*scale),v=(int)(360-(dy*cp-ahead*sp)*scale);
 if(u<0||u>=1280||v<0||v>=720||depth[(v*B/720)*W+u*W/1280]<d-.25)continue;
 int size=Math.Min(28,Math.Max(1,(int)(scale*1.8/17+.5)));
 for(int j=0;j<sol.Length;j++)for(int i=0;i<sol[j].Length;i++){int a=u-size*8+i*size,b=v-size*9+j*size;int m="kworgyt".IndexOf(sol[j][i]);if(m<0||a<0||a>=1280||b<0||b>=720||depth[(b*B/720)*W+a*W/1280]<d-.2)continue;Color baseColor=skin[m];float glow=(float)(.44+.56*day);if(hasFire&&Math.Abs(p.x-fx)<5&&Math.Abs(p.z-fz)<5)glow=.9f;Box(g,Color.FromArgb((int)(baseColor.R*glow),(int)(baseColor.G*glow),(int)(baseColor.B*glow)),a,b,size,size);}
 int tw=p.id.Length*18+22,top=Math.Max(3,v-size*9-38);
 Box(g,panel,u-tw/2,top,tw,31);
 using(Font ft=new Font("Malgun Gothic",17,FontStyle.Bold,GraphicsUnit.Pixel)){
 var sf=new StringFormat();sf.Alignment=StringAlignment.Center;
 g.DrawString(p.id,ft,Brushes.White,new PointF(u,top+3),sf);sf.Dispose();}
 }
 }
 static void Badge(Graphics g){
 if(link==null)return;
 if(K(Keys.Tab)>0){int line=0;Box(g,panel,393,103,494,44+peers.Count*28);TextAt(g,"같은 서버의 탐험가",414,110,17,gold);foreach(Peer p in peers){TextAt(g,p.id,414,142+line*28,16,white);TextAt(g,"X "+(int)p.x+"    Z "+(int)p.z,632,142+line*28,16,white);line++;}}
 Box(g,panel,390,22,500,68);
 TextAt(g,"0"+(link.realm+1)+"   "+Net.titles[link.realm]+"     /     "+(peers.Count+1)+"명 접속",408,28,18,gold);
 TextAt(g,"내 ID   "+link.id+"     ·     M  지도     Tab  동료",408,57,16,white);
 }
 static void Friends(Graphics g){
 foreach(var p in peers){
 float u=(float)(640+p.x-X),v=(float)(350-p.z+Z);
 if(u<400||u>880||v<110||v>590)continue;
 Box(g,Color.Aquamarine,u-5,v-5,11,11);
 TextAt(g,p.id,u+9,v+4,15,white);
 }}
 class Gate : Form {
 TextBox name=new TextBox(),address=new TextBox();
 Label status=new Label();
 Button[] tabs=new Button[3];Button go,host,solo;
 int selected;bool busy;
 public Link connected;
 static Color ink=Color.FromArgb(16,40,46),mint=Color.FromArgb(72,206,176);
 Button Btn(string t,int x,int y,int w,int h,Color c){
 Button b=new Button();b.Text=t;b.SetBounds(x,y,w,h);b.BackColor=c;b.ForeColor=c==gold||c==mint?ink:white;b.FlatStyle=FlatStyle.Flat;b.FlatAppearance.BorderSize=0;b.Cursor=Cursors.Hand;
 b.Font=new Font("Malgun Gothic",15,FontStyle.Bold,GraphicsUnit.Pixel);Controls.Add(b);return b;
 }
 void Field(TextBox b,int x,int y,int w,string value){
 b.SetBounds(x,y,w,32);b.Font=new Font("Malgun Gothic",18,FontStyle.Bold,GraphicsUnit.Pixel);
 b.BackColor=Color.FromArgb(30,61,66);b.ForeColor=white;b.BorderStyle=BorderStyle.FixedSingle;b.Text=value;Controls.Add(b);
 }
 void Choose(int id){
 selected=id;for(int i=0;i<3;i++){tabs[i].BackColor=i==id?mint:Color.FromArgb(40,72,79);tabs[i].ForeColor=i==id?ink:white;}
 }
 public Gate(){
 Text="불씨의 숲    /    Multiplayer Dev";DoubleBuffered=true;FormBorderStyle=FormBorderStyle.FixedSingle;MaximizeBox=false;StartPosition=FormStartPosition.CenterScreen;
 ClientSize=new Size(1024,608);
 string old="",ip="127.0.0.1";try{string[] prefs=File.ReadAllLines(Path.Combine(Net.root,"last.txt"));old=prefs[0];ip=prefs[1];}catch{}
 Field(name,64,211,217,old);name.MaxLength=12;Field(address,301,211,234,ip);address.MaxLength=15;
 for(int i=0;i<3;i++){
 int j=i;tabs[i]=Btn("0"+(i+1)+"   "+Net.titles[i],64+i*160,298,151,54,ink);
 tabs[i].Click+=(s,e)=>Choose(j);}
 Choose(0);
 go=Btn("선택한 서버에 입장하기     →",64,373,471,54,gold);
 host=Btn("서버 3개 열기",64,445,227,44,Color.FromArgb(48,80,84));
 solo=Btn("싱글 플레이",308,445,227,44,Color.FromArgb(48,80,84));
 status.SetBounds(64,510,487,62);status.ForeColor=gold;status.BackColor=ink;
 status.Font=new Font("Malgun Gothic",14,FontStyle.Bold,GraphicsUnit.Pixel);
 status.Text="처음이라면 한 명이 서버를 열고 주소를 공유하세요.\n같은 주소와 같은 서버 번호를 선택하면 만날 수 있어요.";Controls.Add(status);
 go.Click+=async(s,e)=>await EnterWorld();AcceptButton=go;
 host.Click+=(s,e)=>{try{Process.Start(Application.ExecutablePath,"--host");status.Text="서버 창에 표시된 주소를 호스트와 친구 모두 입력하세요.";}catch(Exception ex){status.Text=ex.Message;}};
 solo.Click+=(s,e)=>{DialogResult=DialogResult.OK;};
 FormClosing+=(s,e)=>{if(busy)e.Cancel=true;};
 }
 async Task EnterWorld(){
 if(busy)return;
 busy=true;foreach(Control c in Controls)if(c!=status)c.Enabled=false;
 status.Text="아이디와 서버를 확인하고 있어요…";
 try{
 string id=Net.Id(name.Text);IPAddress ip;
 if(!IPAddress.TryParse(address.Text.Trim(),out ip)||!Net.Private(ip))throw new IOException("호스트의 사설 IPv4 주소를 입력하세요.");
 connected=await Task.Run(()=>new Link(ip,selected,id,Net.Identity(id)));
 try{File.WriteAllLines(Path.Combine(Net.root,"last.txt"),new[]{id,ip.ToString()});}catch{}
 busy=false;DialogResult=DialogResult.OK;
 }catch(Exception ex){
 status.Text=ex is System.Net.Sockets.SocketException?"연결 실패 · 호스트 주소와 서버 실행 여부를 확인하세요.":ex.Message;
 busy=false;foreach(Control c in Controls)c.Enabled=true;
 }}
 protected override void OnPaint(PaintEventArgs e){
 var g=e.Graphics;g.InterpolationMode=InterpolationMode.NearestNeighbor;g.DrawImage(bmp,0,0,1080,608);
 Box(g,ink,0,0,596,608);
 TextAt(g,"E M B E R   G R O V E     /     M U L T I P L A Y E R",62,44,14,mint);
 TextAt(g,"불씨의 숲",58,67,51,white);
 TextAt(g,"처음 쓰는 아이디는 이 Windows 계정에 연결됩니다.",63,145,15,white);
 TextAt(g,"아이디   2 ~ 12자",63,183,14,gold);TextAt(g,"호스트 IPv4 주소",300,183,14,gold);
 TextAt(g,"서버 선택     ·     서버당 최대 16명",63,266,14,white);
 Mascot(g,729,301,13);
 }
 }
 class ServerPanel:Form {
 Hub hub;ComboBox ips=new ComboBox();Label state=new Label();Button start=new Button();Timer timer=new Timer();
 public ServerPanel(){
 Text="Ember Grove  /  호스트";BackColor=panelColor();ForeColor=white;ClientSize=new Size(536,334);FormBorderStyle=FormBorderStyle.FixedDialog;MaximizeBox=false;StartPosition=FormStartPosition.CenterScreen;
 Font=new Font("Malgun Gothic",15,FontStyle.Bold,GraphicsUnit.Pixel);
 var label=new Label{Text="접속 주소를 선택하세요. 127.0.0.1은 이 PC 전용입니다.",Bounds=new Rectangle(26,24,490,35)};Controls.Add(label);
 ips.DropDownStyle=ComboBoxStyle.DropDownList;ips.SetBounds(26,69,268,40);
 foreach(var ni in NetworkInterface.GetAllNetworkInterfaces())if(ni.OperationalStatus==OperationalStatus.Up)foreach(var a in ni.GetIPProperties().UnicastAddresses)
 if(Net.Private(a.Address)&&!IPAddress.IsLoopback(a.Address))ips.Items.Add(a.Address.ToString());
 ips.Items.Add("127.0.0.1");ips.SelectedIndex=0;Controls.Add(ips);
 start.Text="서버 3개 시작";start.SetBounds(311,62,195,44);start.FlatStyle=FlatStyle.Flat;start.BackColor=gold;start.ForeColor=Color.Black;Controls.Add(start);
 state.SetBounds(26,136,490,187);state.Text="같은 네트워크의 친구와 함께할 때는 사설 IP를 선택하세요.\n\n이 창을 닫으면 세 서버가 모두 종료됩니다.\n믿을 수 있는 개인 네트워크에서만 사용하세요.";Controls.Add(state);
 start.Click+=(s,e)=>{try{hub=new Hub(IPAddress.Parse(ips.Text));ips.Enabled=start.Enabled=false;start.Text="운영 중";RefreshCount();timer.Start();}catch(Exception ex){state.Text=ex.Message;}};
 timer.Interval=1000;timer.Tick+=(s,e)=>RefreshCount();
 FormClosing+=(s,e)=>{if(hub!=null){if(MessageBox.Show("세 서버를 종료할까요?","호스트",MessageBoxButtons.YesNo)!=DialogResult.Yes){e.Cancel=true;return;}hub.Stop();}};
 }
 Color panelColor(){return Color.FromArgb(16,40,46);}
 void RefreshCount(){
 state.Text="";for(int i=0;i<3;i++)state.Text+="0"+(i+1)+"    "+Net.titles[i]+"       TCP "+(Net.port+i)+"       "+hub.worlds[i].Count+" / 16 명\n";
 state.Text+="\n친구에게 전달할 주소     "+ips.Text+"\n이 창을 닫으면 서버가 종료됩니다.";
 }
 }
 static void RunGame(){
 if(Environment.GetCommandLineArgs().Length>1&&Environment.GetCommandLineArgs()[1]=="--host"){Application.Run(new ServerPanel());return;}
 for(;;){
 ResetPlay();link=null;Stream();Render();
 using(Gate gate=new Gate()){
 if(gate.ShowDialog()!=DialogResult.OK)return;
 try{Join(gate.connected);using(Grove g=new Grove())g.ShowDialog();}
 catch(Exception e){MessageBox.Show("입장 실패 · "+e.Message);}
 finally{if(gate.connected!=null)gate.connected.Dispose();link=null;}
 }
 }
 }
}
