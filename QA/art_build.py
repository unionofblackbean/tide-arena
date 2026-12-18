"""Draw the Tide Arena roster. Run python QA/art_build.py from project root."""
import math,sys
from PIL import Image,ImageDraw,ImageFont,ImageColor
from pathlib import Path
from math import pi,cos,sin
out=Path("Arena/art")
out.mkdir(exist_ok=True)
S=6;R=3;M=56
K='#131D3A';W='#FFF9EF';P='#FFD8B6';L='#9AF7FF';G='#FFCB3C';F='#FF4762';O='#fc8632'
def mix(c,t,d=.45):
 a,b=[ImageColor.getrgb(i) for i in [c,t]]
 return '#%02x%02x%02x'%tuple(round(x*(1-d)+y*d) for x,y in zip(a,b))
def dk(c,t=.4):return mix(c,K,t)
def lt(c,t=.45):return mix(c,W,t)
def pt(x,y):return (round((x+M)*S),round((y+M)*S))
def pts(*a):return [pt(x,y) for x,y in zip(a[::2],a[1::2])]
def e(x,y,w,h,c,b=0,k=K):
 d.ellipse(pts(x-w,y-h,x+w,y+h),c,k,round(b*S))
def o(x,y,r,c,b=0,k=K):e(x,y,r,r,c,b,k)
def rect(x,y,w,h,c,b=0,r=2,k=K):
 d.rounded_rectangle(pts(x-w/2,y-h/2,x+w/2,y+h/2),round(S*r),c,k,round(b*S))
def line(c,t,*a):
 d.line(pts(*a),c,round(t*S),joint='curve')
 for x,y in zip(a[::2],a[1::2]):o(x,y,t/2,c)
def p(c,b,*a):
 d.polygon(pts(*a),c)
 if b:line(K,b,*a,*a[:2])
def star(x,y,r,c=W,n=4,f=.4,b=0):
 q=[]
 for i in range(2*n):
  a=i*pi/n
  q+=[x+cos(a)*r*(f if i%2 else 1),y+sin(a)*r*(f if i%2 else 1)]
 p(c,b,*q)
def text(x,y,n,s,c=W,k=K,b=.9,font='arialbd.ttf'):
 d.text(pt(x,y),s,c,font=ImageFont.truetype('C:/Windows/Fonts/'+font,round(n*S)),anchor='mm',stroke_width=round(S*b),stroke_fill=k)
# One coordinated palette for coat, ability glow and hair.
colors="""FFCB35 63FFC5 FEE066
8040DD FFB82D 341D32
322A52 C866FF 554074
FFCB2F FF6126 74432F
B8274A FF194C FFD9D6
186464 76FFD4 263F47
2387E7 FFB44A EF8C33
F2F2E7 36C6D9 F9E5BC
C72A42 7BFFFF 6B305B
6AB3D9 E5F8A7 9692A5
3B5C9B A7EB50 CE783B
A53636 FFAF13 FDF1DE
244883 4DD9FC 244668
FF729C FF58DB FFBCD8
8174E1 8BE9FF F1EDFF
7794DC C8BDF9 B2BEF1
263C52 7BF1C2 506785""".splitlines()
def create():
 global d,img
 img=Image.new('RGBA',(S*M*2,)*2)
 d=ImageDraw.Draw(img)
saved=[]
def keep(i):
 if not img.getbbox():o(0,0,.8,K)
 pic=img.resize((2*M*R,)*2,Image.Resampling.LANCZOS)
 x,y,r,b=pic.getbbox()
 saved.append((h,i,pic.crop((x,y,r,b)),x-M*R,y-M*R))
def face(skin,iris,eyes=True):
 rect(2,1,46,34,skin,2.5,15)
 if eyes:
  for x in [-6,12]:
   e(x,4,3.5,6,K)
   e(x,5.5,2,2.8,iris)
   o(x-1,1.5,1.2,W)
   e(x+(-6 if x<0 else 6),9,3,1.5,mix(skin,F,.5))
def hair(color):
 p(color,2,-23,15,-27,0,-24,-12,-18,-18,-6,-21,5,-20,16,-18,24,-11,27,1,23,13,20,1,14,-6,8,-2,2,0,4,-6,-4,-1,-15,2,-12,-3,-18,0,-19,13)
 line(lt(color),2,-16,-10,-11,-13,-5,-14)
