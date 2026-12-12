// Ember Grove 1.6.1 | four original, sample-free title cues.
// node music/Score.cjs <output folder>  (no packages or internet required)
'use strict';
const fs=require('fs'),path=require('path'),dir=process.argv[2]||'outputs/music';
fs.mkdirSync(dir,{recursive:true});
const R=48000,T=2*Math.PI,N=65536,sine=Float64Array.from({length:N},(_,i)=>Math.sin(T*i/N));
const sin=x=>sine[(x*N)&65535];
let seed=717161;
function rand(){seed=(1664525*seed+1013904223)>>>0;return seed/4294967296;}
let beat,len,L,U;
function setup(bpm,meter){
 beat=60/bpm;len=Math.round(R*beat*meter*32);
 L=new Float32Array(len);U=new Float32Array(len);
}
const exp=Math.exp;
function note(type,key,start,beats,vel,pan=0){
 if(!key)return;
 const freq=440*2**((key-69)/12), dt=freq/R;
 let at=(Math.round((beat*start+(rand()-.5)*.012)*R)+len)%len;
 let dur=beat*beats,rel=.13,attack=.005;
 switch(type){
 case 'reed': attack=.039; rel=.16; break;
 case 'bow': attack=.29;rel=.64;break;
 case 'harp': attack=.003;rel=.34;break;
 case 'felt': rel=.49;attack=.007;break;
 case 'glass':rel=.8;attack=.004;break;
 case 'keys':attack=.007;rel=.23;break;
 case 'bass':attack=.012;rel=.08;break;
 case 'wood':attack=.002;rel=.16;break;
 case 'whistle':attack=.027;rel=.11;break;
 case 'ocarina':attack=.047;rel=.11;break;
 case 'nylon':attack=.004;rel=.29;break;
 }
 let n=Math.floor((dur+rel)*R),A=Math.floor(R*attack);
 let volume=vel*(.94+.12*rand()),gl=volume*Math.sqrt(.5-.5*pan),gr=volume*Math.sqrt(.5+.5*pan);
 const wobble=rand(),decay=type==='bow'?.1:type==='wood'?6:type==='felt'?1.15:type==='harp'?2.6:type==='glass'?1.85:type==='bass'?1.18:type==='keys'?1.65:.33;
 let env=1,delta=exp(-decay/R),noise=0;
 let index=at;
 for(let i=0;i<n;i++){
   let t=i/R,p=i*dt,m=0,a=Math.min(1,i/A),d=Math.min(1,(n-i)/(R*rel));
   let e=env*(a*(2-a))*d*d*(3-2*d);env*=delta;
   switch(type){
   case 'harp':
    m=.76*sin(p+.038*sin(p))+.31*sin(p*2.001)*env+.16*sin(p*3.002)*env+.18*sin(p*4.006)*env*env+.09*sin(6.02*p)*env**4;
    if(i<900)m+=.081*(rand()-.5)*(1-i/900);
    break;
   case 'felt':
    m=.49*sin(p)+.29*sin(p*.9989)+.14*sin(p*1.0017)+.185*sin(p*2.001)*env+.133*sin(p*3.003)*env*env+.06*sin(p*4.011)*env**3+.036*sin(p*6.031)*env**7;
    break;
   case 'wood':m=sin(p)+.3*env*sin(3.997*p)+.12*env*env*sin(8.6*p);break;
   case 'glass':m=.75*sin(p)+.16*sin(p*1.002)+.115*env*sin(2.001*p)+.13*env*env*sin(4.015*p)+.062*env**4*sin(5.43*p);break;
   case 'reed':
    noise+=.14*(rand()*2-1-noise);
    p+=.026*sin(t*5.1+wobble)*Math.min(1,t*4)+.012*noise;
    m=(.71*sin(p)+.126*sin(p*2)+.059*sin(p*3)+.027*sin(p*4)+.065*noise)*(.95+.05*sin(4.7*t+wobble));break;
   case 'bow':
    p+=.024*sin(t*4.8+wobble);
    m=.32*sin(p)+.31*sin(.995*p)+.29*sin(1.004*p)+.12*sin(2.005*p)+.09*sin(1.994*p)+.075*sin(3.006*p)+.034*sin(5*p);
    break;
   case 'keys':
    m=.75*sin(p+.104*env*sin(2*p))+.16*sin(p*.997)+.084*env*sin(2.01*p)+.158*env**3*sin(4.002*p);break;
   case 'whistle':
    p+=.037*sin(t*4.3+wobble)*Math.min(1,t*3);
    m=.7*sin(p+.026*sin(2*p))+.103*sin(p*1.004)+.119*sin(p*2);break;
   case 'ocarina':
    noise+=.21*(2*rand()-1-noise);
    p+=.037*exp(-28*t)+.044*sin(5.06*t+wobble)*Math.min(1,t*2);
    m=(.81*sin(p)+.081*sin(2*p)+.097*sin(3*p)+.025*sin(5*p)+noise*(.032+.08*exp(-12*t)))*(.96+.04*sin(t*4.9+wobble));
    break;
   case 'nylon':{
    let body=exp(-1.63*t),bright=exp(-6.7*t);
    p+=.013*(1-exp(-48*t));
    m=body*(.76*sin(p)+.296*sin(2.0009*p)+.097*sin(3.001*p))+
       bright*(.18*sin(3.005*p)+.16*sin(4.01*p)+.096*sin(5.016*p)+.08*sin(7.032*p));
    if(i<1270)m+=.134*(rand()-.5)*(1-i/1270);
    break;
   }
   case 'bass':
    m=.86*sin(p)+.22*env*sin(2*p)+.126*env*env*sin(3*p)+.094*env**3*sin(4*p);break;
   }
   L[index]+=m*gl*e;U[index]+=m*gr*e;if(++index===len)index=0;
 }
}
function drum(type,when,gain,pan=0){
 let i=(len+Math.round((when*beat+.012*(rand()-.5))*R))%len;
 let n=R*(type===0?.37:type===1?.24:type===2?.113:.16)|0;
 let low=0,bright=0,old=0;
 for(let j=0;j<n;j++){
    let x=rand()*2-1,t=j/R;
    low+=.09*(x-low);bright+=.63*(x-bright);
    let y=type===0?sin(52*t+2.24*(1-exp(-36*t)))*exp(-11*t)+.16*exp(-54*t)*sin(131*t):
       type===1?((bright-low)*.82*exp(-18*t)+.52*sin(193*t+.22*(1-exp(-50*t)))*exp(-28*t)):
       type===2?(x-old)*exp(-43*t)*.42:exp(-37*t)*(.76*sin(560*t)+.24*sin(846*t)+bright*.52);
    old=x;y*=gain*Math.min(1,(n-j)/510,j/63);
    L[i]+=y*(.71-pan*.43);U[i]+=y*(.71+pan*.43);if(++i===len)i=0;
 }
}
// Pitch:duration in half-beats. Rests (0) and tied notes set the shape of each phrase.
function line(bar,beats,score,voice,velocity,pan,transpose=0,shadow=false,shuffle=0){
 let step=0;
 for(let event of score.split(' ')){
   let [pitch,d=1]=event.split(':').map(Number),pos=bar*beats+step/2+(step%2?shuffle:0);
   if(pitch){
     note(voice,pitch+transpose,pos,d*.449,velocity*(step%2?.84:1),pan);
     if(shadow)note('glass',pitch+transpose+12,pos+.013,d*.49,.16*velocity,-.37);
   }
   step+=d;
 }
 if(step!==beats*2)throw new Error('Check phrase '+score+' at '+bar);
}
function brush(c,t,d,vel,kind,pan){
 c.forEach((key,n)=>note(kind,key,t+n*.019,d-n*.016,vel*(n===c.length-1?1:.86),pan+(n-1.5)*.09));
}
function forest(){
 setup(106,4);
 // D add9, A/C#, B minor, suspended turnarounds, rising bridge
 let chords=[[38,57,62,66,76],[37,57,61,64,71],[35,54,59,62,69],[31,55,59,62,69],
 [40,55,59,64,66],[33,57,62,64,69],[33,55,61,64,69],[42,54,57,62,69],
 [42,57,61,66,69],[35,57,62,66,73],[33,55,62,64,71]];
 let form=[0,1,2,3,7,4,3,6,0,1,2,3,7,4,5,6,3,0,4,2,3,8,4,6,0,1,9,3,7,4,10,6];
 let theme=[
 '66:2 69 71 74:3 73','71:2 69:2 64:3 66','66 69 71:2 69 66 62:2','67:3 66 64:2 62:2',
 '66:2 69 74 76:2 74:2','71:2 67 69 71:3 69','67 66 62:2 64:2 66:2','64:4 0:2 61 64',
 '66:2 69 71 74:2 76:2','73:3 71 69:3 64','66 69 71:3 73 74:2','74:2 71:2 67:3 69',
 '69:2 74 76 78:2 76 74','76:2 71:2 67 69 71:2','69:2 64:2 62:2 64:2','61:4 0:2 62 64',
 '67:3 69 71:2 74:2','78:3 76 74:2 69:2','71:2 67 66 64:3 66','62:4 0 66 69 71',
 '74:3 71 67 69 71:2','73:2 69:2 66:2 64 66','67:2 71:2 76:2 74 71','73:4 69:2 0:2',
 '66:2 69 71 74:3 73','71:2 69:2 64:3 66','66 69 71:2 74 73 71:2','79:3 78 76:2 74:2',
 '78:2 76 74 69:2 66:2','67:2 71:2 64:2 62 64','69:2 67 66 64:2 62:2','61:3 64 69:2 0:2'];
 for(let b=0;b<32;b++){
   let [bass,...c]=chords[form[b]],t=b*4,sec=b>>3;
   note('bass',bass,t,1.64,.44);note('bass',bass+(b%2?12:7),t+2,1.31,.32);
   let pattern=b%2?[0,2,1,2,0,3,2,1]:[0,1,2,1,0,2,3,2];
   pattern.forEach((j,i)=>note('harp',c[j],t+i*.5,.87,[.23,.14,.18,.13][i%4],-.38));
   if(sec!==0)brush(c.slice(0,3),t,3.37,.156,'bow',.23);
   if(sec!==2)for(let i of [1.02,2.57])brush(c,t+i,.38,.093,'harp',.49);
   line(b,4,theme[b],sec===0?'wood':sec===2?'felt':'reed',sec===0?.48:.349,.08,0,sec===3||b%4===0);
   if(sec===0)line(b,4,theme[b],'felt',.21,.18);
   if(sec===2)line(b,4,theme[b],'reed',.19,.03,-12);
   if(b>=4&&b<31&&b!==15){
     drum(0,t,.30);drum(0,t+2.5,.225);drum(3,t+1,.139,.25);drum(3,t+3,.138,.26);
     for(let j=0;j<8;j++)drum(2,t+.5*j,j%2?.15:.07,-.55);
   }
 }
}
function lake(){
 setup(78,3);
 // F, Am/E, Dm, Bbmaj7. A rocking waltz with a middle-register answer.
 const harmony=[[41,53,57,60,67],[40,52,57,60,67],[38,53,57,62,65],[34,53,58,62,69],
 [43,55,58,62,65],[36,55,58,60,65],[36,52,55,60,64],[33,52,57,60,65],
 [41,53,57,60,64],[38,53,57,60,64],[34,53,57,62,65],[36,52,58,60,67]];
 const prog=[0,1,2,3,4,7,5,6,0,1,9,3,4,7,5,11,10,7,4,2,3,7,4,6,8,1,2,3,4,7,5,6];
 const phrases=[
 '69:3 67 65:2','64:4 60:2','62 65 69:2 72:2','69:4 0:2',
 '70:3 69 67:2','65:2 60:2 57:2','58 60 62:3 65','64:4 0:2',
 '69:3 72 77:2','76:4 72:2','74:3 72 69 67','65:4 62:2',
 '67 69 70:2 74:2','72:3 69 65:2','67:2 65 64 62:2','60:4 0 60',
 '62:3 65 69:2','72:4 69:2','70:2 69:2 67:2','65:4 0 60',
 '62:2 65:2 70:2','69:3 72 77:2','79:2 77:2 74:2','76:4 0:2',
 '77:3 76 72:2','69:4 67:2','65 69 74:2 72:2','69:4 65:2',
 '67:2 70 69 67:2','65:3 60 57:2','58:2 60:2 65:2','64:3 60 0:2'];
 for(let b=0;b<32;b++){
   const [root,...c]=harmony[prog[b]],t=b*3,sec=b>>3;
   note('felt',root,t,2.62,.33,-.15);
   const ar=sec===2?[0,2,3,2,1,2]:[0,1,2,3,2,1];
   ar.forEach((j,i)=>{if(i===5&&b%2)return;
     note(sec===0?'felt':'harp',c[j],t+i*.5,1.41,(i===0?.177:.115)*(b===31?.62:1),-.43);});
   if(b>=3&&b<31)brush([c[0],c[1],c[2]],t-.12,2.93,sec===2?.169:.098,'bow',.34);
   line(b,3,phrases[b],'felt',.408,.12);
   if(b>=8&&b<24)line(b,3,phrases[b],'bow',.14,.27,-12);
   if(b>=24||b%4===0)line(b,3,phrases[b],'glass',.092,.29,12);
   if(b%4===3&&b<31)for(let j=0;j<3;j++)note('glass',c[3-j]+12,t+1.5+j*.5,1,.11,-.38);
 }
}
function sunset(){
 setup(96,4);
 // A major, with sixths, minor ninths and a syncopated two-bar pulse.
 const chords=[[33,56,59,61,64],[37,52,56,59,63],[42,52,56,57,61],[38,54,57,61,64],
 [35,54,57,61,62],[40,52,57,59,62],[40,56,59,62,66],[37,52,57,61,64],
 [42,52,57,61,64],[38,52,54,57,61],[35,50,54,57,61],[40,52,56,59,62]];
 const prog=[0,1,2,3,4,7,9,6,0,1,8,3,4,7,5,6,3,7,4,2,9,1,4,11,0,1,8,9,4,7,5,6];
 const motif=[
 '0 64 69:2 71 73:2 71','68:2 64:2 63:2 0 64','66 69 73:2 76:2 73 71','69:3 66 64:2 0:2',
 '0 66 69 71 73:2 74:2','73:3 71 69:2 64:2','66:2 64 62 61:2 62:2','64:3 68 71:2 0:2',
 '0 64 69:2 71 73:2 76','75:2 73:2 71:2 68:2','69 71 73:2 76 78:2 76','73:2 69:3 66 64:2',
 '0 66 69 71 74:2 73 71','69:2 64:2 61:2 64:2','66:2 69:3 71 69:2','68:4 0:2 64 68',
 '69:3 73 74:2 76:2','73 71 69:2 64:3 61','62:2 66 69 71:3 69','66:4 0:2 64:2',
 '66:2 69 73 76:3 74','73:2 71:2 68:2 64:2','62:2 66:2 69 71 73:2','71:4 0:4',
 '0 64 69:2 71 73:2 71','68:2 64:2 63:2 0 64','66 69 73:2 76:2 73 71','69:3 66 64:2 0:2',
 '0 66 69 71 73:2 74:2','76:3 73 69:2 64:2','66:2 64 62 61:2 62:2','64:3 68 71:2 0:2'];
 for(let b=0;b<32;b++){
    const [root,...c]=chords[prog[b]],t=b*4,sec=b>>3;
    for(let [i,key,d] of [[0,root,1.13],[1.555,root+7,.42],[2,root+12,.74],[3.54,root+7,.39]])
       note('bass',key,t+i,d,i===0?.45:.317);
    for(let j of (b%2?[0,1.04,2.56,3.55]:[0,1.56,2.55])){
      brush(c,t+j,j===0?1.07:.42,j===0?.18:.129,'keys',-.29);
    }
    if(sec===1||sec===3)for(let j of [.53,1.55,2.53,3.55])brush(c.slice(1),t+j,.31,.087,'harp',.56);
    line(b,4,motif[b],sec===0?'keys':sec===2?'wood':'whistle',.333,.05,0,false,.052);
    if(sec===0||sec===2)line(b,4,motif[b],'wood',.19,.21,0,false,.052);
    if(b%4===3)for(let j=0;j<3;j++)note('keys',c[j]+12,t+2.58+.5*j,.48,.157,.47);
    if(b===23||b===31){drum(0,t,.39);drum(3,t+1,.155);continue;}
    for(let j of [0,1.54,2.04])drum(0,t+j,j===0?.455:.29);
    for(let j of [1.02,3.02]){drum(1,t+j,.245);drum(3,t+j+.011,.111,.17);}
    for(let j=0;j<8;j++)drum(2,t+.5*j+(j%2?.057:.018),j%2?.17:.102,-.39);
    if(b%2)drum(3,t+3.56,.085,.55);
 }
}
// Tiny clusters of sparks and soft air. Decaying envelopes wrap at the loop seam.
function embers(){
 let low=0,warm=0;
 for(let j=-R;j<len;j++){
   const air=2*rand()-1;
   low+=.019*(air-low);warm+=.094*(air-warm);
   if(j<0)continue;
   const q=.024+.009*sin(j/len*27)+.004*sin(j/len*71);
   const fade=Math.min(1,j/1600,(len-1-j)/1600);
   L[j]+=(low+.32*warm)*q*fade;
   U[j]+=(low-.22*warm)*q*fade;
 }
 for(let i=0;i<188;i++){
   const t0=rand()*len,glow=.45+.55*rand(),pan=.63*(2*rand()-1);
   for(let j=0;j<1+rand()*3;j++){
     const at=Math.round(t0+j*rand()*.15*R),pitch=265+950*rand();
     const duration=.017+rand()*.077,vol=(j?.054:.094)*glow;
     let old=0;
     for(let k=0;k<duration*R;k++){
       let t=k/R,x=t/duration;
       old+=.44*(rand()*2-1-old);
       let click=(old+.49*sin(pitch*t+.74*(1-exp(-340*t))))*exp(-7*x);
       const s=click*vol*Math.min(1,k/17)*(1-x),idx=(at+k)%len;
       L[idx]+=s*(1-pan);U[idx]+=s*(1+pan);
     }
   }
 }
}
function campfire(){
 setup(72,3); // 6/8, G major, 80 seconds. Two dotted-quarter pulses per measure.
 embers();
 // The B-D-E call rises from the strings. The flute takes it over at the second fire.
 const chords=[
   [43,50,55,59,62,69], // Gadd9
   [40,47,55,59,62,66], // Em9
   [36,48,55,59,64,67], // Cmaj7
   [38,50,54,57,62,64], // Dadd9
   [35,47,55,59,62,67], // G/B
   [33,45,52,55,60,64], // Am7
   [42,50,57,62,64,69], // D/F#
   [38,50,55,57,62,67], // Dsus4
   [35,47,54,57,62,66]  // Bm7
 ];
 const form=[0,6,1,2,4,5,7,3,0,6,1,2,4,5,7,3,2,0,5,1,2,8,5,3,0,6,1,2,4,5,7,3];
 const theme=[
   '71 74 76:2 74 71','69:3 66:2 69','67 71 74 71:2 67','64:3 0 67 69',
   '71:2 69 67:2 62','64 67 69 72:2 71','69:2 67 62:3','66:2 64 62:2 0',
   '71 74 76:2 74 71','69:3 66:2 69','67 71 74 76:2 78','79:3 76 74 71',
   '74:2 71 67 69 71','72:2 76 79:2 76','74:3 69 71 67','69:4 0:2',
   '67 72 76 79:2 76','74:3 71:2 67','69 72 76 79:2 81','83:3 79:2 76',
   '79:2 76 72 71 69','71:2 74 78:2 74','76 72 69 67:2 64','66:3 69:2 0',
   '71 74 76:2 74 71','69:3 66:2 69','67 71 74 71:2 67','64:3 0 67 69',
   '71:2 74 79:2 76','72:2 71 69 67 64','62:2 67 69:2 67','66:3 0:3'
 ];
 for(let b=0;b<32;b++){
   const [bass,...c]=chords[form[b]],at=b*3,section=b>>3;
   const rise=b>=6&&b<28,peak=section===2;
   note('nylon',bass,at,2.1,.306,-.11);
   if(rise)note('bass',bass,at,2.12,.196);
   const pattern=b%2?[0,1,3,2,4,1]:[0,2,3,1,2,3];
   for(let j=0;j<6;j++){
     note('nylon',c[pattern[j]],at+j*.5+.015,.98,j%3?.118:.19,-.42);
   }
   if(b>2&&b<30)brush(c.slice(1,4),at-.08,2.91,peak?.158:.096,'bow',.31);
   if(section===0||b>=28){
     line(b,3,theme[b],'nylon',.382,.21);
     line(b,3,theme[b],'glass',.091,.38);
   }else{
     line(b,3,theme[b],'ocarina',peak?.257:.284,.035);
     line(b,3,theme[b],'nylon',.201,.19,-12);
   }
   if([0,4,8,12,16,20,24,28].includes(b)){
     note('glass',c[3]+12,at,2,.069,-.27);
   }
   if(b%4===3)for(let i=0;i<3;i++)
     note('felt',c[(b===31?3-i:i)+1],at+1.52+i*.5,1.05,.193,.38);
   if(rise&&b!==15&&b!==23){
     drum(0,at,.153);
     drum(3,at+1.5,.065,-.36);
     if(peak||section===3){
       drum(0,at+1.5,.121);drum(2,at+1,.064,.38);drum(2,at+2.5,.066,.38);
     }
   }
 }
}
// Circular taps and settled feedback carry the note tails through the loop boundary.
function room(x,y,side,wet){
 let bus=new Float32Array(len);
 for(const ms of [29,37,41,53,61]){
   const size=Math.round(R*ms*(.001+side*.000021));
   const buf=new Float32Array(size);
   let low=0,phase=0;
   for(let j=-2*R;j<len;j++){
     let i=j<0?j+len:j,old=buf[phase];
     low+=.36*(old-low);
     buf[phase]=.67*x[i]+.33*y[i]+.759*low;
     if(j>=0)bus[j]+=old*.16;
     if(++phase===size)phase=0;
   }
 }
 for(let ms of [5.1,2.7,1.67]){
   const size=Math.floor(ms*R*(.001+side*.000036)),buf=new Float32Array(size);
   let phase=0;
   for(let j=-R;j<len;j++){
     let i=j<0?j+len:j,prev=buf[phase],signal=bus[i];
     buf[phase]=signal+.59*prev;
     if(j>=0)bus[j]=prev-.59*buf[phase];
     if(++phase===size)phase=0;
   }
 }
 let delay=Math.round(beat*(side===1?.75:.5)*R);
 for(let j=0;j<len;j++)bus[j]=x[j]+wet*bus[j]+.074*y[(len+j-delay)%len];
 return bus;
}
function wav(name,arr){
 let bytes=arr.length*2;
 let b=Buffer.alloc(44+bytes);
 b.write('RIFF');b.writeUInt32LE(36+bytes,4);b.write('WAVEfmt ',8);b.writeUInt32LE(16,16);
 b.writeUInt16LE(1,20);b.writeUInt16LE(2,22);b.writeUInt32LE(R,24);b.writeUInt32LE(4*R,28);
 b.writeUInt16LE(4,32);b.writeUInt16LE(16,34);b.write('data',36);b.writeUInt32LE(bytes,40);
 Buffer.from(arr.buffer,arr.byteOffset,arr.byteLength).copy(b,44);
 fs.writeFileSync(path.join(dir,name+'.wav'),b);
}
const compare=new Int16Array(4*R*2*15);
// Re-use the same arrangements for the embedded stereo 24 kHz playback bank.
const bank=[],bankOnly=process.argv[3]==='--bank';
function pack(samples){
 const n=Math.floor(samples.length/4);
 const audio=Buffer.alloc(4+n*4);audio.writeInt32LE(n,0);
 for(let j=0;j<n;j++){
   for(let ch=0;ch<2;ch++){
     let pos=j*4+ch;
     let s=samples[pos]*.5+.25*(samples[(pos-2+samples.length)%samples.length]+samples[pos+2]);
     audio.writeInt16LE(Math.round(s),4+j*4+2*ch);
   }
 }
 bank.push(audio);
}
function render(compose,name,wet,number){
 compose();
 let left=room(L,U,-1,wet),right=room(U,L,1,wet);
 let power=0,peak=0;
 for(let i=0;i<len;i++)power+=.5*(left[i]*left[i]+right[i]*right[i]);
 let target=.158/Math.sqrt(power/len);
 let samples=new Int16Array(len*2),outpow=0;
 for(let i=0;i<len;i++){
   let l=.86*Math.tanh(left[i]*target),r=.86*Math.tanh(right[i]*target);
   peak=Math.max(peak,Math.abs(l),Math.abs(r));outpow+=.5*(l*l+r*r);
   samples[i*2]=Math.round(l*32767);samples[i*2+1]=Math.round(r*32767);
 }
 if(bankOnly)pack(samples);else wav(name,samples);
 let begin=Math.round(8*beat*(number===1||number===3?3:4)*R);
 for(let j=0;j<15*R;j++){
   let f=Math.max(0,Math.min(1,j/(.042*R),(14.89*R-j)/(.46*R)));
   for(let c=0;c<2;c++)compare[(number*15*R+j)*2+c]=Math.round(samples[2*(begin+j)+c]*f);
 }
 console.log(name,{seconds:len/R,peakdB:20*Math.log10(peak),rmsdB:10*Math.log10(outpow/len)});
}
render(forest,'01-Sunlit-Trail',.4,0);
render(lake,'02-Starlit-Lake',.55,1);
render(sunset,'03-Tangerine-Drive',.3,2);
render(campfire,'04-Song-of-Embers',.393,3);
if(bankOnly)fs.writeFileSync(path.join(dir,'Score.pcm'),Buffer.concat(bank));
else wav('00-Compare-60s',compare);
