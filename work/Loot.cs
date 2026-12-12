using System;
using System.Drawing;
partial class Grove {
 static int quail,skewers;
 static int rabbitMeat,foxMeat,fluff,pelts,roast,stew;
 static bool lining,lootPage;
 static int painting;
 static void EmptyLoot(){quail=skewers=rabbitMeat=foxMeat=fluff=pelts=roast=stew=painting=0;lining=lootPage=false;}
 static int FreshFood(){return rabbitMeat+foxMeat+quail;}
 static void Loot(int kind){
 if(kind==1){rabbitMeat++;fluff++;Note("토끼 사냥 성공   ·   토끼고기 +1    부드러운 털 +1");}
 if(kind==2){foxMeat+=2;pelts++;Note("여우 사냥 성공   ·   여우고기 +2    여우 가죽 +1");}
 if(kind==4){quail++;Note("들메추라기 사냥 성공   ·   메추라기 고기 +1");}
 Stage.Success(kind==4?1:kind);
 }
 static void Meal(int id,bool quick){
 if(id==4){
 if(lining)hint="방한 안감을 이미 착용하고 있습니다.";
 else if(fluff==0||pelts==0)hint="부드러운 털 1개와 여우 가죽 1개가 필요합니다.";
 else{fluff--;pelts--;lining=true;hint="방한 안감 완성 · 야간 기본 체온 감소 30% 완화";Stage.Success(1);}
 }else if(id<=1){
 if(!warm){hint="모닥불 5칸 이내에서 조리할 수 있어요.";}
 else if((id==0?rabbitMeat:foxMeat)==0)hint="남은 생고기가 없습니다.";
 else{
 if(id==0){rabbitMeat--;roast++;hint="토끼구이 +1";}else{foxMeat--;stew++;hint="여우 스튜 +1";}
 Stage.Play(5,0,.76f,0);if(quick){Meal(id+2,false);return;}
 }
 }else if((id==2?roast:stew)==0)hint="먼저 고기를 조리하세요.";
 else if(life==100&&heat==100)hint="생명과 체온이 가득 찼어요. 요리를 가방에 보관합니다.";
 else{
 if(id==2){roast--;life=Math.Min(100,life+45);heat=Math.Min(100,heat+30);hint="토끼구이 · 생명 +45   체온 +30";}
 else{stew--;life=Math.Min(100,life+30);heat=Math.Min(100,heat+55);hint="여우 스튜 · 생명 +30   체온 +55";}
 Stage.Play(2,7,.6f,0);
 }
 Note(hint);Save();
 }
 static void MeatIcon(Graphics g,int x,int y,int kind){
 var st=g.Save();g.TranslateTransform(x,y);
 if(kind<3){
 bool cooked=kind==2;
 Box(g,Color.Wheat,35,5,10,17);Box(g,Color.Ivory,31,3,17,8);
 Box(g,Color.FromArgb(118,54,38),4,18,36,23);Box(g,cooked?Color.Peru:kind==0?Color.LightCoral:Color.IndianRed,8,12,28,26);
 Box(g,cooked?Color.Gold:Color.MistyRose,13,16,8,8);Box(g,cooked?Color.SaddleBrown:Color.Salmon,24,25,10,8);
 }else if(kind==3){
 Box(g,Color.DarkSeaGreen,8,25,38,12);Box(g,Color.Teal,14,36,26,7);Box(g,Color.Bisque,4,20,45,7);
 Box(g,Color.OrangeRed,9,18,34,6);Box(g,Color.Gold,21,15,8,7);
 for(int i=0;i<3;i++)Box(g,Color.Bisque,13+i*11,3,3,9);
 }else{
 Color coat=kind==4?Color.Wheat:Color.Chocolate;
 Box(g,coat,4,3,12,36);Box(g,coat,31,3,12,36);Box(g,coat,12,9,25,26);Box(g,Color.Bisque,18,13,10,17);}
 g.Restore(st);
 }
 static void LootUI(Graphics g){
 Box(g,Color.FromArgb(128,5,18,26),0,0,1280,720);Box(g,dark,82,48,1116,624);Box(g,teal,82,48,1116,5);
 TextAt(g,"사냥 전리품",115,78,34,white);TextAt(g,"생명 "+HealthPoints+"   체온 "+(int)heat,355,94,18,gold);
 Box(g,slate,925,76,227,50);TextAt(g,"←  가방과 제작",957,88,19,teal);
 TextAt(g,"생고기",117,150,19,teal);TextAt(g,warm?"모닥불 근처 · 조리 가능":"모닥불이 필요합니다",329,152,16,gold);
 TextAt(g,"보관한 요리",645,150,19,teal);
 string[] text={"토끼고기","여우고기","토끼구이","여우 스튜","부드러운 털","여우 가죽"};
 int[] count={rabbitMeat,foxMeat,roast,stew,fluff,pelts};
 for(int i=0;i<4;i++){
 int x=i<2?118:644,y=190+(i%2)*98;
 Box(g,slate,x,y,508,86);MeatIcon(g,x+12,y+20,i);
 TextAt(g,text[i]+"  × "+count[i],x+80,y+10,20,white);
 TextAt(g,i==0?"모닥불에서 굽기":i==1?"모닥불에서 끓이기":i==2?"생명 +45    체온 +30":"생명 +30    체온 +55",x+80,y+45,16,gold);
 Box(g,count[i]>0&&(warm||i>=2)?Color.Teal:dark,x+363,y+20,122,46);TextAt(g,i<2?"조리하기":"먹기",x+387,y+31,17,teal);
 }
 for(int i=0;i<2;i++){
 int x=i==0?118:644;
 Box(g,slate,x,386,508,64);
 Box(g,Color.Wheat,x+26,394,5,47);
 for(int j=0;j<3;j++)Box(g,i==0?Color.Salmon:Color.Peru,x+15,394+12*j,27,10);
 TextAt(g,i==0?"메추라기 고기  × "+quail:"메추라기 꼬치  × "+skewers,x+80,391,18,white);
 TextAt(g,i==0?"모닥불에서 굽기":"생명 +25    체온 +20",x+80,419,15,gold);
 Box(g,(i==0?quail>0&&warm:skewers>0)?Color.Teal:dark,x+363,395,122,46);
 TextAt(g,i==0?"조리하기":"먹기",x+387,406,17,teal);
 }
 TextAt(g,"방한 안감   /   착용하면 야간 기본 체온 감소 30% 완화",117,555,17,teal);
 Box(g,slate,118,452,1034,99);
 for(int i=4;i<=5;i++){int x=145+(i-4)*310;MeatIcon(g,x,481,i);TextAt(g,text[i]+"    "+count[i]+" / 1",x+67,483,19,white);}
 Box(g,!lining&&fluff>0&&pelts>0?Color.Teal:dark,905,472,211,54);
 TextAt(g,lining?"착용 중":"제작 · 착용",958,486,18,gold);
 TextAt(g,hint==""?"조준 후 좌클릭으로 사냥하세요. 토끼 2회, 여우 3회, 들메추라기 1회":hint,118,595,17,gold);
 TextAt(g,"I  또는  Esc  닫기",974,595,16,white);
 }
 static void LootClick(int x,int y){
 if(y>=76&&y<=126&&x>=925&&x<1152){lootPage=false;hint="";return;}
 if(x>=905&&x<=1116&&y>=472&&y<=526){Meal(4,false);return;}
 int x0=x>=644?644:118;
 if(y>=395&&y<=441&&x>=x0+363&&x<=x0+485){CookBird(x0==644,false);return;}
 if(x<x0+363||x>x0+485||y<190||y>=386)return;
 int row=(y-190)/98,k=(y-190)%98;
 if(k>=20&&k<=66)Meal(row+(x0==644?2:0),false);
 }
}
partial class Stage {
 static short[][] rewards=new short[2][];
 static void RewardClips(){
 for(int n=0;n<2;n++){
 var audio=new short[Rate/2];double[] notes=n==0?new double[]{783.99,987.77,1318.51}:new double[]{523.25,659.26,783.99,1046.5};
 for(int i=0;i<audio.Length;i++){
 double t=i/(double)Rate,m=0;
 for(int j=0;j<notes.Length;j++){
 double s=t-j*(n==0?.058:.064);if(s<=0)continue;
 double a=notes[j]*s*2*Math.PI;
 m+=Math.Min(1,s*500)*Math.Exp(-s*15)*(.85*Math.Sin(a)+.22*Math.Sin(a*2.001)+.09*Math.Sin(3*a));}
 audio[i]=(short)(12500*m*Math.Min(1,(audio.Length-i)/1400.0));}
 rewards[n]=audio;
 }}
 public static void Success(int kind){
 if(rewards[0]==null)RewardClips();
 lock(guard){voices[voice]=new Voice{data=rewards[kind-1],channel=3,l=.76f,r=.76f};voice=(voice+1)%voices.Length;}
 }
}
