"""渲染潮汐乱斗的角色音效与配乐。

音效只需 NumPy：默认生成 22 名角色的全部战斗事件（a/e/q/step/hit/heavy/kill/hurt/spawn/death）。
配乐额外需要 SciPy 与 soundfile，加 --music 才会重新渲染 menu/play/end 三首 OGG。

    python QA/sound_design.py            # 只出音效
    python QA/sound_design.py --music    # 音效 + 配乐

每个角色的音色来自 profile 表：基频 + 音色族，再叠加该角色专属的招式配方。
"""
from pathlib import Path
import sys
import wave

import numpy as np

OUT = Path(__file__).resolve().parents[1]/'Arena'/'audio'
OUT.mkdir(exist_ok=True, parents=True)
R = 24000
TAU = 2*np.pi
sin, exp = np.sin, np.exp
rng = np.random.default_rng(20261221)


def clock(d):
    return np.arange(max(1, int(R*d)))/R


def notes(n):
    return 440*2**((n-69)/12)


def band(x, lo, hi, order=2):
    """零相位近似 Butterworth 带通，避免为了音效去安装 SciPy。"""
    n = len(x)
    if n < 16:
        return x
    spec = np.fft.rfft(x)
    f = np.maximum(np.fft.rfftfreq(n, 1.0/R), 1e-3)
    high = 1.0/np.sqrt(1.0+(lo/f)**(2*order))
    low = 1.0/np.sqrt(1.0+(f/hi)**(2*order))
    return np.fft.irfft(spec*high*low, n)


def hiss(t, lo, hi):
    x = band(rng.standard_normal(len(t)), lo, hi)
    return x/(np.std(x)+1e-6)


def env(t, attack, fall, release=.02):
    return np.minimum(t/attack, 1.0)*exp(-t*fall)*np.clip((t[-1]-t)/release, 0, 1)


def add(mix, s, start=0, gain=1):
    i = int(start*R)
    if i < len(mix) and len(s):
        n = min(len(s), len(mix)-i)
        mix[i:i+n] += s[:n]*gain


def verb(mix, wet=.16, dur=.55):
    """指数衰减噪声脉冲响应做一段短混响，让尾音不干。"""
    n = int(R*dur)
    t = clock(dur)
    ir = rng.standard_normal(n)*exp(-t*7.5)
    ir = band(ir, 260, 7200, 1)*np.minimum(t/.006, 1)
    ir /= np.sqrt(np.sum(ir**2))+1e-9
    size = 1
    while size < len(mix)+n:
        size *= 2
    out = np.fft.irfft(np.fft.rfft(mix, size)*np.fft.rfft(ir, size), size)[:len(mix)]
    mix += out*wet


def ssaw(ph, count, limit=11000.0):
    """带限锯齿：超过 11 kHz 的谐波直接丢弃，避免数字毛刺。"""
    sig = np.zeros_like(ph)
    for k in range(1, count+1):
        sig += np.sin(ph*k)/k
    return sig


def swoop(hz, end, dur, kind='pop', drive=0, fm=0.0):
    t = clock(dur)
    f = end+(hz-end)*exp(-4*t/dur)
    ph = TAU*np.cumsum(f)/R
    envelope = env(t, .002, 3.2/max(dur, .05), .03)
    if kind == 'pop':
        tone = sin(ph)+.32*sin(ph*2)
    elif kind == 'soft':
        tone = sin(ph)+.22*sin(ph*2.004)+.07*sin(ph*3.01)
    elif kind == 'glass':
        tone = sum(w*sin(ph*r) for w, r in zip([1, .34, .21, .10, .05], [1, 2.009, 2.83, 4.6, 6.15]))
    elif kind == 'metal':
        tone = sum(w*sin(ph*r) for w, r in zip([1, .62, .45, .32, .2, .12], [1, 1.43, 1.97, 2.63, 3.41, 4.72]))
    elif kind == 'wood':
        tone = sum(w*sin(ph*r) for w, r in zip([1, .5, .3, .15], [1, 2.02, 3.91, 6.31]))
    elif kind == 'buzz':
        tone = sin(ph+1.7*sin(ph*2.04)*exp(-6*t))+.32*sin(ph*.5)
    elif kind == 'zap':
        tone = np.tanh(2.2*sin(ph+2.6*sin(ph*2.71)*exp(-7*t)))*.9
        tone += .25*hiss(t, 2200, 9800)*exp(-12*t)
    elif kind == 'chip':
        tone = np.tanh(sin(ph)*4)*(.8+.2*sin(t*TAU*30))
    elif kind == 'cat':
        ph = ph+.8*sin(TAU*t*7)
        tone = sum(w*sin(ph*i) for i, w in enumerate([0, .7, .6, .35, .2, .07]))
        envelope = np.sin(np.pi*t/dur)**.7
    elif kind == 'air':
        tone = hiss(t, min(end, hz), max(end, hz))*.48
        envelope = np.sin(np.pi*t/dur)**1.5
    elif kind == 'fire':
        tone = hiss(t, min(end, hz), max(end, hz))*.33*(.8+.25*sin(t*TAU*13))
    elif kind == 'motor':
        tone = (sin(ph)+.7*sin(ph*3)+.42*hiss(t, 80, 740))*(.6+.4*sin(t*TAU*(fm or 17.2)))
    else:
        raise KeyError(kind)
    return tone*envelope*(1+drive)


