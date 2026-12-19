from pathlib import Path
import ast
from PIL import Image
atlas=Image.open("Arena/art/roster.png").convert("RGBA")
for i,parts in enumerate(ast.literal_eval(Path("Arena/art/sheet.gd").read_text().split("parts=")[1])):
 if i==0 or i>=17: continue  # gallery.gd registers these against the individual cards
 im=Image.new('RGBA',(480,330))
 def stamp(j,x,z,rot=0,s=1):
  u,v,w,h,a,b=parts[j]
  tile=Image.new("RGBA",(480,330))
  tile.alpha_composite(atlas.crop((u,v,u+w,v+h)).resize((round(w*s),round(h*s)),Image.Resampling.LANCZOS),(round(240+a*s),round(165+b*s)))
  if rot:tile=tile.rotate(-rot*57.29578,Image.Resampling.BICUBIC)
  im.alpha_composite(tile,(round(x*3),135-round(z*3)))
 bob=3 if i in (2,15) else 0
 if i not in (0,15): stamp(5,0,25+bob)
 for k in (-1,1):stamp(2,k*9,7,-k*.06)
 stamp(3,-17,20+bob,.25)
 if i==5:stamp(6,-22,16+bob,-.32)
 stamp(1,0,21+bob)
 stamp(0,0,49+bob)
 if i==13:stamp(6,0,66+bob)
 if i==7:stamp(6,0,27+bob)
 stamp(3,21,18+bob,-.28)
 stamp(4,29 if i in (8,13) else 26,14+bob,.32 if i in (4,9,12,14,16) else 0 if i in (8,13) else .1,.78 if i==7 else 1)
 im.save(f"Characters/ref/{i:02}.png")
 print(i,im.getbbox())