def visor(tint):
 rect(3,4,44,15,K,0,7)
 for x in [-6,12]:
  rect(x,4,5,9,tint,0,2)
  o(x-.6,1.5,1,W)
def orb(x,y,r,col):
 o(x,y,r,col,2.2)
 e(x-1,y-1,r*.72,r*.68,lt(col,.3))
 e(x-2,y-r*.45,r*.38,r*.15,W)
def ball(x,y,r):
 orb(x,y,r,O)
 line(K,1.6,x-r,y,x+r,y)
 line(K,1.6,x-r*.5,y-r*.85,x+r*.5,y+r*.85)
 for s in [-1,1]:
  line(K,1.2,x+s*r*.82,y-r*.5,x+s*r*.45,y,x+s*r*.82,y+r*.5)
def blade(x,y,l,c):
 p(c,2,x-5,y,x-4,y-l+9,x+4,y-l,x+5,y)
 p(W,0,x-2,y-3,x-2,y-l+10,x+2,y-l+5)
 rect(x,y,17,6,G,2)
def helicopter():
 line(K,7,-39,-9,-27,-1,0,4)
 line(a,3,-39,-9,-27,-1,0,4)
 rect(-36,-6,9,18,K,2)
 line(K,4,-12,10,-12,17,13,17,18,12)
 rect(0,1,54,26,'#596384',3,13)
 rect(13,-1,22,16,'#50D8FF',2,7)
 line(W,2,9,-5,14,-5,18,-2)
 rect(-11,7,27,11,K,0,4)
 for x in [-17,-10,-3]:o(x,7,2.4,O)
 line(K,5,0,-12,0,-18)
 o(0,-17,5,a,2)
