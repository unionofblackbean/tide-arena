"""Render Tide Arena's original score and character sounds. Requires NumPy, scipy, soundfile."""
from pathlib import Path
import numpy as np
from scipy import signal
import soundfile as sf

OUT = Path(__file__).resolve().parents[1]/'Arena'/'audio'
OUT.mkdir(exist_ok=True,parents=True)
rng=np.random.default_rng(12257)
R=24000
TAU=2*np.pi
sin,exp=np.sin,np.exp

def notes(n):
    return 440 * 2**((n-69)/12)

def clock(seconds):
    return np.arange(int(R*seconds))/R

def filt(x,band):
    return signal.sosfilt(signal.butter(2, np.clip(band,35,R*.46), fs=R, btype='bandpass', output='sos'), x)

def hiss(t,band):
    x=filt(rng.standard_normal(len(t)),band)
    return x/(np.std(x)+1e-5)

def env(t,attack,fall,release=.035):
    return np.minimum(t/attack,1)*exp(-t*fall)*np.minimum((t[-1]-t)/release,1)

def add(mix,s,start=0,gain=1):
    i=int(start*R)
    if i<len(mix):
        mix[i:i+len(s)]+=s[:len(mix)-i]*gain

def swoop(hz,end,dur,kind='pop',drive=0):
    t=clock(dur)
    f=end+(hz-end)*exp(-4*t/dur)
    phase=TAU*np.cumsum(f)/R
    envelope=env(t,.002,3.2/dur)
    if kind=='pop':
        tone=sin(phase)+.32*sin(phase*2)
    elif kind=='glass':
        tone=sum(w*sin(phase*r) for w,r in zip([1,.34,.21,.10],[1,2.009,2.83,4.6]))
    elif kind=='buzz':
        tone=sin(phase+1.7*sin(phase*2.04)*exp(-6*t))+.32*sin(phase*.5)
    elif kind=='chip':
        tone=np.tanh(sin(phase)*4)*(.8+.2*sin(t*TAU*30))
    elif kind=='cat':
        phase+=.8*sin(TAU*t*7)
        tone=sum(w*sin(phase*i) for i,w in enumerate([0,.7,.6,.35,.2,.07]))
        envelope=np.sin(np.pi*t/dur)**.7
    elif kind=='air':
        tone=hiss(t,(end,hz))*.48
        envelope=np.sin(np.pi*t/dur)**1.5
    elif kind=='fire':
        tone=hiss(t,(end,hz))*.33*(.8+.25*sin(t*TAU*13))
    elif kind=='motor':
        tone=(sin(phase)+.7*sin(phase*3)+.42*hiss(t,(80,740)))*(.6+.4*sin(t*TAU*17.2))
    else:
        raise KeyError(kind)
    return tone*envelope*(1+drive)

# Primary motif of each hero. Subsequent cues reuse that hero's material.
voices=[(348,'pop'),(153,'pop'),(233,'buzz'),(960,'fire'),(495,'glass'),
 (156,'buzz'),(615,'cat'),(385,'cat'),(880,'glass'),(182,'pop'),
 (415,'buzz'),(524,'chip'),(740,'glass'),(698,'chip'),(1175,'glass'),
 (294,'pop'),(207,'buzz')]
