using System;
using System.Collections.Generic;
using System.Drawing;
partial class Grove {
 // Keep a short interpolation interval so individual network frames don't snap the wrists.
 static void UpdatePeers(List<Peer> incoming){
 foreach(Peer n in incoming)foreach(Peer p in peers)if(n.id==p.id){
 n.shownRun=p.shownRun;n.shownLeft=p.shownLeft;n.shownRight=p.shownRight;n.shownStride=p.shownStride;
 break;
 }
 peers=incoming;
 }
 static void Interpolate(double dt){
 float k=(float)(1-Math.Exp(-dt*33));
 foreach(Peer p in peers){
 p.shownRun+=(p.run-p.shownRun)*k;p.shownLeft+=(p.left-p.shownLeft)*k;p.shownRight+=(p.right-p.shownRight)*k;p.shownStride+=(p.stride-p.shownStride)*k;
 }}
}