def head():
 if h==0:
  for x in [-14,14]:
   o(x,-13,12,c,2.5)
  rect(0,0,57,39,c,2.5,18)
  rect(0,-12,40,10,c)
  for x in [-13,15]:
   o(x,-11,9,c)
   e(x+2,-9,4,6,K)
   o(x+3,-11,1.8,W)
   e(x*1.35,3,4,2,'#F98753')
  e(2,9,15,8,'#FFF8B6')
  line(K,2,-9,4,-6,7,1,8,9,7,12,4)
  o(0,0,1,K);o(4,0,1,K)
 elif h==1:
  o(-22,3,6,'#975232',2)
  face('#985538',G,False)
  rect(0,-11,47,22,'#241F3B',2,9)
  for x in range(-17,20,8):o(x,-19,6,'#241F3B',1.2)
  rect(0,-8,52,9,G,2,4)
  star(4,-8,4,c)
  visor(a)
  line(K,1.6,4,13,9,12)
 elif h==2:
  rect(0,-1,50,37,c,2.5)
  for x,y in [(-18,-10),(13,10),(7,-11),(-8,12)]:
   rect(x,y,5,5,f)
  for x in [-9,12]:
   rect(x,1,16,6,a,0,0)
   rect(x,1,5,7,W,0,0)
  for s in [-1,1]:
   p(c,2,s*15,-15,s*28,-27,s*26,-9)
   line(a,1.8,s*21,-15,s*24,-18)
 elif h==3:
  p(c,2.6,-28,9,-21,-12,1,-27,8,-24,24,-6,29,11,8,18,-12,18)
  e(3,4,22,15,K)
  for x in [-5,12]:rect(x,7,3,6,G)
  p(f,0,-14,4,-9,-4,3,-9,16,-4,19,3,11,0,8,4,1,-2,-7,4,-7,1)
  line(lt(c),2.5,-18,-10,0,-22,4,-22)
 elif h==5:
  rect(-2,-1,55,43,c,3,18)
  face(P,a)
  hair(f)
  line(K,1.7,-17,3,24,3)
  for x in [-6,12]:
   rect(x,4,16,12,None,1.5,4)
   line(L,1.6,x+1,0,x+5,5)
  for s in [-1,1]:
   p(c,2,15*s,-10,19*s,-25,24*s,-28,24*s,-9)
   o(s*22,-7,10,'#B9B4AC',2)
   line('#564A54',2,s*20,-1,s*16,-7,s*21,-13,s*27,-9,s*25,-5,s*22,-6)
  rect(-22,7,10,21,f,2,4)
 elif h in [6,7]:
  for s in [-1,1]:
   p(f,2,s*24,1,s*22,-22,s*7,-11)
   p('#FF9A9E',0,s*20,-6,s*20,-16,s*12,-9)
  rect(0,1,50,35,f,2.3,16)
  for x in [-6,1,8]:p(dk(f,.23),0,x-2,-15,x+2,-15,x,-8)
  e(3,9,11,8,W)
  for x in [-8,13]:
   e(x,1,3,4,K)
   o(x+1,0,1,W)
  for s in [-1,1]:
   line(K,1.4,3,8,3+3*s,11,3+6*s,9)
   line(K,1.3,s*18,6,s*28,4)
   line(K,1.3,s*18,8,s*27,10)
  p('#D35662',0,0,6,6,6,3,9)
  if h==6:
   p(c,2,-22,-12,-16,-22,2,-24,15,-20,24,-11)
   rect(4,-12,50,8,c,2,4);star(8,-17,5,a)
 elif h==9:
  p(f,2.8,-25,14,-27,-8,-16,-20,5,-23,19,-15,26,5,22,17,-6,19)
  p(lt(f),0,-22,-9,-16,-17,5,-20,11,-16,-7,-10)
  p(dk(f),0,-24,11,-24,-4,-14,3,-10,16)
  for x,y in [(-5,-8),(3,-7),(9,-9),(-5,1),(5,2),(16,1),(2,10),(12,10)]:o(x,y,3.2,K)
 elif h==10:
  face(P,'#45659A')
  hair(f)
  line(dk(f),2,-11,-2,-4,0)
  line(dk(f),2,9,-1,17,-4)
  line('#944337',2,0,11,3,10,9,11)
  line(f,3,-16,7,-11,14,-2,18,9,18,15,15,20,9)
 elif h==11:
  o(22,0,13,W,2.5);o(22,0,8,K)
  rect(0,0,46,37,W,2.5,12)
  e(0,-14,23,8,W,2.3)
  e(0,-14,19,5,'#733523',1.3)
  p(a,0,-14,-13,2,-30,-1,-21,10,-22,3,-14)
  for s in [-1,1]:
   p(K,0,2+17*s,-5,2+2*s,1,2+4*s,8,2+14*s,8)
   p(a,0,2+14*s,-2,2+5*s,2,2+7*s,6,2+12*s,5)
  p('#E33C46',2,-22,6,4,11,21,6,18,16,3,23,-20,16)
 elif h==15:
  e(0,8,33,15,W,2.5)
  e(0,-1,30,20,c,2.5)
  for x in [-16,-5,6,17]:
   line(dk(c),1,x-5,-11,x,-1,x+1,12)
  for y in [-10,-2,7]:line(dk(c),1,-22,y+3,0,y-2,21,y)
  for x in [-7,11]:line(K,2.5,x-4,4,x,6,x+4,4)
  text(21,-19,13,'Z')
  text(30,-26,10,'z')
 else:
  face(P,a)
  hair(f)
  if h==4:
   for s in [-1,1]:
    p(a,1.9,s*10,-16,s*15,-29,s*19,-13)
    line('#8A2440',1.6,s*9,-1,s*15,-3)
   star(-16,-8,4,G)
  elif h==8:
   p(c,2,-23,-11,-15,-20,3,-25,20,-24,26,-14,9,-16,19,-9)
   o(26,-13,7,W,2)
   rect(-2,-12,46,9,W,1.8,4);star(-12,-12,5,a)
  elif h==12:
   p(c,2,-23,1,-11,8,3,10,17,6,23,1,20,14,5,21,-15,15)
   line(a,1.5,-11,10,0,15,11,12)
   for s in [-1,1]:
    p(a,1.8,s*10,-11,s*23,-27,s*21,-14,s*29,-16,s*16,-7)
  elif h==13:
   rect(2,3,47,13,K,0,4)
   for x in [-13,-7,-1,8,14]:
    line(a,1.8,x,0,x+3,3,x,6)
   e(0,-16,23,8,K)
   rect(8,-11,39,5,c,1.6)
   star(1,-16,5,W,5)
   rect(6,13,7,3,K)
  elif h==14:
   p(c,2,-19,-9,-30,-21,-28,-10,-23,-6,-30,2,-19,-1,-16,-6)
   o(-20,-7,3.7,W,1.5)
   o(3,12,3,'#FF7965')
   star(23,-14,5,G)
  elif h==16:
   rect(-2,-19,38,11,c,2)
   rect(-3,-25,30,14,c,2,4)
   rect(-2,-20,33,5,a)
   rect(-2,-15,51,5,K)
   o(12,3,8,None,2,G)
   line(G,1.2,20,4,24,8,22,14)
   p(c,1.5,-19,6,1,11,23,6,15,17,2,20,-16,16)