# ── 通用打击层 ──────────────────────────────────────────────
def crack(mix, at, gain=.55, lo=2600, hi=9800, dur=.02):
    """瞬态「啪」：所有攻击都靠它立住手感。"""
    t = clock(dur)
    add(mix, np.tanh(hiss(t, lo, hi)*1.6)*env(t, .0007, 140, .004), at, gain)


def thump(mix, at, gain=.42, f0=98.0, f1=52.0, dur=.24):
    """低频冲击：让攻击有重量，手机小喇叭也能感到「咚」。"""
    t = clock(dur)
    body = swoop(f0, f1, dur, 'soft')*.9+sin(TAU*np.cumsum(f1+(f0-f1)*exp(-9*t/dur))/R)*.35
    add(mix, body*env(t, .0015, 13, .05), at, gain)


def sheen(mix, at, gain=.2, f=3200.0, dur=.16):
    """高频空气尾：给刀光/能量留一点亮度。"""
    t = clock(dur)
    add(mix, hiss(t, f*.55, f*2.2)*env(t, .004, 26, .02), at, gain)


def smack(mix, at, gain=.7, lo=300, hi=1500, dur=.07):
    """中频「肉响」：皮肤/机甲的接触面，比纯低频更像真的打到了东西。"""
    t = clock(dur)
    add(mix, hiss(t, lo, hi)*env(t, .0022, 38, .012), at, gain)


# ── 角色音色表：基频、音色族 ────────────────────────────────
HEROES = [
    (348, 'soft'), (153, 'buzz'), (233, 'chip'), (960, 'fire'), (495, 'glass'),
    (156, 'wood'), (615, 'cat'), (385, 'cat'), (880, 'glass'), (182, 'wood'),
    (415, 'buzz'), (524, 'chip'), (740, 'metal'), (698, 'chip'), (1175, 'glass'),
    (294, 'soft'), (207, 'buzz'), (620, 'metal'), (232, 'wood'), (110, 'metal'),
    (410, 'zap'), (96, 'motor'),
]

LENGTH = {'step': .145, 'hit': .24, 'heavy': .5, 'hurt': .42, 'a': .46, 'e': .84,
          'q': 1.45, 'kill': .95, 'spawn': .62, 'death': .78, 'ui': .18, 'win': 1.78,
          'item': .55, 'pad': .66, 'mud': .48}