def effect(h,e):
    pitch,voice=voices[h]
    clip=np.zeros(int(R*{'step':.145,'hit':.23,'a':.45,'e':.82,'q':1.45,
               'spawn':.61,'death':.72,'ui':.18,'win':1.78}[e]))
    def fx(kind,f,b,d,s=0,v=1): add(clip,swoop(f,b,d,kind),s,v)
    def motif(degrees,delta=.115,start=0,gain=.62):
        for i,n in enumerate(degrees):
            p=pitch*2**(n/12)
            fx(voice, p*1.1,p*.62 if voice=='fire' else p,.26,start+i*delta,gain*.94**i)
    def whoosh(s=0,v=.85): fx('air',4100,330,.156,s,v)
    def punch(s=0,v=.87):
        fx('pop',273,58,.20,s,v)
        fx('fire',4900,350,.09,s,.52*v)
    def chime(s=0,v=.66):
        for i,n in enumerate([0,7,12]):
            p=notes(74+n)
            fx('glass',p,p,.38,s+i*.052,v*.70**i)
    if e=='step':
        fx('fire',1400+h*145,175,.085,0,.61)
        fx('pop',110+(h*41)%89,70,.124,.008,.47)
        fx(voice,pitch,pitch*.61,.062,.024,.17)
    elif e=='hit':
        punch()
        fx(voice,pitch,pitch*.55,.16,.02,.66)
        fx('fire',3600,1600,.09,.026,.55)
    elif e=='death':
        motif([3,0,-5,-12],.1)
        fx('pop',337,45,.58,.093,.73)
        fx('air',1650,140,.36,.04,.52)
    elif e=='spawn':
        whoosh(0,.24)
        motif([-12,-5,0,7],.087)
        chime(.11,.31)
    elif e=='ui':
        fx('pop',780,1090,.109)
        fx('glass',1480,1480,.13,.032,.42)
    elif e=='win':
        for i,n in enumerate([62,66,69,74,78,81,86]):
            p=notes(n)
            fx('glass',p,p,.72,i*.098,.6)
            fx('buzz',p/2,p/2,.55,i*.098,.35)
        punch(.594)
        fx('fire',9000,4300,.84,.594,.28)
    elif e=='a':
        if h==0: whoosh(0);punch(.075);fx('pop',499,260,.13,.07)
        elif h==1:
            for i in range(2):
                fx('pop',215,112,.17,i*.15,.72**i);fx('fire',1600,280,.08,i*.15,.52)
        elif h==2: fx('buzz',1150,93,.28);whoosh()
        elif h==3: fx('fire',6400,270,.41);fx('pop',260,73,.26,.01,.53)
        elif h==4: whoosh();fx('glass',1030,393,.29,.066);punch(.071,.65)
        elif h==5: fx('buzz',170,371,.26);fx('fire',3790,1670,.18,.034)
        elif h==6: fx('pop',141,705,.185);fx('cat',630,513,.10,.062,.3)
        elif h==7: whoosh();fx('fire',5100,830,.17,.081);punch(.12,.54)
        elif h==8: fx('chip',620,1250,.19);fx('buzz',1700,118,.29,.105);punch(.13)
        elif h==9: whoosh(0,.50);punch(.065);fx('fire',3850,440,.11,.089,.75)
        elif h==10: fx('buzz',90,690,.15);fx('buzz',690,135,.26,.067)
        elif h==11: motif([0,7,12],.042);fx('pop',780,132,.233)
        elif h==12: whoosh();fx('glass',1630,1375,.30,.064,.58)
        elif h==13: fx('pop',855,145,.096);fx('fire',5200,2200,.08,0,.61)
        elif h==14: punch(.02);chime(0,.79)
        elif h==15: fx('pop',430,195,.31);fx('pop',625,293,.29,.048,.74)
        elif h==16: fx('air',2490,136,.22);fx('buzz',377,81,.25,.045,.47)
    elif e=='e':
        if h==0: motif([0,4,7],.1);fx('pop',150,620,.25,.21)
        elif h==1:
            for i in range(4): whoosh(.123*i);punch(.123*i+.09)
        elif h==2: fx('buzz',90,770,.38);punch(.15);fx('buzz',770,94,.48,.21)
        elif h==3:
            whoosh(); punch(.18);fx('fire',4900,128,.64,.18,1.5)
            for i in range(9): fx('fire',5200,2000,.04,.22+i*.046,.57)
        elif h==4: fx('glass',1180,405,.50);punch(.113);motif([0,-5,-12],.126,.105)
        elif h==5: fx('pop',265,98,.231);motif([0,5,12],.113,.067);chime(.29,.32)
        elif h==6: fx('cat',484,866,.18);fx('cat',852,519,.30,.115);chime(.31,.28)
        elif h==7: whoosh();whoosh(.096);fx('cat',468,265,.33,.117)
        elif h==8: motif([-12,-5,0,7],.065);fx('buzz',180,562,.49,.055,.48)
        elif h==9: motif([0,7,12,9,7,4],.082);whoosh(.042)
        elif h==10: motif([-12,0,3,0],.108);fx('fire',3440,378,.49,.11)
        elif h==11:
            for i in range(8): fx('chip',311+93*i,780-52*i,.085,.065*i)
        elif h==12: fx('motor',122,56,.67);fx('air',3800,521,.45);chime(.24)
        elif h==13: motif([-12,-5,0,4,7],.067);fx('pop',90,368,.33)
        elif h==14: chime();chime(.17);fx('air',9400,1350,.59,0,.49)
        elif h==15: fx('pop',124,674,.70);motif([0,3,7],.126,.12,.46)
        elif h==16: whoosh();whoosh(.19);motif([0,1,7],.18,.023)
    elif e=='q':
        punch(.044)
        fx('pop',147,53,.76,.05,.72)
        if h==0: chime(.07);motif([0,4,7,12,7],.104,.083);fx('glass',559,553,.85,.38)
        elif h==1: fx('motor',56,119,1.44,0,1.3);fx('air',3350,170,1.1);whoosh(.4)
        elif h==2: fx('buzz',832,47,1.32);motif([0,-5,-12,-17],.157,.16);punch(.73)
        elif h==3: fx('fire',4950,98,1.43,0,1.35);fx('motor',70,130,1.15)
        elif h==4: motif([-12,-9,-5,0,3],.1,.077);fx('buzz',469,120,1.17,.15);punch(.61)
        elif h==5: motif([0,7,12,15,19,24],.129);chime(.47);fx('motor',114,78,1.23)
        elif h==6: motif([-12,-5,0,7],.105);fx('cat',462,198,.58,.415);punch(.43)
        elif h==7: fx('glass',1280,833,.24);fx('cat',242,427,.37,.097);fx('fire',7030,772,1,.32)
        elif h==8: chime();motif([0,7,12,9,7,4,0],.118,.13);fx('buzz',261,702,.83,.08)
        elif h==9: punch(.19);punch(.35);fx('fire',1600,176,.70,.29);chime(.34)
        elif h==10: motif([0,3,7,0,-12],.162);fx('air',1620,193,1.04)
        elif h==11:
            for i in range(14): fx('chip',rng.uniform(320,1100),rng.uniform(111,720),.13,i*.069,.75)
            fx('buzz',305,56,1.29,.07)
        elif h==12: fx('motor',232,68,1.33);chime(.18);motif([-12,-5,0,7],.165,.28)
        elif h==13:
            for i in range(4): punch(i*.223)
            motif([-12,-8,-5,0,7,4,0],.111,.09)
        elif h==14:
            for i in range(13): fx('glass',3300-i*181,3300-i*181,.43,i*.059,.49)
            fx('air',9400,1280,.93);punch(.61)
        elif h==15: motif([0,3,7,12,7,3,0,-12],.119);fx('glass',878,441,.88,.17,.6)
        elif h==16: fx('air',2660,114,1.43);fx('motor',179,65,1.41);motif([0,1,3,6],.196)
    if e not in ('step','hit'):
        for s,v in [(.046,.145),(.083,.083),(.157,.075)]: add(clip,clip.copy(),s,v)
    clip=np.tanh(clip)*np.minimum(1,np.arange(len(clip))[::-1]/(.03*R))
    clip=clip*.79/max(.04,np.max(np.abs(clip)))
    sf.write(OUT/((e if e in ('win','ui') else f'{h:02}_{e}')+'.wav'),clip,R,subtype='PCM_16')