def coat():
 if h==15:
  rect(0,0,39,24,lt(c),2.5,7)
  for x in range(-11,16,9):line(c,1,x,-8,x+3,8)
  return
 if h in [4,5,8,12,14,16]:
  p(dk(c),2.5,-11,-12,-21,15,-10,14,-5,11,8,12,21,15,11,-12)
 rect(0,0,32,30,c,2.6,11)
 rect(0,5,26,12,dk(c,.27),0,5)
 if h in [0,6,7]:
  e(0,3,10,10,W)
  if h in [6,7]:rect(0,-5,27,5,dk(c));o(1,-4,5,G,1.7)
 elif h==1:
  line(a,2.4,-13,-7,-12,9)
  line(a,2.4,13,-7,12,9)
  text(0,3,14,'24',a)
 elif h==9:
  for x in [-10,-5,0,5,10]:line(lt(c),1.7,x,-9,x,9)
  rect(1,3,3,5,W)
 elif h==10:
  rect(0,-7,38,9,lt(c,.2),2.1)
  for x in [-9,-4,1,6,11]:rect(x,-7,2,6,c)
 elif h in [2,12,16]:
  line(K,5,-12,-8,0,4,13,-7)
  line(a,2,-12,-8,0,4,13,-7)
  rect(1,9,28,5,K)
  rect(1,9,7,4,G)
 elif h==13:
  line(W,2,-10,-8,-6,5);line(W,2,11,-8,5,5)
  star(1,3,5,K)
 else:
  rect(0,7,30,6,K)
  rect(1,7,8,5,G,1)
  p(W if h not in [4,11] else F,1.5,-15,-10,15,-10,0,2)
  o(1,-1,3,a,1)
def boot():
 rect(-1,-3,11,14,dk(c,.6),2)
 rect(0,2,16,11,dk(c),2,5)
 rect(0,1,12,4,lt(c,.3) if h!=8 else W)
def hand():
 m=[f if h in [6,7] else c,dk(c)][h in [1,2,4,10,11,12]]
 rect(0,-2,17,19,m,2.2,7)
 rect(0,3,17,7,a if h not in [1,10,9] else W,1.7,3)
 rect(1,7,14,10,P if h in [1,4,10,9,14] else dk(m),2,5)
def flame(x,y,r):
 p(O,1.7,x-r,y-r/3,x-0.8*r,y-r*1.6,x-r*.3,y-r,x+.1*r,y-2*r,x+.85*r,y-0.8*r,x+.95*r,y,x+.6*r,y+r*.7,x-.5*r,y+r*.8)
 p(G,0,x-r*.5,y,x+r*.1,y-r,x+.55*r,y+r*.4,x-.3*r,y+.6*r)
def heart(x,y,r,color):
 for dx in [-1,1]:
  o(x+dx*r*.44,y-r*.23,r*.55,color)
 p(color,0,x-r*.94,y,x+r*.94,y,x,y+r)
def lantern(x,y):
 line(K,3,x,y-10,x,y-19)
 rect(x,y,20,24,a,2.5,8)
 rect(x,y,9,19,W)
 rect(x,y+12,18,5,c,1.8)
 rect(x,y-12,18,5,c,1.8)
 star(x,y,7,c,6)
 line(K,4,x,y+15,x,y+22)
 line(G,2,x,y+15,x,y+21)
