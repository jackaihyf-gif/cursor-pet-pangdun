# Normalize reach1/2/3 raw PNGs to align with idle (pangdun.png): 820x1080, same foot baseline.
# Place source files in assets/: reach1_raw.png, reach2_raw.png, reach3_raw.png
# Output: %USERPROFILE%\.cursor\cursor-pet\pangdun_reach1.png .. reach3.png
Add-Type -AssemblyName System.Drawing
$petDir = Join-Path $env:USERPROFILE '.cursor\cursor-pet'
$assets = 'C:\Users\18620\.cursor\projects\d-Cursor-projects\assets'

$code = @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Collections.Generic;
public static class ReachNorm {
  static Bitmap To32(string path){
    Bitmap s=new Bitmap(path); Bitmap b=new Bitmap(s.Width,s.Height,PixelFormat.Format32bppArgb);
    using(Graphics g=Graphics.FromImage(b)) g.DrawImage(s,0,0,s.Width,s.Height); s.Dispose(); return b;
  }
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
  static int[] Bbox(Bitmap b){
    int w=b.Width,h=b.Height; BitmapData d=b.LockBits(new Rectangle(0,0,w,h),ImageLockMode.ReadOnly,PixelFormat.Format32bppArgb);
    int stride=d.Stride;int bytes=Math.Abs(stride)*h;byte[] px=new byte[bytes];
    System.Runtime.InteropServices.Marshal.Copy(d.Scan0,px,0,bytes); b.UnlockBits(d);
    int mnx=w,mny=h,mxx=0,mxy=0;
    for(int y=0;y<h;y++)for(int x=0;x<w;x++){ if(px[y*stride+x*4+3]>30){ if(x<mnx)mnx=x; if(x>mxx)mxx=x; if(y<mny)mny=y; if(y>mxy)mxy=y; } }
    return new int[]{mnx,mny,mxx,mxy};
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
  public static void RunOne(string petDir,string assets,string rawName,string outName){
    string sep=System.IO.Path.DirectorySeparatorChar.ToString();
    string rawPath=assets+sep+rawName;
    if(!System.IO.File.Exists(rawPath)){ Console.WriteLine("SKIP missing: "+rawPath); return; }
    Bitmap idle=To32(petDir+sep+"pangdun.png");
    int[] ib=Bbox(idle);
    int idleBottom=ib[3], idleH=ib[3]-ib[1]+1, idleCx=(ib[0]+ib[2])/2;
    idle.Dispose();
    Bitmap fr=To32(rawPath); ZeroWhite(fr,232);
    int[] fb=Bbox(fr); int fw=fb[2]-fb[0]+1, fh=fb[3]-fb[1]+1;
    double sc=(double)idleH/fh;
    Bitmap outb=Place(fr,fb[0],fb[1],fw,fh,sc,820,1080,idleCx,idleBottom);
    outb.Save(petDir+sep+outName,ImageFormat.Png); outb.Dispose(); fr.Dispose();
    Console.WriteLine("OK "+outName+" <- "+rawName+" scale="+sc.ToString("0.000"));
  }
}
'@
Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing
[ReachNorm]::RunOne($petDir, $assets, 'reach1_raw.png', 'pangdun_reach1.png')
[ReachNorm]::RunOne($petDir, $assets, 'reach2_raw.png', 'pangdun_reach2.png')
[ReachNorm]::RunOne($petDir, $assets, 'reach3_raw.png', 'pangdun_reach3.png')
Write-Output 'Done. Restart the pet to load new reach frames.'