for h in range(17):
    for e in ('a','e','q','step','hit','spawn','death'): effect(h,e)
for e in ('ui','win'): effect(0,e)

# "High Tide" in D major / B minor. One theme, three different arrangements.
R=32000
def instrument(kind,n,d):
    f=notes(n)
    t=clock(d)
    ph=TAU*f*t
    if kind=='bass':
        return (sin(ph)+.47*sin(ph*2)+.27*sin(ph*3)*exp(-10*t)+.1*sin(ph*5))*env(t,.005,3.8,.056)
    if kind=='keys':
        ph+=.28*sin(t*TAU*4.25)
        return (sin(ph+.66*sin(2*ph)*exp(-12*t))+.39*sin(ph*1.004)+.18*sin(3.992*ph)*exp(-11*t))*env(t,.004,4.7,.052)
    if kind=='pad':
        return (sin(ph)+.57*sin(ph*1.006)+.26*sin(ph*2.004)+.08*sin(ph*4))*env(t,.23,.55,.18)
    if kind=='lead':
        ph+=.14*sin(t*TAU*5)*np.minimum(1,t*4)
        return (sin(ph+.38*sin(3*ph)*exp(-12*t))+.28*sin(ph*2.013)+.21*sin(ph*.499))*env(t,.009,3.3,.047)
    if kind=='pluck':
        return (sin(ph)+.46*sin(ph*2.015)+.38*sin(ph*3.91)*exp(-16*t)+.12*sin(ph*6.98)*exp(-28*t))*env(t,.003,7.1,.065)
    if kind=='kick':
        return np.tanh(1.4*sin(TAU*(54*t-2.45*exp(-48*t))))*env(t,.001,11)+.15*hiss(t,(980,3400))*env(t,.001,174)
    if kind=='snare':
        return (.31*sin(TAU*(186*t-.55*exp(-35*t)))+.38*hiss(t,(1050,6200)))*env(t,.002,18)
    if kind=='hat':
        return hiss(t,(6600,13600))*env(t,.002,4/d)
    if kind=='wash':
        return hiss(t,(2400,10900))*np.sin(np.pi*t/d)**2