def sfx(h, e):
    pitch, voice = HEROES[h]
    clip = np.zeros(int(R*LENGTH[e]))

    def fx(kind, f, b, d, s=0, v=1):
        add(clip, swoop(f, b, d, kind), s, v)

    def motif(degrees, delta=.115, start=0, gain=.62):
        for i, n in enumerate(degrees):
            p = pitch*2**(n/12)
            fx(voice, p*1.1, p*.62 if voice == 'fire' else p, .26, start+i*delta, gain*.94**i)

    def whoosh(s=0, v=.85, lo=4100, hi=330, d=.156):
        fx('air', lo, hi, d, s, v)

    def punch(s=0, v=.87, f0=273, f1=58, d=.20):
        fx('pop', f0, f1, d, s, v)
        fx('fire', 4900, 350, .09, s, .52*v)

    def chime(s=0, v=.66):
        for i, n in enumerate([0, 7, 12]):
            p = notes(74+n)
            fx('glass', p, p, .38, s+i*.052, v*.70**i)

    def sparkle(s=0, v=.24):
        for i in range(3):
            p = pitch*(1.55+i*.42)
            fx('glass', p, p*.98, .17, s+i*.026, v*.7**i)

    # 每次出招的共用骨架：瞬态 + 低频 + 空气，保证 22 人的普攻都有打击感。
    if e == 'a':
        crack(clip, 0, .5)
        thump(clip, 0, .46, 118, 56, .24)
        sheen(clip, 0, .16, 3400)
    elif e in ('e', 'q'):
        crack(clip, 0, .42, 2200, 8800, .026)
        thump(clip, 0, .56, 96, 44, .38)

    if e == 'step':
        fx('fire', 1400+h*145, 175, .085, 0, .61)
        fx('pop', 110+(h*41) % 89, 70, .124, .008, .47)
        fx(voice, pitch, pitch*.61, .062, .024, .17)
    elif e == 'hit':
        # 普攻命中：低频「咚」为主，中频肉响托手，高频只留一丝锋刃，避免变成敲铁皮。
        crack(clip, 0, .32, 2100, 7200, .013)
        smack(clip, 0, .55, 420, 1800, .07)
        thump(clip, 0, 1.2, 150, 52, .26)
        punch(0, .55, 290+pitch*.1, 66, .16)
        fx(voice, pitch, pitch*.55, .17, .02, .55)
        sheen(clip, 0, .07, 3000, .09)
    elif e == 'heavy':
        crack(clip, 0, .42, 1600, 7200, .024)
        smack(clip, 0, .8, 300, 1500, .09)
        thump(clip, 0, .95, 124, 40, .5)
        thump(clip, .028, .42, 70, 30, .6)
        punch(0, .8, 180, 44, .3)
        fx('metal', pitch*1.6, pitch*1.5, .34, .02, .3)
        sheen(clip, 0, .13, 3600, .2)
    elif e == 'hurt':
        # 自己被重击：闷在头盔里的钝响 + 一点耳鸣，比普通命中更「疼」。
        thump(clip, 0, .9, 88, 40, .36)
        fx('air', 1400, 190, .34, 0, .32)
        fx('soft', 210, 120, .38, .03, .34)
        fx('glass', 2860, 2820, .34, .05, .07)
    elif e == 'death':
        motif([3, 0, -5, -12], .1)
        fx('pop', 337, 45, .58, .093, .73)
        fx('air', 1650, 140, .36, .04, .52)
        thump(clip, 0, .6, 92, 40, .52)
        sheen(clip, .02, .12, 2600, .3)
    elif e == 'kill':
        # 击杀确认：向上的三音动机 + 金属余响 + 一记低频，短促但有分量。
        for i, n in enumerate([0, 7, 12]):
            p = notes(69+n)
            fx('metal', p, p, .5, i*.062, .26*.82**i)
            fx('glass', p*2, p*2, .34, i*.062+.01, .1*.82**i)
        thump(clip, .01, 1.15, 120, 38, .55)
        thump(clip, .02, .6, 70, 32, .72)
        fx('soft', 92, 46, .62, .05, .45)
        crack(clip, .0, .3, 2500, 8600, .02)
        sparkle(.06, .12)
        whoosh(.0, .2, 5200, 900, .3)
    elif e == 'spawn':
        whoosh(0, .24)
        motif([-12, -5, 0, 7], .087)
        chime(.11, .31)
        thump(clip, 0, .3, 120, 60, .2)
    elif e == 'ui':
        fx('pop', 780, 1090, .109)
        fx('glass', 1480, 1480, .13, .032, .42)
    elif e == 'win':
        for i, n in enumerate([62, 66, 69, 74, 78, 81, 86]):
            p = notes(n)
            fx('glass', p, p, .72, i*.098, .6)
            fx('buzz', p/2, p/2, .55, i*.098, .35)
        punch(.594)
        fx('fire', 9000, 4300, .84, .594, .28)
    elif e == 'a':
        if h == 0: whoosh(0); punch(.075); fx('pop', 499, 260, .13, .07); chime(.16, .2)
        elif h == 1:
            for i in range(2):
                fx('pop', 215, 112, .17, i*.15, .72**i); fx('fire', 1600, 280, .08, i*.15, .52)
            fx('motor', 90, 150, .3, .02, .5)
        elif h == 2:
            fx('buzz', 1150, 93, .28); whoosh(); fx('chip', 1400, 420, .12, .06, .3)
        elif h == 3:
            fx('fire', 6400, 270, .41); fx('pop', 260, 73, .26, .01, .53); fx('fire', 900, 180, .3, .1, .28)
        elif h == 4: whoosh(); fx('glass', 1030, 393, .29, .066); punch(.071, .65); sheen(clip, .05, .26, 5200)
        elif h == 5: fx('buzz', 170, 371, .26); fx('fire', 3790, 1670, .18, .034); fx('wood', 240, 120, .24, 0, .5)
        elif h == 6: fx('pop', 141, 705, .185); fx('cat', 630, 513, .10, .062, .3); chime(.14, .16)
        elif h == 7: whoosh(); fx('fire', 5100, 830, .17, .081); punch(.12, .54); fx('cat', 520, 380, .12, .04, .24)
        elif h == 8: fx('chip', 620, 1250, .19); fx('buzz', 1700, 118, .29, .105); punch(.13); fx('glass', 2600, 2580, .2, .02, .18)
        elif h == 9: whoosh(0, .50); punch(.065); fx('fire', 3850, 440, .11, .089, .75); fx('wood', 300, 140, .26, 0, .55)
        elif h == 10: fx('buzz', 90, 690, .15); fx('buzz', 690, 135, .26, .067); sheen(clip, 0, .22, 3000)
        elif h == 11: motif([0, 7, 12], .042); fx('pop', 780, 132, .233); fx('chip', 900, 220, .18, .07, .34)
        elif h == 12: whoosh(); fx('glass', 1630, 1375, .30, .064, .58); fx('metal', 1240, 1180, .26, .05, .3)
        elif h == 13: fx('pop', 855, 145, .096); fx('fire', 5200, 2200, .08, 0, .61); fx('chip', 1800, 900, .06, .02, .26)
        elif h == 14: punch(.02); chime(0, .79); fx('glass', 2900, 2870, .3, .04, .16)
        elif h == 15: fx('pop', 430, 195, .31); fx('pop', 625, 293, .29, .048, .74); sparkle(.12, .14)
        elif h == 16: fx('air', 2490, 136, .22); fx('buzz', 377, 81, .25, .045, .47); fx('metal', 880, 860, .2, .02, .2)
        elif h == 17: fx('metal', 1180, 640, .3); fx('air', 6200, 700, .18, .01, .5); fx('glass', 2100, 2080, .22, .03, .2)
        elif h == 18: fx('wood', 320, 150, .3, 0, .7); fx('chip', 760, 240, .18, .03, .34); sparkle(.08, .16)
        elif h == 19: fx('metal', 520, 240, .38, 0, .8); thump(clip, .01, .55, 140, 48, .3); fx('metal', 1560, 1500, .24, .04, .26)
        elif h == 20: fx('zap', 1500, 220, .26); fx('zap', 3200, 700, .14, .02, .4); sparkle(.04, .18)
        elif h == 21: fx('motor', 120, 240, .4, 0, .9); fx('wood', 260, 120, .26, .02, .4); whoosh(0, .3, 2600, 400, .3)
    elif e == 'e':
        if h == 0: motif([0, 4, 7], .1); fx('pop', 150, 620, .25, .21)
        elif h == 1:
            for i in range(4): whoosh(.123*i); punch(.123*i+.09)
            fx('motor', 70, 110, .5, 0, .6)
        elif h == 2: fx('buzz', 90, 770, .38); punch(.15); fx('buzz', 770, 94, .48, .21); fx('chip', 1800, 260, .3, .1, .26)
        elif h == 3:
            whoosh(); punch(.18); fx('fire', 4900, 128, .64, .18, 1.5)
            for i in range(9): fx('fire', 5200, 2000, .04, .22+i*.046, .57)
            fx('motor', 80, 120, .5, .18, .5)
        elif h == 4: fx('glass', 1180, 405, .50); punch(.113); motif([0, -5, -12], .126, .105); fx('air', 5200, 400, .4, .2, .3)
        elif h == 5: fx('pop', 265, 98, .231); motif([0, 5, 12], .113, .067); chime(.29, .32); fx('wood', 200, 90, .4, .2, .4)
        elif h == 6: fx('cat', 484, 866, .18); fx('cat', 852, 519, .30, .115); chime(.31, .28); fx('pop', 120, 380, .3, .2, .3)
        elif h == 7: whoosh(); whoosh(.096); fx('cat', 468, 265, .33, .117); fx('air', 3800, 300, .4, .2, .3)
        elif h == 8: motif([-12, -5, 0, 7], .065); fx('buzz', 180, 562, .49, .055, .48); fx('glass', 3200, 3160, .5, .05, .2)
        elif h == 9:
            # 石页：东南苦行山。先一记山寺钟，再四拍行脚鼓，最后踏上五声音阶的山道。
            bell = 620.0
            for k, v in ((1, .5), (2.31, .22), (3.77, .12)):
                fx('metal', bell*k, bell*k, .72, 0, v)
            fx('air', 5200, 900, .3, 0, .3)
            for i in range(4):
                thump(clip, .04+i*.115, .40-.06*i, 96, 46, .34)
                fx('wood', 210, 130, .09, .04+i*.115, .38)
            for i, n in enumerate([0, 2, 4, 7, 4, 2, 0]):
                p = pitch*2**(n/12)*.5
                fx('wood', p, p*.94, .22, .13+i*.082, .34*.92**i)
            motif([0, 7, 12], .082, .36, .30)
        elif h == 10: motif([-12, 0, 3, 0], .108); fx('fire', 3440, 378, .49, .11); fx('buzz', 120, 420, .4, .05, .4)
        elif h == 11:
            for i in range(8): fx('chip', 311+93*i, 780-52*i, .085, .065*i)
            fx('buzz', 260, 110, .4, .1, .4)
        elif h == 12: fx('motor', 122, 56, .67); fx('air', 3800, 521, .45); chime(.24); fx('metal', 900, 860, .4, .16, .24)
        elif h == 13: motif([-12, -5, 0, 4, 7], .067); fx('pop', 90, 368, .33); fx('chip', 1400, 200, .3, .1, .3)
        elif h == 14: chime(); chime(.17); fx('air', 9400, 1350, .59, 0, .49); fx('glass', 2400, 2380, .5, .1, .2)
        elif h == 15: fx('pop', 124, 674, .70); motif([0, 3, 7], .126, .12, .46); sparkle(.2, .16)
        elif h == 16: whoosh(); whoosh(.19); motif([0, 1, 7], .18, .023); fx('metal', 1100, 1080, .3, .1, .2)
        elif h == 17:
            # 神奈寒竹：肋差半圆快斩，两记钢刃破空 + 金属回响（弹反弹射物）。
            whoosh(0, .8, 6200, 480, .13); fx('metal', 1450, 780, .26, .015, .55)
            whoosh(.088, .8, 5400, 420, .13); fx('metal', 980, 620, .3, .1, .6)
            fx('air', 4600, 700, .22, .04, .45); sheen(clip, .05, .24, 6200, .12)
        elif h == 18:
            # 雷米塔：打印机棘轮 + 纸张进给 + 电子确认音。
            for i in range(6):
                fx('chip', 620+i*40, 300, .05, i*.062, .5)
                fx('fire', 4600, 2600, .03, i*.062+.01, .3)
            fx('wood', 240, 110, .34, 0, .5); chime(.2, .26)
        elif h == 19:
            # 混沌粉色生物：一秒回溯。倒放的磁带噪声 + 空间折叠 + 落回原地的闷响。
            for i in range(9):
                fx('chip', 1500-i*128, 700-i*60, .05, i*.048, .34)
            fx('air', 300, 5200, .34, .02, .42)
            fx('buzz', 260, 74, .46, .12, .5); thump(clip, .16, .5, 120, 52, .5)
            fx('metal', 380, 170, .5, .2, .34)
        elif h == 20:
            # 皮德斐艾尔：双段电击，第一段吸附第二段放电。
            fx('zap', 900, 140, .34, 0, .9); fx('zap', 2600, 300, .3, .1, .7)
            fx('zap', 4200, 1800, .18, .22, .5); sparkle(.16, .22)
        elif h == 21:
            # 脏小豆：抽鞭 + 布料摩擦。
            whoosh(0, .9, 6800, 600); fx('fire', 5200, 700, .16, .02, .6)
            fx('wood', 200, 90, .34, 0, .55); fx('air', 2400, 260, .34, .1, .38)

    elif e == 'q':
        punch(.044)
        fx('pop', 147, 53, .76, .05, .72)
        if h == 0: chime(.07); motif([0, 4, 7, 12, 7], .104, .083); fx('glass', 559, 553, .85, .38); fx('pop', 120, 60, .7, 0, .4)
        elif h == 1: fx('motor', 56, 119, 1.44, 0, 1.3); fx('air', 3350, 170, 1.1); whoosh(.4); fx('fire', 1600, 200, .8, .1, .4)
        elif h == 2: fx('buzz', 832, 47, 1.32); motif([0, -5, -12, -17], .157, .16); punch(.73); fx('air', 2600, 80, 1.2, .2, .5)
        elif h == 3: fx('fire', 4950, 98, 1.43, 0, 1.35); fx('motor', 70, 130, 1.15); fx('fire', 1400, 200, 1.2, .2, .5)
        elif h == 4: motif([-12, -9, -5, 0, 3], .1, .077); fx('buzz', 469, 120, 1.17, .15); punch(.61); fx('glass', 1200, 1180, 1.2, .2, .25)
        elif h == 5: motif([0, 7, 12, 15, 19, 24], .129); chime(.47); fx('motor', 114, 78, 1.23); fx('wood', 160, 70, 1.2, .1, .5)
        elif h == 6: motif([-12, -5, 0, 7], .105); fx('cat', 462, 198, .58, .415); punch(.43); fx('cat', 700, 240, .7, .2, .3)
        elif h == 7: fx('glass', 1280, 833, .24); fx('cat', 242, 427, .37, .097); fx('fire', 7030, 772, 1, .32); fx('motor', 90, 70, 1.1, .1, .5)
        elif h == 8: chime(); motif([0, 7, 12, 9, 7, 4, 0], .118, .13); fx('buzz', 261, 702, .83, .08); fx('glass', 3400, 3380, 1.2, .2, .24)
        elif h == 9: punch(.19); punch(.35); fx('fire', 1600, 176, .70, .29); chime(.34); fx('wood', 140, 60, 1.2, .1, .5)
        elif h == 10: motif([0, 3, 7, 0, -12], .162); fx('air', 1620, 193, 1.04); fx('pop', 110, 50, .9, .1, .4)
        elif h == 11:
            for i in range(14): fx('chip', rng.uniform(320, 1100), rng.uniform(111, 720), .13, i*.069, .75)
            fx('buzz', 305, 56, 1.29, .07); fx('air', 2400, 120, .9, .2, .4)
        elif h == 12: fx('motor', 232, 68, 1.33); chime(.18); motif([-12, -5, 0, 7], .165, .28); fx('metal', 700, 680, 1.2, .2, .25)
        elif h == 13:
            for i in range(4): punch(i*.223)
            motif([-12, -8, -5, 0, 7, 4, 0], .111, .09); fx('chip', 900, 180, .9, .1, .4)
        elif h == 14:
            for i in range(13): fx('glass', 3300-i*181, 3300-i*181, .43, i*.059, .49)
            fx('air', 9400, 1280, .93); punch(.61); fx('glass', 2200, 2180, 1.3, .3, .3)
        elif h == 15: motif([0, 3, 7, 12, 7, 3, 0, -12], .119); fx('glass', 878, 441, .88, .17, .6); fx('pop', 120, 60, .9, .1, .4)
        elif h == 16: fx('air', 2660, 114, 1.43); fx('motor', 179, 65, 1.41); motif([0, 1, 3, 6], .196); fx('buzz', 240, 60, 1.1, .1, .5)
        elif h == 17:
            # 神奈寒竹：居合蓄势，三段上行的钢音 + 拔刀余韵（伤害/速度/减伤全开）。
            for i, n in enumerate([0, 5, 12]):
                p = pitch*2**(n/12)
                fx('metal', p*1.4, p, .52, i*.11, .5*.82**i)
                fx('glass', p*2.35, p*2.3, .46, i*.11+.03, .16)
            fx('air', 5200, 900, .5, .06, .4)
            fx('motor', 96, 130, 1.2, .1, .55)
        elif h == 18:
            # 雷米塔：巨像组装，打桩机连砸 + 施工警报。
            for i in range(5):
                punch(.08+i*.19, .7)
                fx('wood', 200, 80, .3, .08+i*.19, .5)
            for i in range(3): fx('chip', 880, 660, .12, .1+i*.22, .3)
            fx('motor', 90, 60, 1.3, .1, .7); chime(.5, .3)
        elif h == 19:
            # 混沌粉色生物：三叉戟起飞，风压上升后重锤落地。
            whoosh(0, .8, 2600, 8200, .5)
            fx('air', 1200, 5200, .45, .05, .5)
            punch(.5, 1.0, 160, 40, .36)
            thump(clip, .5, .95, 120, 34, .6)
            fx('metal', 420, 190, .9, .5, .42)
            thump(clip, .5, 1.2, 130, 36, .6)
            for i in range(4): fx('metal', 900+i*180, 620+i*140, .5, .6+i*.06, .22)
        elif h == 20:
            # 皮德斐艾尔：充能升调 + 麻痹放电。
            for i in range(7): fx('zap', 420+i*260, 900+i*380, .1, i*.05, .35)
            fx('zap', 1600, 90, 1.1, .1, .9); fx('zap', 5200, 600, .9, .3, .6)
            punch(.28); sparkle(.2, .3)
        elif h == 21:
            # 脏小豆：大运冲撞，柴油机轰鸣 + 长按喇叭。
            fx('motor', 48, 96, 1.44, 0, 1.5)
            fx('air', 2200, 120, 1.2, .1, .5)
            fx('pop', 300, 290, .5, .12, .5)
            fx('pop', 380, 372, .45, .18, .4)
            punch(.6, .9)
            for i in range(3): fx('fire', 3200, 900, .18, .7+i*.18, .3)

    # ── 场地道具与机关：三个全局音，跟角色无关 ──
    elif e == 'item':
        # 拾取：干净的三音上行玻璃铃 + 一点空气，确认「拿到手了」。
        for i, n in enumerate([0, 7, 12]):
            p = notes(76+n)
            fx('glass', p, p, .34, i*.055, .74*.78**i)
        fx('air', 900, 5200, .18, 0, .22)
        sheen(clip, .02, .12, 4200, .12)
    elif e == 'pad':
        # 弹射：低频弹簧上扫 + 破空 + 短促金属叮，落点再补一记闷响。
        fx('pop', 130, 760, .34, 0, .82)
        fx('pop', 260, 1180, .26, .04, .5)
        fx('air', 900, 6200, .3, .02, .5)
        fx('metal', 1240, 1180, .18, .0, .3)
        whoosh(.34, .5, 1200, 300, .2)
        thump(clip, .40, .55, 108, 48, .26)
    elif e == 'mud':
        # 泥沼：潮湿的低频「噗叽」+ 黏稠的气泡，不刺耳但能听出被拖住。
        fx('soft', 150, 62, .30, 0, .78)
        fx('air', 700, 180, .26, .01, .34)
        thump(clip, 0, .45, 92, 44, .26)
        for i in range(3):
            fx('pop', 300+i*70, 170+i*40, .09, .10+i*.075, .28)
    # 收尾：短混响 + 轻微双层加厚（保留原作的梳状尾音，但只在长音上）。
    verb(clip, .07 if e == 'hit' else (.10 if e in ('mud', 'item', 'pad') else (.13 if e in ('a', 'heavy', 'hurt') else .2)), .5)
    if e not in ('step', 'hit', 'heavy', 'hurt', 'ui', 'mud'):
        for s, v in [(.046, .145), (.083, .083), (.157, .075)]:
            add(clip, clip.copy(), s, v)
    clip = np.tanh(clip)*np.minimum(1, np.arange(len(clip))[::-1]/(.03*R))
    clip *= .79/max(.04, np.max(np.abs(clip)))
    name = e if e in ('win', 'ui', 'item', 'pad', 'mud') else f'{h:02}_{e}'
    return name, clip