def weapon():
 if h==0:
  rect(3,0,23,22,c,2.4,8);line(lt(c),3,0,-7,7,-7);o(-4,6,5,lt(c),1.8)
 if h==1:ball(4,-1,11)
 if h==2:
  rect(6,0,22,18,c,2.2)
  for x in [5,10,15]:rect(x,0,4,15,f,1)
  rect(3,-1,10,7,a,1.4)
 if h==3:
  rect(0,0,12,22,F,2.1);rect(0,-9,12,8,'#AFB9DC',1.8);flame(0,-18,6)
 if h==4:
  line(K,3,0,0,12,3,20,-2)
  for x,y in [(3,1),(9,2),(15,1),(20,-2)]:o(x,y,3.2,None,1.4,F)
  blade(20,-3,33,a)
 if h==5:
  line(K,6,-4,10,10,-14)
  line(G,3,-4,10,10,-14)
  p(c,2,5,-14,6,-21,17,-30,15,-15,10,-11)
  o(18,-25,2,a)
 if h==6:
  orb(5,0,11,O)
  for x in [-1,3,7]:line(lt(O),1.7,x,-6,x+4,6)
 if h==7:
  for x in [-4,0,4]:p(W,1.3,x-2,1,x+2,-8,x+2,0)
  o(0,2,8,f,1.7)
  o(1,3,3,'#FF9AAF')
 if h==8:
  rect(11,1,38,9,K,0,4)
  rect(5,0,30,13,c,2)
  rect(16,-1,22,4,a)
  rect(26,0,6,14,W,2)
  rect(6,-9,16,7,K)
  rect(12,-9,4,4,a)
  star(5,0,5,W)
 if h==9:
  rect(0,1,20,27,W,2,2)
  rect(1,-1,20,26,'#297884',2)
  rect(0,-1,12,23,'#FDF4BF')
  for j,q in enumerate('讲界史'):text(0,-9+j*7,7,q,K,K,0,'msyhbd.ttc')
 if h==10:
  rect(5,-4,15,17,K,2)
  rect(5,-4,10,12,a)
  star(5,-4,5,W)
 if h==11:
  o(10,0,7,None,2)
  rect(2,1,16,16,W,2.2,5)
  e(2,-5,8,3,'#984E2C',1.4)
  p(G,0,-3,-6,5,-16,4,-11,8,-12,3,-5)
 if h in [12,16]:
  blade(2,0,38,a)
  line(K,4,2,2,2,8)
  o(2,8,3.5,G,1)
 if h==13:
  rect(7,1,30,14,K,2,4)
  rect(9,0,30,7,c,1.6,4)
  o(19,-1,10,c,2)
  o(19,-1,6,W)
  heart(19,-1,5,F)
  rect(8,9,6,10,K)
 if h==14:lantern(4,0)
 if h==15:star(3,-1,11,G,5,.57,1.8)
def back():
 if h==5:
  for s in [-1,1]:
   p(K,2,0,1,s*20,-13,s*35,-8,s*41,13,s*32,9,s*26,16,s*18,13,s*12,19)
   line(c,1.5,s*12,0,s*23,-6,s*32,7)
 if h in [4,8,14]:
  for s in [-1,1]:
   p(f,2,0,-24,19*s,-18,27*s,-3,25*s,6,33*s,16,18*s,14,11*s,9,3*s,9)
   line(dk(f,.2),2,s*19,-9,s*20,5,s*24,11)
 if h in [6,7]:
  line(K,11,-10,10,-22,12,-33,6,-35,-4)
  line(f,6,-10,10,-22,12,-33,6,-35,-4)
  line(dk(f),5,-31,6,-35,7)
 if h==2:
  for s in [-1,1]:
   rect(s*26,-8,21,16,c,2)
   rect(s*30,-7,19,19,f,2)
   rect(s*30,-7,10,8,a,1.7)
 if h in [12,16]:
  for s in [-1,1]:
   p(K,1,s*14,9,s*32,-19,s*22,5,s*28,10,s*24,13,s*33,19,s*16,16,s*4,10)
   line(a,1.8,s*11,9,s*23,4,s*18,10,s*27,14)
 if h==13:
  rect(-20,0,34,54,K,2.5,6)
  for y in [-12,11]:
   o(-23,y,11,'#4F2B6A',2,c);o(-23,y,6,K);o(-23,y,4,c)
 if h in [3,9,10,11]:
  p(dk(c),2,-5,-12,-36,-4,-27,1,-36,8,-8,6)
  line(lt(c),2,-12,-4,-24,1)
 if h==1:
  rect(-14,0,19,27,K,2);line(a,3,-17,-10,-17,10)
