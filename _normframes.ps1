# Normalize new frames to align with existing sitting frames (820x1080).
#  - pangdun_hold.png : dog holding slipper, dog scaled+placed to match idle dog
#  - pangdun_walk1/2.png : side-view walk pair, common scale + shared feet baseline
Add-Type -AssemblyName System.Drawing
$petDir = Join-Path $env:USERPROFILE '.cursor\cursor-pet'
$assets = 'C:\Users\18620\.cursor\projects\d-Cursor-projects\assets'

$code = @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Collections.Generic;
public static class FrameNorm {
  static Bitmap To32(string path){
    Bitmap s=new Bitmap(path); Bitmap b=new Bitmap(s.Width,s.Height,PixelFormat.Format32bppArgb);
    using(Graphics g=Graphics.FromImage(b)) g.DrawImage(s,0,0,s.Width,s.Height); s.Dispose(); return b;
  }
  // Flood-fill near-white background from the borders, set alpha 0. Stopped by dark outline.
  static void ZeroWhite(Bitmap b,int barrier){
    int w=b.Width,h=b.Height; BitmapData d=b.LockBits(new Rectangle(0,0,w,h),ImageLockMode.ReadWrite,PixelFormat.Format32bppArgb);
    int stride=d.Stride; int bytes=Math.Abs(stride)*h; byte[] px=new byte[bytes];
    System.Runtime.InteropServices.Marshal.Copy(d.Scan0,px,0,bytes);
    bool[] bg=new bool[w*h]; Queue<int> q=new Queue<int>();
    Action<int,int> seed=(x,y)=>{ int i=y*stride+x*4; int lum=(px[i+2]*30+px[i+1]*59+px[i]*11)/100; if(lum>=barrier){int pi=y*w+x; if(!bg[pi]){bg[pi]=true;q.Enqueue(pi);}} };
    for(int x=0;x<w;x++){seed(x,0);seed(x,h-1);} for(int y=0;y<h;y++){seed(0,y);seed(w-1,y);}
    int[] dx={1,-1,0,0},dy={0,0,1,-1};
    while(q.Count>0){int pi=q.Dequeue();int x=pi%w,y=pi/w; for(int k=0;k<4;k++){int nx=x+dx[k],ny=y+dy[k]; if(nx<0||ny<0||nx>=w||ny>=h)continue; int np=ny*w+nx; if(bg[np])continue; int i=ny*stride+nx*4; int lum=(px[i+2]*30+px[i+1]*59+px[i]*11)/100; if(lum>=barrier){bg[np]=true;q.Enqueue(np);}}}
    for(int y=0;y<h;y++)for(int x=0;x<w;x++){ if(bg[y*w+x]) px[y*stride+x*4+3]=0; }
    System.Runtime.InteropServices.Marshal.Copy(px,0,d.Scan0,bytes); b.UnlockBits(d);
  }
  // bbox of alpha>30 within x range [x0,x1)
  static int[] Bbox(Bitmap b,int x0,int x1){
    int w=b.Width,h=b.Height; BitmapData d=b.LockBits(new Rectangle(0,0,w,h),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb);
    int stride=d.Stride;int bytes=Math.Abs(stride)*h;byte[] px=new byte[bytes];
    System.Runtime.InteropServices.Marshal.Copy(d.Scan0,px,0,bytes); b.UnlockBits(d);
    int mnx=x1,mny=h,mxx=0,mxy=0;
    for(int y=0;y<h;y++)for(int x=x0;x<x1;x++){ if(px[y*stride+x*4+3]>30){ if(x<mnx)mnx=x; if(x>mxx)mxx=x; if(y<mny)mny=y; if(y>mxy)mxy=y; } }
    return new int[]{mnx,mny,mxx,mxy};
  }
  // segment a horizontal strip into frame x-ranges by fully-transparent column gaps
  static List<int[]> Segment(Bitmap b,int minRun){
    int w=b.Width,h=b.Height; BitmapData d=b.LockBits(new Rectangle(0,0,w,h),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb);
    int stride=d.Stride;int bytes=Math.Abs(stride)*h;byte[] px=new byte[bytes];
    System.Runtime.InteropServices.Marshal.Copy(d.Scan0,px,0,bytes); b.UnlockBits(d);
    bool[] col=new bool[w];
    for(int x=0;x<w;x++){ for(int y=0;y<h;y++){ if(px[y*stride+x*4+3]>30){col[x]=true;break;} } }
    var runs=new List<int[]>(); int s=-1;
    for(int x=0;x<w;x++){ if(col[x]){ if(s<0)s=x; } else { if(s>=0){ if(x-s>=minRun) runs.Add(new int[]{s,x-1}); s=-1; } } }
    if(s>=0 && w-s>=minRun) runs.Add(new int[]{s,w-1});
    return runs;
  }
  static Bitmap Place(Bitmap src,int sx,int sy,int sw,int sh,double scale,int canvasW,int canvasH,int centerX,int bottomY){
    int nw=(int)Math.Round(sw*scale), nh=(int)Math.Round(sh*scale);
    Bitmap outb=new Bitmap(canvasW,canvasH,PixelFormat.Format32bppArgb);
    using(Graphics g=Graphics.FromImage(outb)){
      g.InterpolationMode=System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
      g.PixelOffsetMode=System.Drawing.Drawing2D.PixelOffsetMode.HighQuality;
      int dx=centerX-nw/2; int dy=bottomY-nh+1;
      g.DrawImage(src,new Rectangle(dx,dy,nw,nh),new Rectangle(sx,sy,sw,sh),GraphicsUnit.Pixel);
    }
    return outb;
  }
  public static void Run(string petDir,string assets){
    string sep=System.IO.Path.DirectorySeparatorChar.ToString();
    // ---- measure idle ----
    Bitmap idle=To32(petDir+sep+"pangdun.png");
    int[] ib=Bbox(idle,0,idle.Width);
    int idleTop=ib[1], idleBottom=ib[3], idleH=ib[3]-ib[1]+1, idleCx=(ib[0]+ib[2])/2;
    int idleW=ib[2]-ib[0]+1;
    Console.WriteLine("idle bbox cx="+idleCx+" top="+idleTop+" bottom="+idleBottom+" H="+idleH+" W="+idleW);
    idle.Dispose();

    // ---- hold ----
    Bitmap hold=To32(assets+sep+"hold_raw.png"); ZeroWhite(hold,232);
    int[] hb=Bbox(hold,0,hold.Width); int hw=hb[2]-hb[0]+1, hh=hb[3]-hb[1]+1;
    double hscale=(double)idleH/hh;
    Console.WriteLine("hold content "+hw+"x"+hh+" scale="+hscale.ToString("0.000")+" newW="+(int)(hw*hscale));
    Bitmap holdOut=Place(hold,hb[0],hb[1],hw,hh,hscale,920,1080,460,idleBottom);
    holdOut.Save(petDir+sep+"pangdun_hold.png",ImageFormat.Png); holdOut.Dispose(); hold.Dispose();
    Console.WriteLine("saved pangdun_hold.png 920x1080");

    // ---- walk cycle (auto-segment N frames from the strip) ----
    Bitmap walk=To32(assets+sep+"bound12_raw.png"); ZeroWhite(walk,232);
    var runs=Segment(walk,30);
    if(runs.Count<2 || runs.Count>16){
      runs=new List<int[]>(); int n=12; int seg=walk.Width/n;
      for(int i=0;i<n;i++){ runs.Add(new int[]{i*seg, (i+1)*seg-1}); }
      Console.WriteLine("gap-detect off ("+runs.Count+") -> even split 12");
    }
    int uMinY=int.MaxValue, uMaxY=0, unionW=0; var fbb=new List<int[]>();
    foreach(var r in runs){ int[] bb=Bbox(walk,r[0],r[1]+1); fbb.Add(bb); if(bb[1]<uMinY)uMinY=bb[1]; if(bb[3]>uMaxY)uMaxY=bb[3]; int fw=bb[2]-bb[0]+1; if(fw>unionW)unionW=fw; }
    int uH=uMaxY-uMinY+1;
    // scale by BODY LENGTH (widest frame -> ~ idle dog width) so low/stretched poses are not over-enlarged
    double targetW = idleW * 1.12; double wscale = targetW / unionW;
    int cw = Math.Max(1180, (int)(targetW)+200); int cx = cw/2;
    for(int i=0;i<runs.Count;i++){
      int[] bb=fbb[i]; int fw=bb[2]-bb[0]+1;
      Bitmap wf=Place(walk,bb[0],uMinY,fw,uH,wscale,cw,1080,cx,idleBottom);
      wf.Save(petDir+sep+"pangdun_walk"+(i+1)+".png",ImageFormat.Png); wf.Dispose();
    }
    walk.Dispose();
    Console.WriteLine("walk frames="+runs.Count+" uH="+uH+" unionW="+unionW+" scale="+wscale.ToString("0.000")+" canvas="+cw+"x1080 dogH="+(int)(uH*wscale));
  }
}
'@
Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing
Remove-Item (Join-Path $petDir 'pangdun_walk*.png') -ErrorAction SilentlyContinue
[FrameNorm]::Run($petDir,$assets)
