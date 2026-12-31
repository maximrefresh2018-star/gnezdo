"""Original cosmetic textile atlas for the first-person clothing.

The two sleeve islands of the credited continuous arm mesh lie around
u=.72..1, v=.30..60 and .65..95; glove islands are u=.36..70. The
material boundaries already define the cuffs. Draw panel stitching in UV
space, add restrained cloth weave and fold highlights, then derive a
matching tangent-space relief. No topology or pose changes.
Uses only the Python standard library on either Unity builder.
"""
import math
import struct
import zlib
from pathlib import Path

SIZE = 1024

def png(path, data):
    def chunk(tag, b):
        return struct.pack('>I', len(b))+tag+b+struct.pack('>I', zlib.crc32(tag+b)&0xffffffff)
    rows = b''.join(b'\0'+data[y*SIZE*3:(y+1)*SIZE*3] for y in range(SIZE))
    Path(path).write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',SIZE,SIZE,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(rows,6))+chunk(b'IEND',b''))

def bake(color_path, normal_path):
    colors=bytearray()
    heights=[]
    for y in range(SIZE):
        v=(y+.5)/SIZE
        for x in range(SIZE):
            u=(x+.5)/SIZE
            # Restrained crosshatched woven textile, not coarse checkerboard.
            weave=.5*math.sin(x*math.pi/2)*math.cos(y*math.pi/3)+.2*math.cos((x+y)*math.pi/3)
            broad=.45*math.sin(x*.057+y*.024)+.34*math.sin(x*.025-y*.075)
            fatigue=.18*math.sin(x*.151-y*.063)
            tone=191+12*broad+7*weave+5*fatigue
            height=.07*weave+.035*broad
            if u>.71:
                # Two UV islands mirrored along the wrist at v=.60/.65.
                along=(.60-v) if v<.625 else (v-.65)
                seam=.855+.030*math.sin(along*6.8)+.06*along
                ds=abs(u-seam)
                fold=math.exp(-((ds-.010)/.006)**2)-.58*math.exp(-((ds-.022)/.010)**2)
                ridge=math.exp(-(ds/.0048)**2)
                stitch=math.exp(-((ds-.007)/.0019)**2)*(1 if int(v*280)%3!=0 else .22)
                wrinkle=math.sin(along*108+5.0*u)*math.exp(-max(0,along)*6)
                # Uneven crosswise folds around the wrist and elbow.
                # Broad highlights and narrow occluded creases read as fabric
                # at mobile screen size, unlike subpixel-only weave.
                drift=.018*math.sin(15*u+along*22)+.008*math.cos(27*u)
                folds=0.
                for center,weight in ((.086,.95),(.132,.67),(.208,.82),(.267,.60)):
                    d=along-center-drift
                    folds+=weight*(math.exp(-((d+.008)/.012)**2)-.82*math.exp(-((d-.004)/.007)**2))
                tone+=22*folds
                height+=.26*folds
                # A broad woven wrist band follows each island near the
                # cuff. Two softly embossed seam rows catch light in closeup.
                band=math.exp(-((along-.048)/.022)**4)
                rim=math.exp(-((along-.023)/.0038)**2)+math.exp(-((along-.074)/.0038)**2)
                thread=rim*(.25+.75*(1 if int(u*310)%3!=0 else .18))
                tone+=8*fold-19*ridge+34*stitch+7*wrinkle-28*band+27*thread
                height+=.13*fold-.08*ridge+.13*stitch+.055*wrinkle+.065*band+.09*thread
            else:
                # Existing glove fingers/palms receive a finer abrasion grain.
                grain=.35*math.cos(x*.94+y*.71)+.3*math.sin(x*.63-y*.28)
                tone+=5*grain
                height+=.035*grain
            gray=max(82,min(239,round(tone)))
            colors.extend((gray,gray,gray));heights.append(height)
    normals=bytearray()
    for y in range(SIZE):
        for x in range(SIZE):
            xm=max(0,x-1);xp=min(SIZE-1,x+1)
            ym=max(0,y-1);yp=min(SIZE-1,y+1)
            nx=-(heights[y*SIZE+xp]-heights[y*SIZE+xm])*.75
            ny=(heights[yp*SIZE+x]-heights[ym*SIZE+x])*.75
            length=math.sqrt(nx*nx+ny*ny+1)
            normals.extend(round((a/length*.5+.5)*255) for a in (nx,ny,1))
    png(color_path,colors);png(normal_path,normals)