def flair():
 if h==13:
  line(K,5,-1,-2,-5,-10,0,-13,8,-12,16,-6)
  line(c,2.8,-1,-2,-5,-10,0,-13,8,-12,16,-6)
 elif h==7:
  p('#A2F1FF',2.3,-27,-10,0,-5,27,-10,18,6,0,12,-18,6)
  line(W,2,-21,-6,-12,3,0,7)
 elif h==1:helicopter()
 elif h==5:
  rect(-1,-9,8,17,G,2)
  rect(0,-16,20,12,lt(c),2)
  line(K,2,-7,-18,5,-14)
 elif h==2:
  rect(0,0,21,18,f,2)
  rect(1,0,13,6,a,1.7)
 else:star(0,0,6,a)
def claw(x,y,s):
 for i in range(3):
  dx=(i-1)*12+x
  p(W,1.5,dx+9,y-s,dx+3,y-1,dx-8,y+s,dx-5,y)
def shield(x,y,c):
 p(c,2.5,x-20,y-16,x,y-23,x+20,y-16,x+18,y+10,x,y+24,x-18,y+10)
 p(lt(c,.6),0,x,y-19,x+16,y-13,x+14,y+8,x,y+19)
def cat(x,y,r,c):
 p(c,2,x-r,y,x-r,y-r,x,y-r*.5,x+r,y-r,x+r,y)
 e(x,y+r*.1,r*1.06,r*.85,c,2)
 for s in [-1,1]:e(x+s*r*.45,y,r*.12,r*.2,K)
 p(K,0,x-r*.18,y+r*.28,x+r*.18,y+r*.28,x,y+r*.48)
def bolt(x,y,r,color):
 p(color,2,x+r*.15,y-r,x-r*.75,y+r*.12,x-r*.12,y+r*.12,x-r*.4,y+r,x+r*.75,y-r*.22,x+r*.04,y-r*.22)
def arrow(x,y,r,col):
 p(col,2,x-r,y-6,x+r*.15,y-6,x+r*.15,y-14,x+r,y,x+r*.15,y+14,x+r*.15,y+6,x-r,y+6)
def snow():
 for j in range(6):
  w=pi*j/3
  x,y=cos(w),sin(w)
  line(W,4,0,0,x*24,y*24)
  for s in [-1,1]:
   line(W,3,x*13,y*13,x*19+s*y*7,y*19-s*x*7)
 o(0,0,7,a,2)
