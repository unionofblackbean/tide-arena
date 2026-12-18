from pathlib import Path
src=Path('QA/sound_design.py').read_text(encoding='utf-8-sig')
src=src[:src.index('for h in range(17):')]
src=src.replace("    elif e=='a':","""    elif h==17:
        if e=='a':
            fx('air',8700,770,.19)
            fx('glass',2820,1980,.33,.047,.58)
            fx('pop',220,68,.12,.065,.75)
        if e=='e':
            for j in range(4):
                whoosh(.144*j,.69)
                fx('glass',3000+j*80,1950+j*202,.38,.046+.144*j,.51)
        if e=='q':
            punch(.05)
            fx('air',6200,160,1.4,0,.62)
            motif([-17,-12,-5,0,2,7,12],.113,.1)
            fx('glass',1620,1650,.68,.78,.48)
    elif h==18:
        if e=='a':
            for j in range(3):
                fx('chip',1690,348+j*114,.136,.066*j,.42)
                punch(.066*j,.51)
        if e=='e':
            fx('motor',155,548,.34)
            for n in range(4): fx('chip',550+n*188,650+n*188,.1,n*.084,.51)
            punch(.35)
            motif([0,7,12],.066,.38,.36)
        if e=='q':
            fx('motor',124,340,.8)
            for n in range(8):
                fx('buzz',275+n*148,198+n*93,.16,n*.09,.48)
            punch(.8)
            fx('buzz',188,53,.62,.8)
            motif([0,12,7,12],.087,.82)
    elif e=='a':""")
exec(src)
voices.extend([(985,'glass'),(486,'chip')])
for h in (17,18):
    for event in ('a','e','q','step','hit','spawn','death'): effect(h,event)
for f in Path("QA").glob("remi_*.wav"):
    x,sr=sf.read(f)
    x=x.flatten()
    n=np.flatnonzero(abs(x)>.006)
    if not len(n): raise ValueError(f)
    x=x[max(n[0]-500,0):n[-1]+800]
    y=signal.resample(x,int(len(x)*R/sr*.94))
    y=y*(.79+.21*np.cos(np.arange(len(y))*TAU*45/R))
    add(y,y.copy(),.042,.18)
    sf.write(OUT/f.name,.83*y/max(abs(y)),R,subtype='PCM_16')
print('clips',len(list(OUT.glob('remi*wav'))))
