#!/usr/bin/env python3
"""Generate 1024x1024 app icon (stdlib only): dark night gradient, moon + steps bars."""
import math, struct, zlib, os
W=H=1024
rows=[]
for y in range(H):
    row=bytearray()
    t=y/H
    for x in range(W):
        # vertical gradient deep navy -> indigo
        r=int(10+30*t); g=int(16+24*t); b=int(48+70*t)
        # moon: circle minus offset circle (crescent), center upper area
        dx,dy=x-512,y-400
        d1=math.hypot(dx,dy); d2=math.hypot(x-620,y-340)
        if d1<230 and d2>200:
            r,g,b=250,214,120
        # stars
        if (x*73856093 ^ y*19349663) % 9973 < 3 and y<650:
            r,g,b=220,230,255
        # step bars bottom
        bars=[(180,760),(330,700),(480,640),(630,580)]
        for bx,top in bars:
            if bx<=x<bx+110 and top<=y<880:
                r,g,b=64,196,255
        row+=bytes((r,g,b))
    rows.append(b'\x00'+bytes(row))
raw=b''.join(rows)
def chunk(typ,data):
    c=struct.pack('>I',len(data))+typ+data
    return c+struct.pack('>I',zlib.crc32(typ+data)&0xffffffff)
png=b'\x89PNG\r\n\x1a\n'
png+=chunk(b'IHDR',struct.pack('>IIBBBBB',W,H,8,2,0,0,0))
png+=chunk(b'IDAT',zlib.compress(raw,6))
png+=chunk(b'IEND',b'')
out=os.path.join(os.path.dirname(__file__),'..','SleepSteps','Assets.xcassets','AppIcon.appiconset','icon-1024.png')
os.makedirs(os.path.dirname(out),exist_ok=True)
open(out,'wb').write(png)
print('wrote',out,len(png))