def icon(i):
 bg=dk(c,.36)
 o(0,0,37,bg,2)
 o(0,0,33,None,1.7,a)
 for j in range(6):
  ang=j*pi/3+h
  p(mix(bg,a,.18),0,0,0,31*cos(ang),31*sin(ang),31*cos(ang+.32),31*sin(ang+.32))
 if h==0:
  if i==0:
   for y in [-8,2,12]:line(W,3,-23,y,-6,y)
   rect(6,1,30,28,c,2,10)
   for x in [-4,2,8,14]:rect(x,-6,9,15,c,1.8,5)
   rect(9,7,19,12,c,2,6)
  elif i==1:
   for x,y in [(-13,4),(13,4),(0,-8)]:
    e(x,y,11,15,W,2);o(x,y+4,5,G)
  else:shield(0,0,a);star(0,0,16,W,4,.39,2)
 if h==1:
  if i==0:ball(0,0,21)
  elif i==1:
   for x,y in [(-14,6),(14,6),(0,-6)]:
    p(W,2,x-6,y+7,x-6,y-7,x,y-17,x+6,y-7,x+6,y+7)
    p(O,1.6,x-5,y+7,x,y+18,x+5,y+7)
    o(x,y,3,F)
  else:helicopter();line(W,3,-18,-17,18,-17)
 if h==2:
  if i==0:
   for x in [-13,13]:
    for y in [-11,11]:
     rect(x,y,20,16,f,1.8,2);rect(x,y,11,6,a,0,0)
  elif i==1:
   for x,col in [(-13,lt(c)),(0,a),(13,W)]:p(col,1.8,x-12,-17,x+1,-17,x+13,0,x+1,17,x-12,17,x,0)
  else:
   o(0,0,20,K,3,a)
   e(0,0,28,8,None,3,W)
   o(0,0,11,K)
   star(-16,-10,7,G)
 if h==3:
  if i==0:flame(0,8,16)
  elif i==1:
   e(0,16,23,7,F,2)
   rect(0,1,19,33,F,2.2,5);rect(0,-12,19,11,W,2)
   flame(3,-16,6)
  else:flame(-11,9,10);flame(10,9,10);bolt(0,0,24,W)
 if h==4:
  if i==0:claw(0,0,20);o(9,14,6,a,1.6)
  elif i==1:
   o(0,0,23,None,3,a);star(0,0,20,a,6,.55,1.6)
   blade(0,12,33,W)
  else:
   o(0,0,22,F,2);o(8,-4,17,K);star(10,-7,12,F,5)
   for x in [-12,0,12]:line(W,2,x,14,x,20)
 if h==5:
  if i==0:
   line(a,8,-20,12,-7,18,9,8,-10,-4,10,-14)
   p(K,2,0,-18,22,-20,15,-3);o(12,-13,3,W)
  elif i==1:
   p(W,2,0,-23,21,-12,21,10,0,23,-21,10,-21,-12)
   p(a,2,0,23,21,10,21,-12,0,0);line(K,2.4,-21,-12,0,0)
  else:
   p(a,2,-26,0,-16,-12,0,-16,16,-12,26,0,14,14,0,17,-14,14)
   o(0,0,13,K);star(0,0,10,W)
 if h==6:
  if i==0:
   orb(0,0,19,O)
   for j in [-10,-3,4]:line(lt(O),3,j,-11,j+9,11)
   line(W,2,-21,12,-14,19,-7,21,15,18,21,9)
  elif i==1:cat(-11,5,13,W);cat(10,-4,14,G)
  else:cat(0,5,20,a);p(G,2,-13,-11,-17,-22,-6,-17,0,-26,6,-17,17,-22,13,-11)
 if h==7:
  if i==0:
   e(0,0,24,17,lt(a),2)
   e(-5,-3,14,9,bg,2)
   star(14,-8,9,W)
  elif i==1:
   o(0,0,21,None,4,a);cat(0,1,12,W);arrow(-4,15,10,G)
  else:claw(0,0,22);star(12,10,11,F)
 if h==8:
  if i==0:
   o(0,0,19,None,3,a)
   for s in [-1,1]:
    line(W,3,0,s*10,0,s*25);line(W,3,s*10,0,s*25,0)
   o(0,0,5,G)
  elif i==1:
   for j in [-1,0,1]:
    line(W,4,-18,j*10,8,j*10)
   bolt(5,0,23,a)
  else:
   rect(0,0,44,33,a,3,3)
   for x in [-13,0,13]:o(x,1,6,F,1.6);star(x,1,4,W)
 if h==9:
  if i==0:
   rect(0,0,35,43,W,2.4,4)
   rect(3,-2,33,39,'#399788',2,4)
   text(2,-1,23,'史',W,K,.9,'msyhbd.ttc')
  elif i==1:
   line(W,6,-15,-15,14,14)
   p(G,2,-6,17,17,17,17,-6)
  else:
   for s in [-1,1]:
    p(f,2,s*13,-16,s*20,-14,s*26,10,s*9,14,s*6,-8)
   arrow(-3,-1,14,W)
 if h==10:
  if i==0:
   for x,j in [(-15,11),(0,16),(15,19)]:e(x,0,8,j,None,3,lt(c) if x<0 else a)
  elif i==1:
   p(W,2,-17,12,-19,22,-11,18,-8,22,4,6,-5,-1)
   e(5,-4,16,18,O,2);e(4,-8,8,5,G)
  else:
   cat(0,7,16,a)
   p(G,1.8,-15,-7,-18,-20,-7,-13,0,-24,7,-13,18,-20,15,-7)
 if h==11:
  if i==0:
   e(-5,0,15,21,'#B0602D',2);line(K,3,-4,-19,-10,-5,-3,4,-5,18);bolt(10,-2,17,G)
  elif i==1:
   for x in [-6,0,6]:
    rect(x,x,36,27,W,2.4);rect(x,x-10,34,5,F,1.3)
   text(6,7,19,'!',K,K,0)
  else:
   p(G,2,-24,18,0,-22,24,18)
   bolt(0,4,13,K)
 if h==12:
  if i==0:blade(0,16,40,a);star(-7,-8,10,W)
  else:
   for s in ([-1,1] if i==2 else [1]):
    line(a if s==1 else G,8,-18*s,16,2*s,17,15*s,4,7*s,-9,-5*s,-10)
    p(a if s==1 else G,2,-4*s,-2,-20*s,-10,-8*s,-17,-11*s,-25,6*s,-17)
    o(-8*s,-12,2.4,K)
 if h==13:
  if i==0:
   for y in [-8,2,12]:line(W,3,-24,y,1,y)
   heart(6,0,17,F)
  elif i==1:heart(0,0,22,a);bolt(1,0,18,W)
  else:
   for r in [22,16,10]:o(0,0,r,None,3,a)
   line(W,5,-23,0,-10,0,-4,-10,4,12,9,0,23,0)
 if h==14:
  if i==0:lantern(0,0)
  elif i==1:snow()
  else:
   p(a,2,-22,-8,-14,-20,12,-23,21,-11,18,16,-10,21,-21,8)
   line(W,3,-17,-7,-10,-16,2,-17);star(3,4,12,W)
 if h==15:
  if i==0:text(0,-1,35,'5%')
  elif i==1:
   o(0,-6,18,W,2)
   p(W,0,-16,-8,-16,21,-8,14,0,22,8,14,16,21,16,-8)
   for x in [-7,7]:e(x,-6,3,6,K)
  else:
   rect(0,0,37,37,W,2.4,8)
   for x,y in [(0,0),(-10,-10),(10,-10),(-10,10),(10,10)]:o(x,y,4,F if x==0 else K)
 if h==16:
  if i==0:
   for j in [-9,9]:blade(j,15,33,a if j<0 else W)
  elif i==1:
   for j in [-8,8]:rect(j,j/2,22,28,a if j>0 else f,2.1,11);rect(j,j/2,17,4,K)
   arrow(0,14,15,G)
  else:
   for y in [-12,0,12]:
    line(lt(f),6,-18,y+4,-8,y-3,10,y+2,17,y-3)
   star(0,0,18,W,4,.32,1.4)
