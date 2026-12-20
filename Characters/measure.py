from pathlib import Path
from PIL import Image,ImageChops,ImageDraw
import json,sys
root=Path(__file__).resolve().parent
folder=root/(sys.argv[1] if len(sys.argv)>1 else "review")
def mask(path): return Image.open(path).getchannel('A').point(lambda x:255 if x>127 else 0)
def width(m,y):
 box=m.crop((0,y,m.width,y+1)).getbbox()
 return box[2]-box[0] if box else 0
def rect(m):
 l,t,r,b=m.getbbox()
 return [l,t,r-l,b-t]
rows={}
for i in range(22):
 a=mask(root/f'ref/{i:02}.png'); b=mask(folder/f'{i:02}_front.png')
 t,bot=a.getbbox()[1::2]
 height=bot-t
 diffs=[]
 for k in range(10):
  y=t+int(height*(k+.5)/10)
  diffs.append(round((width(b,y)-width(a,y))/height,4))
 both=ImageChops.darker(a,b)
 allpix=ImageChops.lighter(a,b)
 score=round(both.histogram()[255]/allpix.histogram()[255],4)
 rows[f'{i:02}']=dict(iou=score,width_diff=diffs,max_diff=max(map(abs,diffs)),ref=rect(a),render=rect(b))
 if i==0 or i>=17:
  rows[f'{i:02}'].update(ref_kind='2D 选人卡图')
 print(i,score,diffs)
 img=Image.new("RGB",a.size,"#162648")
 img.paste("#ff6a56",mask=a);img.paste("#2bbbff",mask=b);img.paste("#d0ddeb",mask=both)
 img.save(folder/f"{i:02}_diff.png")
(folder/'silhouettes.json').write_text(json.dumps(rows,sort_keys=True,indent=2,ensure_ascii=False),encoding='utf-8')
