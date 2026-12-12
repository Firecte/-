using System;
using System.Drawing;
using System.Windows.Forms;
partial class Grove {
 static byte gear;
 static string hint="";
 static int toolMode=0;
 static int Mat(int slotId){return slotId==6?16:slotId;}
 static int Item(int m){return m==16?6:m;}
 static string[] recipes={"작업대","돌도끼","곡괭이","모닥불"};
 static string[] benefit={"설치한 뒤 4칸 안에서 도구 제작","나무 채집 시간 40% 단축","돌과 탑 벽돌 채집 시간 40% 단축","주변 체온 회복 · 서리귀 퇴치"};
 static int[] woodCost={4,2,2,3},rockCost={0,2,3,2};
 static Color teal=Color.FromArgb(107,226,194),slate=Color.FromArgb(34,61,68),dark=Color.FromArgb(15,35,44);
 static bool Bench(){
 int x=(int)Math.Floor(X),z=(int)Math.Floor(Z);
 for(int i=x-4;i<=x+4;i++)for(int k=z-4;k<=z+4;k++)for(int j=Math.Max(1,(int)Y-4);j<=Math.Min(79,(int)Y+4);j++)
 if(vox[I(i,j,k)]==16&&(i+.5-X)*(i+.5-X)+(k+.5-Z)*(k+.5-Z)+(j-Y)*(j-Y)<=16)return true;
 return false;
 }
 static int ToolFor(int material){
 if(toolMode==3)return 0;
 if(material==3&&(gear&1)!=0&&(toolMode==0||toolMode==1))return 1;
 if((material==2||material==13)&&(gear&2)!=0&&(toolMode==0||toolMode==2))return 2;
 return 0;
 }
 static string ToolLabel(){
 if(toolMode==3||gear==0)return "맨손";
 if(toolMode==1)return "돌도끼";if(toolMode==2)return "곡괭이";
 return ToolFor(hit)==1?"자동 · 돌도끼":ToolFor(hit)==2?"자동 · 곡괭이":"도구 자동 선택";
 }
 static string Need(int i){
 if((i==1||i==2)&&(gear&i)!=0)return "보유 중";
 if(i==1||i==2)if(!Bench())return "작업대 필요";
 if(bag[3]<woodCost[i]||bag[2]<rockCost[i])return "재료 부족";
 if(pending!=null||sent!=null)return "동기화 중";
 return "";
 }
 static void Make(int i){
 string why=Need(i);if(why!=""){hint=why+"  ·  "+recipes[i]+"   "+Shortage(i,true);return;}
 bag[3]-=woodCost[i];bag[2]-=rockCost[i];
 if(i==0){bag[6]++;slot=6;}
 else if(i==3){bag[5]++;slot=5;}
 else {gear|=(byte)i;toolMode=0;}
 if(goal==i)goal=-1;hint=recipes[i]+" 완성  ·  "+(i==0||i==3?"가방을 닫고 오른쪽 클릭으로 설치":"알맞은 재질에 자동으로 사용합니다.");
 Stage.Play(1,3,.8f,0);Save();
 }
 static void Eat(){
 if(berries==0||heat>=100&&life>=100){hint=berries==0?"열매가 없습니다.":"체온과 생명이 가득 찼습니다.";return;}
 berries--;life=Math.Min(100,life+25);heat=Math.Min(100,heat+20);hint="열매를 먹었습니다. 생명 +25   체온 +20";Stage.Play(2,7,.72f,0);
 }
 static void PackClick(int x,int y){
 if(lootPage){LootClick(x,y);return;}
 if(x>=119&&x<569&&y>=208&&y<420){
 int i=(x-119)/150+(y-208)/106*3+1;
 slot=i;hint=names[Mat(i)]+" 선택  ·  수량 "+bag[i];return;}
 if(x>=119&&x<565&&y>=434&&y<490){if(x<340)Eat();else{lootPage=true;hint="";}return;}
 if(x>=119&&x<569&&y>=505&&y<558){
 int i=(x-119)/113;
 if(i==0||i==3||(gear&i)!=0){toolMode=i;hint="도구 설정  ·  "+ToolLabel();}else hint="먼저 도구를 제작하세요.";return;}
 if(x>=622&&x<=1166&&y>=191&&y<563){int i=(y-191)/93;if(x<1013)Track(i);else Make(i);}
 }
 static void ItemIcon(Graphics g,int m,int x,int y,int scale){
 var s=g.Save();g.TranslateTransform(x,y);g.ScaleTransform(scale/40f,scale/40f);
 if(m==17||m==18){
 for(int i=0;i<7;i++){Tile(g,0x884523,5+i*4,31-i*4,7,8);Tile(g,0xe19348,5+i*4,31-i*4,4,5);}
 if(m==17){Tile(g,0xb6ccd1,10,5,22,13);Tile(g,0xf0faf2,7,7,7,15);Tile(g,0x7497a6,15,15,9,4);}
 else for(int i=0;i<6;i++)Tile(g,i%2==0?0xcddee3:0x9bbcc6,11+5*i,1+i*i,8,7);
 }else if(m==5){
 Tile(g,0x9c5633,2,31,38,8);Tile(g,0xfb7731,8,16,25,16);Tile(g,0xffb532,15,5,12,27);Tile(g,0xffed79,13,23,13,9);
 }else if(m==16){
 Tile(g,0x95502c,3,9,34,31);Tile(g,0xe9b572,0,5,40,10);Tile(g,0x532f27,9,19,21,15);Tile(g,0xffc25b,17,20,6,5);
 }else{
 int c=colors[m];Box(g,Tint(c,1.18f),1,4,38,33);Box(g,Tint(c,.89f),1,13,38,26);Box(g,Tint(c,.65f),28,13,11,26);
 if(m==7){Tile(g,0xfe514a,6,10,10,10);Tile(g,0xf63038,19,21,11,10);}
 if(m==3){Tile(g,0xe9af69,1,4,38,8);Tile(g,0x82432e,11,14,4,22);}
 }
 g.Restore(s);
 }
 static void Pack(Graphics g){
 if(lootPage){LootUI(g);return;}
 Box(g,Color.FromArgb(128,5,16,26),0,0,1280,720);Box(g,dark,82,48,1116,624);
 Box(g,teal,82,48,1116,5);TextAt(g,"탐험 가방",115,79,34,white);
 TextAt(g,"생명 "+HealthPoints+"     체온 "+(int)heat+"     "+pim+" PIM",313,94,17,gold);
 TextAt(g,"제작",622,79,34,white);TextAt(g,Bench()?"●  작업대 연결됨":"○  작업대 범위 밖",962,92,17,Bench()?teal:gold);
 TextAt(g,"블록 선택    /    1 – 6",116,155,18,teal);
 TextAt(g,"왼쪽을 눌러 목표 추적    /    오른쪽 버튼으로 제작",622,145,17,teal);
 for(int i=0;i<6;i++){
 int x=119+i%3*150,y=208+i/3*106;
 Box(g,i+1==slot?teal:slate,x,y,138,94);Box(g,slate,x+3,y+3,132,88);
 TextAt(g,(i+1)+"   "+names[Mat(i+1)],x+12,y+8,16,white);ItemIcon(g,Mat(i+1),x+14,y+40,38);
 TextAt(g,"× "+bag[i+1],x+67,y+47,18,gold);
 }
 Box(g,slate,119,434,210,55);ItemIcon(g,7,131,444,32);TextAt(g,"열매 × "+berries+"   E 먹기",172,450,16,white);
 Box(g,slate,339,434,218,55);TextAt(g,"전리품   고기 × "+FreshFood()+"  →",355,450,16,teal);
 string[] opts={"자동","돌도끼","곡괭이","맨손"};
 for(int i=0;i<4;i++){Box(g,toolMode==i?Color.FromArgb(21,113,101):slate,119+i*113,505,99,51);TextAt(g,opts[i],133+i*113,518,17,((i==1||i==2)&&(gear&i)==0)?Color.Gray:white);}
 for(int i=0;i<4;i++){
 int y=191+93*i;string why=Need(i);
 Box(g,i==goal?Color.FromArgb(20,91,89):slate,622,y,538,84);if(i==goal)Box(g,teal,622,y,4,84);ItemIcon(g,i==0?16:i==3?5:i+16,639,y+20,44);
 TextAt(g,recipes[i],701,y+9,21,white);
 TextAt(g,"나무 "+bag[3]+"/"+woodCost[i]+(rockCost[i]>0?"   돌 "+bag[2]+"/"+rockCost[i]:""),810,y+15,15,gold);
 TextAt(g,goal==i?"추적 중   ·   "+Shortage(i,true):benefit[i],702,y+48,15,white);
 Box(g,why==""?Color.FromArgb(21,112,96):dark,1026,y+18,120,46);
 TextAt(g,why==""?"제작하기":why,1041,y+29,16,why==""?teal:gold);
 }
 Box(g,Color.FromArgb(27,54,62),113,586,1050,56);
 TextAt(g,goal>=0?recipes[goal]+"   /   "+NextGoal()+"   ·   T 추적 해제":hint==""?"작업대를 먼저 만든 뒤 6번 칸을 선택하고 바닥에 설치하세요.":hint,128,601,17,gold);
 TextAt(g,"I  또는  Esc   닫기",992,601,16,white);
 }
}