for h,s in enumerate(colors):
 c,a,f=['#'+i for i in s.split()]
 for i,fn in enumerate([head,coat,boot,hand,weapon,back,flair,lambda:icon(0),lambda:icon(1),lambda:icon(2)]):
  create();fn();keep(i)
atlas=Image.new("RGBA",(2048,4096))
rows=[[None]*10 for _ in colors]
x=y=gap=4
bottom=0
for h,i,pic,dx,dy in sorted(saved,key=lambda k:-k[2].height):
 if x+pic.width+gap>atlas.width:x=gap;y=bottom+gap
 rows[h][i]=[x,y,pic.width,pic.height,dx,dy]
 atlas.paste(pic,(x,y))
 x+=pic.width+gap
 bottom=max(y+pic.height,bottom)
assert bottom<4096
atlas=atlas.crop((0,0,2048,bottom+gap))
atlas.save(out/"roster.png")
print('Atlas',atlas.size)
(out/"sheet.gd").write_text("extends RefCounted\n# [src_x,src_y,w,h,pivot_x,pivot_y] at 3 px/unit. Generated by QA/art_build.py.\nconst parts=[\n"+",\n".join(str(r) for r in rows)+"\n]\n")
thumb=Image.new('RGB',(1020,920),'#82AAC6')
for h,i,pic,dx,dy in saved:
 if i>=7:
  thumb.paste(pic.resize((56,56)),(170*(h%6)+56*(i-7),310*(h//6)+210),pic.resize((56,56)))
 elif i==0:
  mini=pic.resize((int(pic.width*.8),int(pic.height*.8)))
  thumb.paste(mini,(170*(h%6)+85+int(dx*.8),310*(h//6)+110+int(dy*.8)),mini)
thumb.save('QA/art_parts.png')
