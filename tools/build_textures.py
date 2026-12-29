"""Original seeded seamless environmental textures (Pillow)."""
from PIL import Image,ImageDraw,ImageFilter
import random, math
from pathlib import Path
random.seed(711)
out=Path(__file__).parent.parent/'assets';out.mkdir(exist_ok=True)
N=512
def grain(im,strength=11):
    pix=im.load()
    low=Image.new('L',(32,32));low.putdata([random.randrange(75,185) for _ in range(1024)])
    low=low.resize((N,N),Image.Resampling.BICUBIC)
    for y in range(N):
        for x in range(N):
            b=int((low.getpixel((x,y))-128)*.17+random.gauss(0,strength/2))
            pix[x,y]=tuple(max(0,min(255,c+b)) for c in pix[x,y])
    return im
# tile stone pavement, subtly weathered joints
im=Image.new('RGB',(N,N),(134,127,116));d=ImageDraw.Draw(im)
w,h=128,64
for y in range(-1,9):
    for x in range(-1,5):
        a=x*w+(w//2 if y%2 else 0);b=y*h
        col=tuple(int(c+random.randint(-15,15)) for c in (163,154,139))
        d.rounded_rectangle((a+2,b+2,a+w-3,b+h-3),radius=6,fill=col,outline=(148,140,126),width=2)
        d.line((a+6,b+4,a+w-7,b+4),fill=(181,173,158),width=2)
        d.line((a+w-5,b+9,a+w-5,b+h-9),fill=(151,144,133),width=2)
im=grain(im,9);im.save(out/'pavers.jpg',quality=84,optimize=True)
# plaster tile w/ subtle grain and fine old surface cracks
im=Image.new('RGB',(N,N),(225,215,196));d=ImageDraw.Draw(im)
for _ in range(220):
    x=random.randrange(N);y=random.randrange(N);r=random.randrange(1,8)
    d.ellipse((x,y,x+r,y+r),fill=(random.randrange(195,225),random.randrange(183,212),random.randrange(170,200)))
im=grain(im,8);im.save(out/'plaster.jpg',quality=82,optimize=True)
im=Image.new('RGB',(N,N),(100,87,68));d=ImageDraw.Draw(im)
for j in range(8):
    y=j*64;c=random.randint(145,194)
    d.rectangle((0,y+2,511,y+61),fill=(c,int(c*.79),int(c*.56)))
    d.line((0,y+5,511,y+5),fill=(c+20,int(c*.79)+17,int(c*.56)+10),width=2)
    for _ in range(20):
        x=random.randrange(512);yy=random.randrange(y+7,y+59);length=random.randint(20,120)
        d.line((x,yy,x+length,yy+random.randint(-1,1)),fill=(c-13,int(c*.79)-11,int(c*.56)-9))
grain(im,10).save(out/'wood.jpg',quality=84,optimize=True)
# terracotta tiled roofs
im=Image.new('RGB',(N,N),(100,56,44));d=ImageDraw.Draw(im)
for y in range(-1,9):
    for x in range(-1,9):
        a=x*64+(32 if y%2 else 0);b=y*64;v=random.randint(-10,15)
        d.rounded_rectangle((a+1,b+1,a+62,b+63),radius=8,fill=(178+v,94+v,63+v))
        d.line((a+9,b+5,a+9,b+58),fill=(208+v,120+v,86+v),width=4)
        d.line((a+56,b+5,a+56,b+57),fill=(137+v,70+v,51+v),width=3)
grain(im,8).save(out/'roof.jpg',quality=86,optimize=True)