def song(mode,tempo,bars):
    battle=mode=='play'
    st=15/tempo
    count=round(bars*16*st*R)
    backing=np.zeros((count,2))
    drums=np.zeros_like(backing)
    def play(kind,n,start,d,gain,pan=0):
        sample=instrument(kind,n,d*st)
        idx=int(start*st*R)%count
        track=drums if kind in ['kick','snare','hat','bass'] else backing
        part=sample[:,None]*gain*np.sqrt([1-pan,1+pan])
        end=idx+len(part)
        if end<=count:
            track[idx:end]+=part
        else:
            track[idx:]+=part[:count-idx]
            track[:end-count]+=part[count-idx:]
    # Bm7 / Gmaj9 / D6 / Asus4, turnaround
    progression=[(35,[59,62,66,69]),(31,[59,62,66,69]),(38,[57,62,66,71]),(33,[57,61,64,71]),
                 (35,[59,62,66,69]),(31,[55,59,62,66]),(40,[59,62,64,67]),(33,[57,61,64,69])]
    lead=[
        [(0,66,3),(3,69,3),(6,71,5),(12,74,2),(14,71,2)],
        [(0,69,5),(6,66,3),(10,62,5)],
        [(0,66,3),(3,69,3),(6,74,4),(11,76,2),(14,78,2)],
        [(0,76,7),(10,73,3),(14,69,2)],
        [(0,71,3),(4,71,2),(7,74,3),(10,78,3),(14,81,2)],
        [(0,78,4),(6,76,4),(10,74,3),(14,71,2)],
        [(0,67,4),(4,66,3),(8,64,4),(14,62,2)],
        [(0,64,5),(6,69,5),(13,64,2),(15,66,1)]]
    for b in range(bars):
        t=b*16
        idx=b%8
        section=b//8
        if mode=='end': idx=[2,3,0,1,2,5,6,7][idx]
        root, chord=progression[idx]
        thin=(section==2 or (mode=='menu' and section==0))
        for k,n in enumerate(chord):
            play('pad',n,t,18,.041,(k-1.5)*.51)
            for offset in ([2,6,10,14] if battle and not thin else [0,6,12]):
                play('keys',n,t+offset+.036*k,2.25,.079 if k<3 else .057,(1.5-k)*.41)
        for j in range(8):
            if thin or j%2==0 or b%4==3:
                play('pluck',chord[[0,2,3,1,0,3,2,1][j]]+12,t+j*2+.04*(j%2),3,.078 if thin else .054,.58*(-1)**j)
        if thin:
            pattern=[(0,0,5),(6,7,4),(12,12,3)]
        else:
            pattern=[(0,0,2),(3,12,2),(6,0,3),(10,7,2),(12,0,2),(14,12,1.8)]
        for at,x,length in pattern:
            play('bass',root+x,t+at,length,.32 if x==0 else .21)
        if not (thin and b%8<4):
            for k,n,d in lead[idx]:
                at=t+k+(0 if k%2==0 else .04)
                play('lead',n,at,d+.38,.20)
                if section==3 or mode=='end':
                    play('pluck',n+12,at+.03,d+.68,.078,-.3)
        if not (thin and b%8<2):
            for k in ([0,4,8,12] if battle and not thin else [0,6,10]):
                if b%8==7 and k>=10: continue
                play('kick',0,t+k,2.6,.52)
            for k in [4,12]:
                play('snare',0,t+k,2.4,.50)
                play('snare',0,t+k+.109,1.7,.18,-.47)
            for k in range(0,16,1 if battle and section in [1,3] else 2):
                play('hat',0,t+k+.05*(k%2),1.54 if k%4==2 else .56,.058 if k%4==2 else .032,.32*(-1)**(k//2))
        if b%8==7:
            play('wash',0,t+8,14,.082)
            for j in range(4): play('snare',0,t+12+j,2,.15+j*.075,.19*j-.3)
    # Circular stereo delays include the previous loop's tail at the very first beat.
    for samples,gain in [(int(st*3*R),.183),(int(st*6*R),.074),(1231,.082),(2381,.063)]:
        backing+=np.roll(backing[:,::-1],samples,axis=0)*gain
    duck=.79+.21*np.minimum(1,np.mod(np.arange(count)/R,4*st)/.17)
    wave=drums+backing*duck[:,None]
    wave=np.tanh(wave*.94)
    wave*=.145/np.sqrt(np.mean(wave**2))
    # Two milliseconds of de-clicking for codecs that pad their last packet.
    edge=np.sin(np.linspace(0,np.pi/2,64))[:,None]**2
    wave[:64]*=edge
    wave[-64:]*=edge[::-1]
    with sf.SoundFile(OUT/(mode+'.ogg'), 'w', R, 2, format='OGG',subtype='VORBIS') as file:
        for j in range(0,len(wave),4096): file.write(wave[j:j+4096])
    print(mode,len(wave)/R, np.max(np.abs(wave)), np.std(wave))
for mode,bpm,bars in [('menu',108,16),('play',132,32),('end',120,8)]:
    song(mode,bpm,bars)
