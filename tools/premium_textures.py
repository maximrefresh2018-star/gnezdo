"""Generate original premium-frontier texture variations from credited CC0 maps."""
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageEnhance
import numpy as np
from pathlib import Path
import random
A=Path(__file__).resolve().parents[1]/'assets';rng=np.random.default_rng(14);random.seed(14)
def recolor(src,target,out,contrast=1.0,source_grain=.65):
 im=Image.open(A/src).convert('RGB').resize((1024,1024));v=np.asarray(im,dtype=np.float32);grey=v.mean(2);grain=(grey-grey.mean())*contrast
 dest=np.array(target)[None,None,:]+grain[:,:,None]*source_grain+(v-grey[:,:,None])*.45
 Image.fromarray(np.uint8(np.clip(dest,0,255))).save(A/out,quality=92)
recolor('aged_wood.jpg',(184,151,116),'premium_trim.jpg',1.10)
recolor('frontier_blue.jpg',(91,125,128),'premium_teal.jpg',1.3)
recolor('frontier_wood.jpg',(166,124,76),'premium_ochre.jpg',1.2)
recolor('frontier_wood.jpg',(121,83,60),'premium_red.jpg',1.25)
recolor('frontier_wall.jpg',(124,110,94),'premium_stone.jpg',1.15)
# Canvas broad folds + micro weave texture.
x,y=np.meshgrid(np.arange(512),np.arange(512));v=12*np.sin(x/512*2*np.pi)+7*np.cos(y/512*6*np.pi)+3*np.cos(x/512*12*np.pi)+rng.normal(0,2.8,x.shape)+2*np.cos(x*2.5)+2*np.cos(y*2.0)
canvas=np.array([167,144,111])+v[:,:,None];Image.fromarray(np.uint8(np.clip(canvas,0,255))).save(A/'premium_canvas.jpg',quality=94)
# Rich burnt-red fabric edged by ochre and ivory band.
v=5*np.sin(x/512*15*np.pi)+3*np.sin(y/512*2*np.pi)+rng.normal(0,1.9,x.shape)
base=np.tile([147,66,38],(512,512,1)).astype('float');base[270:355]=[221,171,106];base[358:375]=[111,72,43];base+=v[:,:,None];Image.fromarray(np.uint8(np.clip(base,0,255))).save(A/'premium_cloth.jpg',quality=94)
# warm window glass w/ reflection gradient and subtle mottling.
x,y=np.meshgrid(np.linspace(-1,1,256),np.linspace(-1,1,256));v=22*np.sin(4*x)+40*(1-np.abs(y))+rng.normal(0,2,x.shape);c=np.array([118,77,37])+v[:,:,None]*[1,.74,.35];Image.fromarray(np.uint8(np.clip(c,0,255))).save(A/'premium_glass.jpg',quality=92)
font='/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
def sign(out,title,small,bg,ratio=3.5):
 W=1536;H=int(W/ratio);im=Image.open(A/'premium_red.jpg').resize((W,H));arr=np.asarray(im).astype(float);arr=arr-arr.mean((0,1))+np.asarray(bg);im=Image.fromarray(np.uint8(np.clip(arr,0,255)));d=ImageDraw.Draw(im)
 c=(217,179,115);shade=(57,31,20);d.rounded_rectangle((28,24,W-28,H-24),radius=34,outline=(105,65,41),width=13);d.rounded_rectangle((46,42,W-46,H-42),radius=26,outline=c,width=3)
 f=ImageFont.truetype(font,int(H*.31));sf=ImageFont.truetype(font,int(H*.13));d.text((W/2+3,H*.58+7),title,anchor='mm',font=f,fill=shade,stroke_width=3);d.text((W/2,H*.58),title,anchor='mm',font=f,fill=c,stroke_width=1,stroke_fill=(237,193,125));d.text((W/2,H*.83),small,anchor='mm',font=sf,fill=c)
 # Original insignia and scroll corners.
 for a in [-1,1]:
  cx=W/2+a*W*.42;cy=H*.52
  d.ellipse((cx-23,cy-23,cx+23,cy+23),outline=c,width=3);d.line((cx-15,cy,cx+15,cy),fill=c,width=4);d.line((cx,cy-15,cx,cy+15),fill=c,width=4)
 cx=W/2;cy=H*.17;d.polygon([(cx,cy-19),(cx+15,cy),(cx,cy+19),(cx-15,cy)],fill=c)
 # weather chips, paint fades (tiny not noisy dithering)
 for i in range(1300):
  x0=random.randint(45,W-45);y0=random.randint(40,H-40);r=random.randint(1,3);old=im.getpixel((x0,y0));d.line((x0,y0,x0+r*2,y0),fill=tuple(int(a*.81) for a in old),width=1)
 im.save(A/out,quality=95)
sign('premium_saloon_sign.jpg','COPPER SALOON','CROSSING   •   SINCE 1887',(100,53,35),4.16)
sign('premium_trade_sign.jpg','TRADING GOODS','GENERAL MERCHANDISE',(89,65,43),5.20)
sign('premium_hotel_sign.jpg','RED ROCK HOTEL','ROOMS   •   MEALS',(78,54,44),5.20)

# Original close ground grading derived from the CC0 sand
im=Image.open(A/'frontier_sand.jpg').convert('RGB').resize((1024,1024));v=np.asarray(im,dtype=np.float32);grey=v.mean(2)
out=np.array([174,128,85])+(grey-grey.mean())[:,:,None]*1.40+rng.normal(0,.9,grey.shape)[:,:,None]
Image.fromarray(np.uint8(np.clip(out,0,255))).save(A/'premium_sand.jpg',quality=92)
# Artwork for a deeply-shadowed recessed saloon entrance, lit shelving.
W,H=512,640
im=Image.new('RGB',(W,H),(43,23,14));d=ImageDraw.Draw(im)
for y in range(H):
    t=y/H; d.line((0,y,W,y),fill=(int(24+35*t),int(15+19*t),int(12+6*t)))
for x in range(30,W,58):d.rectangle((x,0,x+2,H),fill=(23,14,11))
for y in [100,206,315]:
    d.rectangle((46,y,466,y+14),fill=(91,50,24));d.rectangle((46,y+12,466,y+22),fill=(35,19,11))
    for i in range(12):
        xx=59+i*34+random.randint(-5,5);hh=random.randint(31,65)
        co=random.choice([(100,68,32),(58,71,39),(126,75,32),(70,49,29),(108,91,48)])
        d.rounded_rectangle((xx,y-hh,xx+16,y-4),radius=4,fill=co)
        d.rectangle((xx+5,y-hh-12,xx+11,y-hh+4),fill=(89,66,38))
        d.rectangle((xx+2,y-26,xx+14,y-17),fill=(146,113,62))
d.rectangle((0,377,W,394),fill=(133,76,35));d.rectangle((0,391,W,498),fill=(75,42,23))
for x in [30,155,280,405]:
    d.rectangle((x,412,x+90,480),outline=(115,65,32),width=5)
d.ellipse((185,35,325,102),fill=(121,57,19));d.ellipse((214,49,300,92),fill=(202,112,42))
# soft vignette to preserve believable interior depth
v=np.asarray(im,dtype=np.float32);xx,yy=np.meshgrid(np.linspace(-1,1,W),np.linspace(-1,1,H));v*=np.clip(1-.32*xx*xx-.26*yy*yy,.4,1)[:,:,None];Image.fromarray(np.uint8(v)).save(A/'premium_interior.jpg',quality=94)