def write(name, clip):
    data = np.clip(clip, -1, 1)
    pcm = np.round(data*32767).astype('<i2')
    with wave.open(str(OUT/(name+'.wav')), 'wb') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(R)
        f.writeframes(pcm.tobytes())


EVENTS = ('a', 'e', 'q', 'step', 'hit', 'heavy', 'kill', 'hurt', 'spawn', 'death')


def render_sfx():
    for h in range(len(HEROES)):
        for e in EVENTS:
            name, clip = sfx(h, e)
            write(name, clip)
    for e in ('ui', 'win', 'item', 'pad', 'mud'):
        name, clip = sfx(0, e)
        write(name, clip)
    print('sfx', len(HEROES), 'heroes x', len(EVENTS), 'events')


def render_music():
    from scipy import signal
    import soundfile as sf
    global R
    def filt(x, b):
        return signal.sosfilt(signal.butter(2, np.clip(b, 35, R*.46), fs=R, btype='bandpass', output='sos'), x)
    def mhiss(t, b):
        x = filt(rng.standard_normal(len(t)), b)
        return x/(np.std(x)+1e-5)

    R = 32000
    def instrument(kind, n, d):
        f = notes(n)
        t = clock(d)
        ph = TAU*f*t
        if kind == 'bass':
            return (sin(ph)+.47*sin(ph*2)+.27*sin(ph*3)*exp(-10*t)+.1*sin(ph*5))*env(t, .005, 3.8, .056)
        if kind == 'keys':
            ph += .28*sin(t*TAU*4.25)
            return (sin(ph+.66*sin(2*ph)*exp(-12*t))+.39*sin(ph*1.004)+.18*sin(3.992*ph)*exp(-11*t))*env(t, .004, 4.7, .052)
        if kind == 'pad':
            return (sin(ph)+.57*sin(ph*1.006)+.26*sin(ph*2.004)+.08*sin(ph*4))*env(t, .23, .55, .18)
        if kind == 'lead':
            ph += .14*sin(t*TAU*5)*np.minimum(1, t*4)
            return (sin(ph+.38*sin(3*ph)*exp(-12*t))+.28*sin(ph*2.013)+.21*sin(ph*.499))*env(t, .009, 3.3, .047)
        if kind == 'pluck':
            return (sin(ph)+.46*sin(ph*2.015)+.38*sin(ph*3.91)*exp(-16*t)+.12*sin(ph*6.98)*exp(-28*t))*env(t, .003, 7.1, .065)
        if kind == 'kick':
            return np.tanh(1.4*sin(TAU*(54*t-2.45*exp(-48*t))))*env(t, .001, 11)+.15*mhiss(t, (980, 3400))*env(t, .001, 174)
        if kind == 'snare':
            return (.31*sin(TAU*(186*t-.55*exp(-35*t)))+.38*mhiss(t, (1050, 6200)))*env(t, .002, 18)
        if kind == 'hat':
            return mhiss(t, (6600, 13600))*env(t, .002, 4/d)
        if kind == 'wash':
            return mhiss(t, (2400, 10900))*np.sin(np.pi*t/d)**2

    def song(mode, tempo, bars):
        battle = mode == 'play'
        st = 15/tempo
        count = round(bars*16*st*R)
        backing = np.zeros((count, 2))
        drums = np.zeros_like(backing)

        def play(kind, n, start, d, gain, pan=0):
            sample = instrument(kind, n, d*st)
            idx = int(start*st*R) % count
            track = drums if kind in ['kick', 'snare', 'hat', 'bass'] else backing
            part = sample[:, None]*gain*np.sqrt([1-pan, 1+pan])
            end = idx+len(part)
            if end <= count:
                track[idx:end] += part
            else:
                track[idx:] += part[:count-idx]
                track[:end-count] += part[count-idx:]

        progression = [(35, [59, 62, 66, 69]), (31, [59, 62, 66, 69]), (38, [57, 62, 66, 71]), (33, [57, 61, 64, 71]),
                       (35, [59, 62, 66, 69]), (31, [55, 59, 62, 66]), (40, [59, 62, 64, 67]), (33, [57, 61, 64, 69])]
        lead = [
            [(0, 66, 3), (3, 69, 3), (6, 71, 5), (12, 74, 2), (14, 71, 2)],
            [(0, 69, 5), (6, 66, 3), (10, 62, 5)],
            [(0, 66, 3), (3, 69, 3), (6, 74, 4), (11, 76, 2), (14, 78, 2)],
            [(0, 76, 7), (10, 73, 3), (14, 69, 2)],
            [(0, 71, 3), (4, 71, 2), (7, 74, 3), (10, 78, 3), (14, 81, 2)],
            [(0, 78, 4), (6, 76, 4), (10, 74, 3), (14, 71, 2)],
            [(0, 67, 4), (4, 66, 3), (8, 64, 4), (14, 62, 2)],
            [(0, 64, 5), (6, 69, 5), (13, 64, 2), (15, 66, 1)]]
        for b in range(bars):
            t = b*16
            idx = b % 8
            section = b//8
            if mode == 'end':
                idx = [2, 3, 0, 1, 2, 5, 6, 7][idx]
            root, chord = progression[idx]
            thin = (section == 2 or (mode == 'menu' and section == 0))
            for k, n in enumerate(chord):
                play('pad', n, t, 18, .041, (k-1.5)*.51)
                for offset in ([2, 6, 10, 14] if battle and not thin else [0, 6, 12]):
                    play('keys', n, t+offset+.036*k, 2.25, .079 if k < 3 else .057, (1.5-k)*.41)
            for j in range(8):
                if thin or j % 2 == 0 or b % 4 == 3:
                    play('pluck', chord[[0, 2, 3, 1, 0, 3, 2, 1][j]]+12, t+j*2+.04*(j % 2), 3, .078 if thin else .054, .58*(-1)**j)
            if thin:
                pattern = [(0, 0, 5), (6, 7, 4), (12, 12, 3)]
            else:
                pattern = [(0, 0, 2), (3, 12, 2), (6, 0, 3), (10, 7, 2), (12, 0, 2), (14, 12, 1.8)]
            for at, x, length in pattern:
                play('bass', root+x, t+at, length, .32 if x == 0 else .21)
            if not (thin and b % 8 < 4):
                for k, n, d in lead[idx]:
                    at = t+k+(0 if k % 2 == 0 else .04)
                    play('lead', n, at, d+.38, .20)
                    if section == 3 or mode == 'end':
                        play('pluck', n+12, at+.03, d+.68, .078, -.3)
            if not (thin and b % 8 < 2):
                for k in ([0, 4, 8, 12] if battle and not thin else [0, 6, 10]):
                    if b % 8 == 7 and k >= 10:
                        continue
                    play('kick', 0, t+k, 2.6, .52)
                for k in [4, 12]:
                    play('snare', 0, t+k, 2.4, .50)
                    play('snare', 0, t+k+.109, 1.7, .18, -.47)
                for k in range(0, 16, 1 if battle and section in [1, 3] else 2):
                    play('hat', 0, t+k+.05*(k % 2), 1.54 if k % 4 == 2 else .56, .058 if k % 4 == 2 else .032, .32*(-1)**(k//2))
            if b % 8 == 7:
                play('wash', 0, t+8, 14, .082)
                for j in range(4):
                    play('snare', 0, t+12+j, 2, .15+j*.075, .19*j-.3)
        for samples, gain in [(int(st*3*R), .183), (int(st*6*R), .074), (1231, .082), (2381, .063)]:
            backing += np.roll(backing[:, ::-1], samples, axis=0)*gain
        duck = .79+.21*np.minimum(1, np.mod(np.arange(count)/R, 4*st)/.17)
        wave_data = drums+backing*duck[:, None]
        wave_data = np.tanh(wave_data*.94)
        wave_data *= .145/np.sqrt(np.mean(wave_data**2))
        edge = np.sin(np.linspace(0, np.pi/2, 64))[:, None]**2
        wave_data[:64] *= edge
        wave_data[-64:] *= edge[::-1]
        with sf.SoundFile(OUT/(mode+'.ogg'), 'w', R, 2, format='OGG', subtype='VORBIS') as file:
            for j in range(0, len(wave_data), 4096):
                file.write(wave_data[j:j+4096])
        print(mode, len(wave_data)/R)

    for mode, bpm, bars in [('menu', 108, 16), ('play', 132, 32), ('end', 120, 8)]:
        song(mode, bpm, bars)


if __name__ == '__main__':
    render_sfx()
    if '--music' in sys.argv:
        render_music()
