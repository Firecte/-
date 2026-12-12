using System;
using System.Drawing;
using System.IO;
using System.Windows.Forms;

static class Preferences {
 public static int[] defaults={75,68,65,80,72,50,65};
 public static int[] values=(int[])defaults.Clone();
 public static volatile int cap=60;
 public static readonly int[] resolutions={0,640,960,1280};
 public static int resolution;
 static string DisplayFile {get{return Path.Combine(Net.root,"resolution.txt");}}
 public static bool failed;
 public static float Gain(int channel){return values[channel]*.01f;}
 public static void Load(){
 resolution=0;
 Score.Load();
 try{
 int width;
 if(int.TryParse(File.ReadAllText(DisplayFile),out width)&&Array.IndexOf(resolutions,width)>=0)resolution=width;
 }catch(IOException){}catch(UnauthorizedAccessException){}
 try{
 string[] a=File.ReadAllLines(Path.Combine(Net.root,"options14.txt"));
 if(a.Length!=9)return;
 for(int i=1;i<7;i++)values[i]=Math.Max(0,Math.Min(100,int.Parse(a[i])));
 int x=int.Parse(a[7]);cap=x==30||x==60||x==90?x:60;
 Ambience.music=a[8]=="1";
 }catch{}
 }
 public static void Save(){
 try{
 Directory.CreateDirectory(Net.root);
 Stage.WriteVolume();Score.Save();string[] a=new string[9];
 for(int i=0;i<7;i++)a[i]=values[i].ToString();
 a[7]=cap.ToString();a[8]=Ambience.music?"1":"0";
 File.WriteAllLines(Path.Combine(Net.root,"options14.txt"),a);
 File.WriteAllText(DisplayFile,resolution.ToString());failed=false;
 }catch{failed=true;}
 }
}
partial class Grove {
 static int audioRow,drag=-1,returnMode=1;
 static string[] choices={"전체 음량","배경음악","자연 · 환경음","내 동작","동료 동작","마우스 감도","3인칭 거리"};
 static int Value(int i){return i==0?Stage.Level:Preferences.values[i];}
 static void Adjust(int i,int value){
 value=Math.Max(0,Math.Min(100,value));
 if(i==0)Stage.Master(value);else Preferences.values[i]=value;
 if(i==1)Ambience.music=value>0;
 }
 static void Sample(int i){
 if(i==3||i==4)Stage.Play(0,6,.9f,i==3?-.3f:.6f,i==4);
 }
 void Options(){
 if(mode==6){FinishDrag();Preferences.Save();Mode(returnMode);return;}
 returnMode=mode;Mode(6);
 }
 void FinishDrag(){
 if(drag<0)return;
 Sample(drag);drag=-1;Preferences.Save();Invalidate();
 }
 void OptionDown(int x,int y){
 if(x>=536&&x<=916&&y>=62&&y<=108){NextTrack();Invalidate();return;}
 if(x>=964&&x<=1043&&y>=62&&y<=111){Options();return;}
 if(y>=479&&y<523){
 if(x>=740&&x<1040){Preferences.cap=new[]{30,60,90}[(x-740)/100];Preferences.Save();}
 }
 if(y>=533&&y<577&&x>=477&&x<1045){
 int index=(x-477)/142;
 if((x-477)%142<134)SelectResolution(Preferences.resolutions[index]);
 return;
 }
 if(y>=599&&y<=650){
 if(x>=223&&x<=405){for(int i=0;i<7;i++)Adjust(i,Preferences.defaults[i]);Preferences.cap=60;Score.Selected=0;SelectResolution(0);}
 if(x>=848&&x<=1043){Options();return;}
 }
 if(y>=138&&y<474&&x>505&&x<954){drag=audioRow=(y-138)/48;OptionSlide(x);}
 Invalidate();
 }
 void OptionSlide(int x){Adjust(drag,(int)Math.Round((x-525)/4.1));Invalidate();}
 static void NextTrack(){
 Score.Selected=(Score.Selected+1)%Score.Titles.Length;
 Preferences.Save();
 Note("F4   "+Score.Label+(Ambience.music?"":"   ·   F6 음악 켜기"));
 }
 static void OptionsPage(Graphics g){
 Box(g,Color.FromArgb(122,4,17,24),0,0,1280,720);
 Box(g,dark,186,38,908,645);Box(g,teal,186,38,908,5);
 Box(g,slate,536,62,380,46);TextAt(g,"F4  다음 곡   /   "+Score.Label,553,73,17,teal);
 TextAt(g,"환경 설정",225,68,31,white);TextAt(g,"F10  닫기",961,75,17,gold);
 TextAt(g,"막대를 드래그하거나 방향키로 조절하세요.",227,113,16,teal);
 for(int i=0;i<7;i++){
 int y=138+i*48,v=Value(i);
 Box(g,i==audioRow?Color.FromArgb(44,82,86):slate,225,y,822,42);
 TextAt(g,choices[i],245,y+10,18,white);
 if(i==1&&!Ambience.music)TextAt(g,"꺼짐",396,y+13,15,gold);
 Box(g,dark,525,y+20,410,7);Box(g,i<5?teal:gold,525,y+20,4.1f*v,7);
 Box(g,white,519+4.1f*v,y+13,12,21);
 TextAt(g,i==5?(0.4+.012*v).ToString("0.00")+"×":i==6?(2.72+.04*v).ToString("0.0")+"칸":v+"%",959,y+11,17,white);
 }
 TextAt(g,"목표 프레임",239,490,18,white);TextAt(g,"F3  실시간 FPS 표시",461,492,16,teal);
 for(int i=0;i<3;i++){int cap=30+i*30;Box(g,Preferences.cap==cap?Color.FromArgb(26,128,111):slate,740+100*i,479,92,44);TextAt(g,cap+"",770+100*i,488,18,white);}
 TextAt(g,"3D 해상도",239,544,18,white);
 for(int i=0;i<Preferences.resolutions.Length;i++){
 int width=Preferences.resolutions[i],x=477+i*142;
 Box(g,Preferences.resolution==width?Color.FromArgb(26,128,111):slate,x,533,134,44);
 TextAt(g,width==0?"자동":width+"×"+(width*9/16),x+(width==0?48:23),544,17,white);
 }
 Box(g,slate,225,601,180,47);TextAt(g,"기본값 복원",267,612,17,white);
 TextAt(g,Preferences.failed?"저장 실패 · 폴더 권한 확인":"이 PC에 자동 저장됩니다.",489,614,16,Preferences.failed?gold:teal);
 Box(g,Color.FromArgb(26,128,111),849,601,197,47);TextAt(g,"돌아가기   Esc",880,612,17,white);
 }
 static int goal=-1;
 static bool ToolRecipe(int i){return i==1||i==2;}
 static bool NeedsTable(int i){return ToolRecipe(i)&&!Bench();}
 static string Shortage(int i,bool total){
 bool needs=total&&NeedsTable(i)&&bag[6]==0;
 int w=Math.Max(0,woodCost[i]+(needs?4:0)-bag[3]),s=Math.Max(0,rockCost[i]-bag[2]);
 return w+s==0?"재료 준비 완료":(w>0?"나무 "+w+"개  ":"")+(s>0?"돌 "+s+"개 ":"")+"부족";
 }
 static string NextGoal(){
 if(goal<0)return "";
 if(NeedsTable(goal)){
 if(bag[6]>0)return "6번 작업대 설치 · 4칸 안으로";
 if(bag[3]>=4)return "R  작업대 먼저 제작";
 return "작업대 재료 포함";
 }
 return Need(goal)==""?"R  지금 제작":"재료 수집 중";
 }
 static void Track(int i){
 if(i>=0&&ToolRecipe(i)&&(gear&i)!=0){hint="이미 보유한 도구입니다.";return;}
 goal=goal==i?-1:i;hint=goal<0?"제작 목표를 해제했습니다.":recipes[goal]+" 추적  ·  "+Shortage(goal,true)+"  ·  "+NextGoal();
 }
 static void Quick(){
 if(goal<0){Note("가방(I)에서 추적할 레시피를 고르세요.");return;}
 if(NeedsTable(goal)&&bag[6]>0){slot=6;Note("작업대를 설치하고 4칸 안에서 R을 누르세요.");return;}
 int i=NeedsTable(goal)?0:goal;Make(i);Note(hint);
 }
 static void Tracking(Graphics g){
 if(goal<0)return;
 Box(g,panel,935,144,321,114);Box(g,teal,935,144,4,114);
 TextAt(g,"제작 목표    "+recipes[goal]+"     T  해제",951,153,17,teal);
 TextAt(g,Shortage(goal,true),951,185,17,gold);TextAt(g,NextGoal(),951,217,16,white);
 }
 static void Cook(){
 if(roast>0||stew>0)Meal(roast>0?2:3,false);
 else if(skewers>0)CookBird(true,false);
 else if(quail>0)CookBird(false,true);
 else if(FreshFood()>0)Meal(rabbitMeat>0?0:1,true);
 else{hint="사냥한 고기가 없습니다.";Note(hint);}
 }
}
