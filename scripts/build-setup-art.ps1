# Rebuild the text-free, four-tile setup atlas from the geometric vocabulary
# of Website/demonstration.js. Run with Windows PowerShell. No game assets.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;

public static class SetupAtlas {
    static Color C(string hex) { return ColorTranslator.FromHtml("#"+hex); }
    static void Block(Graphics g,int x,int y,int w,int h,string hex) {
        using (var b = new SolidBrush(C(hex))) g.FillRectangle(b,x,y,w,h);
    }
    static void Panel(Graphics g,int x,int y,int w,int h,string hex) {
        Block(g,x,y,w,h,hex);
        using (var p = new Pen(C("caae72"),1.5f)) g.DrawRectangle(p,x,y,w-1,h-1);
    }
    static void Shape(Graphics g,string hex, bool outline,params int[] coords) {
        var p = new Point[coords.Length/2];
        for (int i=0;i<p.Length;i++) p[i]=new Point(coords[i*2],coords[i*2+1]);
        using (var b = new SolidBrush(C(hex))) g.FillPolygon(b,p);
        if (outline) using(var pen=new Pen(C("d5b875"),2)) g.DrawPolygon(pen,p);
    }
    static void Game(Graphics g,bool hud) {
        using(var gradient=new LinearGradientBrush(new Point(0,0),new Point(0,128),C("294451"),C("1c2c25")))
            g.FillRectangle(gradient,0,0,256,128);
        Shape(g,"46583e",false,0,62,49,40,123,47,187,28,256,54,256,128,0,128);
        Shape(g,"304531",false,0,76,72,55,174,74,256,55,256,128,0,128);
        Shape(g,"806f50",false,10,50,72,41,256,61,256,81,97,55);
        foreach(int x in new[]{28,74,202,241})
            Shape(g,"25352e",false,x-7,0,x+6,0,x+10,47,x-13,46);
        Shape(g,"21332b",false,0,106,61,92,130,114,205,92,256,104,256,128,0,128);
        if (!hud) return;
        using(var p=new Pen(C("eac473"),2)) {
            g.DrawEllipse(p,9,11,13,13);
            g.DrawEllipse(p,218,8,28,28);
            g.DrawPolygon(p,new Point[]{new Point(128,57),new Point(133,63),new Point(128,69),new Point(123,63)});
        }
        Block(g,27,12,38,5,"95a75b"); Block(g,27,20,29,3,"64809a");
        for(int i=0;i<3;i++) Block(g,218,41+6*i,28-4*i,3,"ad965e");
        for(int i=0;i<10;i++) Panel(g,59+i*14,103,12,12,"23332f");
        Block(g,77,119,102,3,"64809a");
    }
    static void Map(Graphics g) {
        Panel(g,1,1,254,126,"17262c");
        Block(g,3,3,250,14,"282822"); Block(g,11,8,48,3,"cfb576");
        Shape(g,"39494a",true,28,62,48,35,80,42,103,25,129,40,123,62,103,74,94,99,62,106,36,88);
        Shape(g,"39494a",true,156,42,184,30,208,45,199,65,221,83,198,107,159,99,147,72);
        Block(g,87,54,6,6,"75dbd0"); Block(g,180,76,6,6,"eac473");
    }
    static void Workspace(Graphics g) {
        Block(g,0,0,256,128,"121c23");
        var saved=g.Save();g.TranslateTransform(6,6);g.ScaleTransform(.54f,.64f);Map(g);g.Restore(saved);
        Panel(g,149,6,48,81,"243038"); Panel(g,202,6,48,81,"243038");
        using(var b=new SolidBrush(C("9b906d")))g.FillEllipse(b,166,21,14,14);
        Shape(g,"9b906d",false,160,41,173,35,186,41,181,59,177,59,180,76,166,76,169,59,165,59);
        for(int x=0;x<3;x++) for(int y=0;y<5;y++)Panel(g,208+13*x,15+13*y,10,10,"121c23");
        Panel(g,6,92,244,31,"1c242b");
        for(int i=0;i<3;i++)Block(g,13,99+i*7,147-i*22,3,i==1?"ab9460":"57878a");
    }
    public static void Build(string png) {
        using(var atlas=new Bitmap(512,256,PixelFormat.Format32bppArgb)) {
            using(var g=Graphics.FromImage(atlas)) {
                g.SmoothingMode=SmoothingMode.AntiAlias;
                for(int i=0;i<4;i++) {
                    g.ResetTransform();g.TranslateTransform((i%2)*256,(i/2)*128);
                    if(i<2) Game(g,i==1);else if(i==2) Map(g);else Workspace(g);
                }
            }
            atlas.Save(png,ImageFormat.Png);
        }
    }
}
'@
[SetupAtlas]::Build((Join-Path $root 'Website/assets/setup-tour.png'))

# Follow the existing Offhand logo's BLP2 DXT5 format. Forever 71619
# displays uncompressed BGRA as noise. Pillow 12 provides the BC3 encoder.
@'
from io import BytesIO
from pathlib import Path
from struct import pack
import sys
from PIL import Image

root = Path(sys.argv[1])
atlas = Image.open(root/'Website/assets/setup-tour.png').convert('RGBA')
assert atlas.size == (512, 256)
def encode(atlas, name):
    count = max(atlas.size).bit_length()
    levels = []
    for i in range(count):
        w, h = max(1, atlas.width >> i), max(1, atlas.height >> i)
        image = atlas.resize((w, h), Image.Resampling.LANCZOS)
        stream = BytesIO()
        image.save(stream, 'DDS', pixel_format='DXT5')
        dds = stream.getvalue()
        assert dds[84:88] == b'DXT5' and len(dds) == 128 + ((w+3)//4)*((h+3)//4)*16
        levels.append(dds[128:])
    offsets = [1172 + sum(map(len, levels[:i])) for i in range(count)]
    header = pack('<4sI4B34I', b'BLP2', 1, 2, 8, 7, 1, *atlas.size,
                  *(offsets+[0]*(16-count)), *([len(level) for level in levels]+[0]*(16-count)))
    data = header + bytes(1024) + b''.join(levels)
    decoded = Image.open(BytesIO(data))
    decoded.load()
    assert decoded.size == atlas.size
    (root/'Media'/name).write_bytes(data)

encode(atlas, 'SetupTour.blp')
# Use a texture rather than a Unicode symbol so the arrow works with every
# client font. Draw large, then antialias the edges at the target size.
from PIL import ImageDraw
icon = Image.new('RGBA', (256, 256), (255, 255, 255, 0))
draw = ImageDraw.Draw(icon)
draw.arc((30, 30, 226, 226), start=266, end=530, fill='white', width=30)
draw.polygon([(66, 47), (141, 2), (141, 94)], fill='white')
encode(icon.resize((64, 64), Image.Resampling.LANCZOS), 'SetupReplay.blp')
'@ | python - $root
if ($LASTEXITCODE -ne 0) { throw 'Could not encode the setup artwork.' }
