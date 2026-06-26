# Remove white background (flood-fill from borders, stopped by the dark cartoon
# outline), crop to content, scale, save as pangdun_slipper.png
Add-Type -AssemblyName System.Drawing
$src = 'C:\Users\18620\.cursor\projects\d-Cursor-projects\assets\slipper_raw.png'
$dst = Join-Path $env:USERPROFILE '.cursor\cursor-pet\pangdun_slipper.png'

$code = @'
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.Collections.Generic;
public static class Slip {
  public static void Make(string src, string dst, int targetW, int barrier) {
    Bitmap bmp = new Bitmap(src);
    int w = bmp.Width, h = bmp.Height;
    Bitmap b = new Bitmap(w, h, PixelFormat.Format32bppArgb);
    using (Graphics g = Graphics.FromImage(b)) { g.DrawImage(bmp, 0, 0, w, h); }
    bmp.Dispose();
    BitmapData d = b.LockBits(new Rectangle(0,0,w,h), ImageLockMode.ReadWrite, PixelFormat.Format32bppArgb);
    int stride = d.Stride; IntPtr scan0 = d.Scan0; int bytes = Math.Abs(stride)*h;
    byte[] px = new byte[bytes];
    System.Runtime.InteropServices.Marshal.Copy(scan0, px, 0, bytes);
    bool[] bg = new bool[w*h];
    Queue<int> q = new Queue<int>();
    Action<int,int> seed = (x,y) => {
      int idx = y*stride + x*4;
      int bl=px[idx], gr=px[idx+1], re=px[idx+2];
      int lum = (re*30 + gr*59 + bl*11)/100;
      if (lum >= barrier) { int pi=y*w+x; if(!bg[pi]){bg[pi]=true; q.Enqueue(pi);} }
    };
    for (int x=0;x<w;x++){ seed(x,0); seed(x,h-1); }
    for (int y=0;y<h;y++){ seed(0,y); seed(w-1,y); }
    int[] dx={1,-1,0,0}; int[] dy={0,0,1,-1};
    while(q.Count>0){
      int pi=q.Dequeue(); int x=pi%w, y=pi/w;
      for(int k=0;k<4;k++){
        int nx=x+dx[k], ny=y+dy[k];
        if(nx<0||ny<0||nx>=w||ny>=h) continue;
        int npi=ny*w+nx; if(bg[npi]) continue;
        int idx=ny*stride+nx*4; int bl=px[idx],gr=px[idx+1],re=px[idx+2];
        int lum=(re*30+gr*59+bl*11)/100;
        if(lum>=barrier){ bg[npi]=true; q.Enqueue(npi); }
      }
    }
    int minX=w,minY=h,maxX=0,maxY=0;
    for(int y=0;y<h;y++) for(int x=0;x<w;x++){
      int pi=y*w+x; int idx=y*stride+x*4;
      if(bg[pi]){ px[idx+3]=0; }
      else { if(x<minX)minX=x; if(x>maxX)maxX=x; if(y<minY)minY=y; if(y>maxY)maxY=y; }
    }
    System.Runtime.InteropServices.Marshal.Copy(px, 0, scan0, bytes);
    b.UnlockBits(d);
    int cw=maxX-minX+1, ch=maxY-minY+1;
    Bitmap crop = b.Clone(new Rectangle(minX,minY,cw,ch), PixelFormat.Format32bppArgb);
    b.Dispose();
    int tw=targetW, th=(int)Math.Round(ch*((double)tw/cw));
    Bitmap outb = new Bitmap(tw, th, PixelFormat.Format32bppArgb);
    using (Graphics g = Graphics.FromImage(outb)) {
      g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
      g.DrawImage(crop, 0, 0, tw, th);
    }
    crop.Dispose();
    outb.Save(dst, ImageFormat.Png); outb.Dispose();
    Console.WriteLine("saved " + tw + "x" + th);
  }
}
'@
Add-Type -TypeDefinition $code -ReferencedAssemblies System.Drawing
[Slip]::Make($src, $dst, 170, 232)
