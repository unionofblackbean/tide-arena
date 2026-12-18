from pathlib import Path
from PIL import Image,ImageChops,ImageDraw
import json,sys
root=Path(__file__).resolve().parent
folder=root/(sys.argv[1] if len(sys.argv)>1 else "review")
def mask(path): return Image.open(path).getchannel('A').point(lambda x:255 if x>127 else 0)
def width(m,y):
 box=m.crop((0,y,m.width,y+1)).getbbox()
 return box[2]-box[0] if box else 0
rows={}
for i in range(17):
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
 rows[f'{i:02}']=dict(iou=score,width_diff=diffs,max_diff=max(map(abs,diffs)),ref=a.getbbox(),render=b.getbbox())
 if i==0:
  # 00 号已重建为潮团：旧奶蛙原画只作历史对照，IoU 是"新旧差异"而非还原度。
  # 本机无 PIL，实际重测与 00_diff.png 由 QA/silhouette00.gd（Godot Image）生成。
  rows['00'].update(ref_kind='历史参考（旧奶蛙原画）')
 print(i,score,diffs)
 img=Image.new("RGB",a.size,"#162648")
 img.paste("#ff6a56",mask=a);img.paste("#2bbbff",mask=b);img.paste("#d0ddeb",mask=both)
 img.save(folder/f"{i:02}_diff.png")
(folder/'silhouettes.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False),encoding='utf-8')
