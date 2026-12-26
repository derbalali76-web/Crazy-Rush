"""أصوات اللعبة من تسجيلات حقيقية حرة الترخيص (المصادر في assets/audio/LICENSES.md).
التشغيل: SND_SRC=/مجلد/المصادر python3 tools/audio/build_real.py [اسم ...]   (numpy scipy ffmpeg)
كل طبقة: (ملف، بداية، طول، سرعة/نغمة، مستوى dB، تأخير، {خيارات})."""
import numpy as np, os, subprocess, sys
from scipy.signal import butter, sosfilt
SR = 32000; S = os.environ.get("SND_SRC", "/home/claude/snd"); OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio")
WF = "cc0/warfork-cc0/sounds/"; M = WF + "players/male/%s.ogg"; F = WF + "players/female/%s.ogg"; B = WF + "players/bobot/%s.ogg"
C1 = "cc0/80-CC0-creature-SFX/%s.ogg"; C2 = "cc0/80-CC0-creature-sfx-2/%s.ogg"; ES = "esc/audio/%s.wav"; PP = "pp/%s.mp3"; YEE = WF + "vsay/yeehaa.ogg"; HEY = "cc0/BB_Retail Therapy Sample Pack/Hey Ooooh.wav"
WD = "cc0/100-CC0-wood-metal-SFX/%s.ogg"; BF = "cc0/75-cc0-breaking-falling-hit-sfx/bfh1_%s.ogg"; BG = "cc0/25-CC0-bang-sfx/%s.ogg"; WA = "cc0/40-cc0-water-splash-slime-sfx/%s.ogg"; SW = "cc0/Micro Pack - Organic Wooshes/%s.wav"
KI = "cc0/kenney_impactsounds/Audio/%s.ogg"; KU = "cc0/kenney_interfacesounds/Audio/%s.ogg"; KC = "cc0/kenney_casinoaudio/Audio/%s.ogg"; KD = "cc0/kenney_digitalaudio/Audio/%s.ogg"
PZ = "cc0/kenney_musicjingles/Audio/Pizzicato jingles/jingles_PIZZI%s.ogg"; ST = "cc0/kenney_musicjingles/Audio/Steel jingles/jingles_STEEL%s.ogg"; WH = "cc0/bb - Slide Whistle (Aug 2021)/%s.wav"; LP = "cc0/30-cc0-sfx-loops/%s.ogg"; MS = "cc0/100-CC0-SFX/%s.ogg"; M2 = "cc0/100-cc0-sfx-2/sfx100v2_%s.ogg"; RP = "cc0/80-CC0-RPG-SFX/%s.ogg"; SF = "cc0/50-cc0-sci-fi-sfx/%s.ogg"
_c = {}
def load(p):
    if p not in _c:
        q = os.path.join(S, p); assert os.path.exists(q), q
        _c[p] = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", q, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout, np.float32).astype(float)
    return _c[p]
def flt(x, f, kind, o=2): return sosfilt(butter(o, f, kind, fs=SR, output="sos"), x)
def trim(x, db=-40):
    h = 160; e = np.sqrt(np.array([np.mean(x[i:i + h] ** 2) for i in range(0, max(1, len(x) - h), h)]) + 1e-12); k = np.where(e > e.max() * 10 ** (db / 20))[0]
    return x[max(0, k[0] * h - 64):min(len(x), (k[-1] + 1) * h + 320)]
def lay(l):
    p, a, d, r, db, t, *o = l; o = o[0] if o else {}; x = load(p) if 'raw' in o else trim(load(p)); x = x[int(a * SR):][:int(d * SR) if d else None]
    if r != 1: n = np.arange(0, len(x) - 1, r); x = np.interp(n, np.arange(len(x)), flt(x, min(15000, 15500 / r), "low") if r > 1 else x)
    if "lp" in o: x = flt(x, o["lp"], "low")
    if "hp" in o: x = flt(x, o["hp"], "high")
    if o.get("robot"): tt = np.arange(len(x)) / SR; m = np.abs(x).max() + 1e-9; x = np.tanh(2 * x / m) * (.6 + .4 * np.sign(np.sin(2 * np.pi * 55 * tt))); D = int(.011 * SR); y = x.copy(); y[D:] += .5 * x[:-D]; x = flt(y, 5200, "low")
    n = len(x); fi = int(o.get("fi", .003) * SR); fo = min(n, int(o.get("fo", .05) * SR)); x = x.copy(); x[:fi] *= np.linspace(0, 1, fi)[:n]; x[n - fo:] *= np.linspace(1, 0, fo) ** 1.4
    h = 800; e = max(np.sqrt(np.mean(x[i:i + h] ** 2)) for i in range(0, max(1, n - h), h // 2)); return np.concatenate([np.zeros(int(t * SR)), x / (e + 1e-9) * .25 * 10 ** (db / 20)])
def mix(ls, dur=None, lvl=.20, loop=False):
    L = [lay(l) for l in ls]; n = max(map(len, L)); y = np.zeros(n)
    for x in L: y[:len(x)] += x
    if dur and n > dur * SR: y = y[:int(dur * SR)]; k = int(min(.25, dur * .3) * SR); y[-k:] *= np.linspace(1, 0, k) ** 1.5
    y = flt(y, 70, "high"); y = y - .45 * flt(y, 5500, "high")          # أدفأ: بلا حدة مزعجة على سماعة الهاتف
    # الجهارة كما تسمعها سماعة الهاتف (ما فوق 250 هرتز) على أعلى 0.2 ثانية
    z = flt(y, 250, "high"); h = min(len(z), 6400); e = max(np.sqrt(np.mean(z[i:i + h] ** 2)) for i in range(0, max(1, len(z) - h + 1), 800)); y *= lvl / (e + 1e-9)
    # لا يطغى الجهير على السماعات الكبيرة: يُخفض ما دون 250 هرتز حتى لا يزيد الكل عن 1.35 من المطلوب
    lo = y - flt(y, 250, "high"); hi = y - lo; full = lambda q: max(np.sqrt(np.mean(q[i:i + h] ** 2)) for i in range(0, max(1, len(q) - h + 1), 800)); g = 1.
    while full(hi + g * lo) > 1.35 * lvl and g > .12: g *= .88
    y = hi + g * lo
    p = np.abs(y).max()
    if p > .8: y = np.where(np.abs(y) > .5, np.sign(y) * (.5 + .42 * np.tanh((np.abs(y) - .5) / .42)), y)
    return y
V = dict(          # الشخصيات: ممثلون مختلفون بنغمات مختلفة
 fox=dict(laugh=(ES % "5-244526-A-26", 1.62, 1.35, 1.12), punch=(M % "jump_2", 0, 0, 1.15), hurt=(PP % "boss_ow", 0, 0, 1.12), fall=(M % "falldeath", 0, 0, 1.2), win=(YEE, 0, 0, 1.12), hi=(HEY, 0, .68, 1.12), jump=(M % "jump_1", 0, 0, 1.2)),
 zain=dict(laugh=(ES % "4-164243-A-26", .98, 1.0, .9), punch=(M % "jump_1", 0, 0, 1.3), hurt=(PP % "boss_ow", 0, 0, 1.32), fall=(M % "falldeath", 0, 0, 1.42), win=(YEE, 0, 0, 1.3), hi=(HEY, 0, .68, 1.3), jump=(M % "jump_2", 0, 0, 1.38)),
 ziko=dict(laugh=(ES % "5-259514-A-26", 3.66, 1.2, 1.0), punch=(M % "pain75", 0, 0, 1.12), hurt=(M % "pain50", 0, 0, 1.0), fall=(M % "death", 0, 0, 1.05), win=(YEE, 0, 0, 1.0), hi=(C1 % "ooh", 0, 0, 1.15), jump=(M % "jump_2", 0, 0, 1.0)),
 bombo=dict(laugh=(ES % "1-36164-B-26", .72, 1.35, 1.45), punch=(C1 % "cute_08", 0, 0, 1.0), hurt=(M % "pain50", 0, 0, 1.15), fall=(M % "falldeath", 0, 0, 1.1), win=(HEY, .72, .95, 1.15), hi=(C1 % "cute_02", 0, 0, .92), jump=(C2 % "misc_12", 0, 0, .9)),
 robo=dict(laugh=(ES % "1-73123-A-26", .14, 1.1, .95, 1), punch=(M % "pain75", 0, 0, 1.0, 1), hurt=(B % "pain50", 0, 0, 1.05), fall=(B % "falldeath", 0, 0, 1.05), win=(YEE, 0, 0, 1.05, 1), hi=(HEY, 0, .68, 1.0, 1), jump=(B % "dash_1", 0, 0, 1.15)),
 lulu=dict(laugh=(ES % "4-164243-A-26", 3.18, 1.1, .97), punch=(F % "jump_2", 0, 0, 1.2), hurt=(F % "pain100", 0, 0, 1.2), fall=(F % "falldeath", 0, 0, 1.2), win=(ES % "3-118487-A-26", .98, 1.0, 1.2), hi=(C1 % "cute_06", 0, 0, 1.18), jump=(F % "jump_2", 0, .2, 1.3)),
 sosu=dict(laugh=(ES % "1-72695-A-26", .96, 1.2, 1.0), punch=(F % "dash_2", 0, 0, 1.08), hurt=(F % "pain50", 0, 0, 1.08), fall=(F % "falldeath", 0, 0, 1.02), win=(ES % "4-164243-A-26", .12, 1.0, 1.02), hi=(C1 % "cute_06", 0, 0, .98), jump=(F % "jump_1", 0, 0, 1.1)),
 dino=dict(laugh=(ES % "1-33658-A-26", .44, 1.0, .72), punch=(C1 % "grunt_05", 0, 0, .85), hurt=(C1 % "troll_02", 0, 0, .9), fall=(M % "falldeath", 0, 0, .74), win=(YEE, 0, 0, .76), hi=(C1 % "troll_01", 0, 0, .9), jump=(C1 % "grunt_04", 0, .35, .85)),
 bibo=dict(laugh=(ES % "3-118487-A-26", .98, 1.3, 1.5), punch=(C2 % "misc_12", 0, 0, 1.25), hurt=(F % "pain50", 0, 0, 1.45), fall=(C1 % "cute_09", 0, 0, 1.15), win=(C1 % "cute_05", 0, 0, 1.3), hi=(C1 % "cute_08", 0, 0, 1.35), jump=(C2 % "misc_12", 0, 0, 1.5)),
 batboot=dict(laugh=(ES % "1-36164-B-26", 1.90, 1.2, 1.5), punch=(C1 % "weird_02", 0, 0, 1.05), hurt=(C1 % "cute_01", 0, 0, .95), fall=(F % "death", 0, 0, 1.15), win=(HEY, .72, .95, 1.38), hi=(C1 % "cute_10", 0, 0, 1.15), jump=(C2 % "misc_12", 0, 0, 1.15)),
 kung=dict(laugh=(ES % "3-119459-A-26", .64, 1.1, .95), punch=(M % "pain75", 0, 0, .92), hurt=(M % "pain100", 0, 0, .92), fall=(M % "falldeath", 0, 0, .9), win=(YEE, 0, 0, .9), hi=(HEY, 0, .68, .88), jump=(M % "jump_1", 0, 0, .92)),
 arthur=dict(laugh=(ES % "1-33658-A-26", .26, 1.3, .85), punch=(C1 % "troll_03", 0, 0, .92), hurt=(PP % "boss_ow", 0, 0, .84), fall=(M % "death", 0, 0, .86), win=(YEE, 0, 0, .83), hi=(C1 % "troll_03", 0, 0, .8), jump=(M % "dash_2", 0, 0, .95)))
VMAX = dict(laugh=1.35, punch=.5, hurt=.5, fall=1.5, win=1.3, hi=.6, jump=.3)
FX = dict(          # الاسم: (الطبقات، أقصى طول، الجهارة)
 click=([(KU % "drop_003", 0, 0, .9, 0, 0)], .1, .16), beep=([(MS % "bell_02", 0, .25, .55, -8, 0, dict(lp=2600)), (KU % "glass_001", 0, 0, .66, 0, 0), (KU % "drop_003", 0, 0, .8, -2, 0)], .3, .17), go=([(MS % "bell_02", 0, 0, .82, -4, 0, dict(lp=3600)), (PZ % "08", 0, 0, 1.3, -1, 0)], .75, .20),
 card=([(KC % "cardSlide1", 0, 0, 1, 0, 0), (SW % "Swish 4", 0, 0, 1, -6, 0)], .35, .14), coin=([(KU % "glass_002", 0, 0, 1.0, 0, 0), (KU % "glass_001", 0, 0, 1.335, 0, .06), (RP % "item_coins_01", 0, .2, 1, -13, 0)], .34, .15),
 gift=([(PZ % "13", 0, 0, 1.25, 0, 0)], .5, .17), rankup=([(PZ % "10", 0, 0, 1.25, 0, 0)], .62, .17), rankdown=([(PZ % "16", 0, 0, .95, 0, 0)], .45, .14), magic=([(ST % "10", 0, 0, 1.2, 0, 0), (SW % "Gentle Swish", 0, 0, 1, -9, 0)], .9, .17),
 cheer=([(ES % "5-221568-A-22", 0, 3.4, 1, 0, 0, dict(fi=.12, fo=1.4))], 3.4, .17),
 punch=([(PP % "mx_cpunch", 0, 0, 1, 0, 0), (KI % "impactPunch_heavy_001", 0, 0, 1, 3, 0), (KI % "impactPunch_medium_003", 0, 0, 1.2, -3, .005)], .35, .24), hurt=([(KI % "impactPunch_medium_002", 0, 0, 1.1, 2, 0), (PP % "mx_boing", 0, .3, 1.05, -7, .03)], .4, .18), stomp=([(KI % "impactPlate_heavy_002", 0, .4, .7, -2, 0), (KI % "impactPunch_heavy_000", 0, 0, .7, 4, 0), (BF % "rock_falling_03", 0, .5, .8, -10, .05)], .65, .22),
 swing=([(SW % "Classic Swish 1", 0, 0, 1, 0, 0)], .28, .15), throw=([(SW % "Swish 2", 0, 0, .95, 0, 0), (KU % "drop_002", 0, 0, 1.1, -8, 0)], .32, .16), near=([(SW % "Swish 4", 0, 0, 1.15, 0, 0)], .25, .12),
 jump=([(KD % "phaseJump4", 0, .3, 1.1, -5, 0, dict(lp=2600)), (SW % "Swish 4", 0, 0, 1.1, -2, 0)], .3, .13), land=([(KI % "impactSoft_medium_001", 0, 0, 1, 0, 0), (KI % "footstep_grass_002", 0, 0, .9, -6, 0)], .25, .14), boing=([(PP % "mx_boing", 0, 0, 1, 0, 0), (MS % "spring_05", 0, 0, 1.2, -4, 0)], .55, .17),
 boost=([(SW % "Swish 3", 0, 0, .8, 0, 0), (KD % "phaserUp3", 0, 0, .75, -9, 0, dict(lp=2200))], .75, .16), rocket=([(SF % "rocket_01", 0, 1.1, 1.3, -3, 0, dict(hp=260, lp=4000, fo=.35)), (SW % "Swish 3", 0, 0, .7, 0, 0)], .95, .17),
 fall=([(WH % "Fast Drop", .1, .6, .8, 0, 0, dict(lp=3000, fo=.15))], .8, .13), warp=([(WH % "Quick Rise 2", 0, 0, .62, -6, 0, dict(lp=2500, fo=.2)), (SW % "Swish 3", 0, 0, .75, 0, .05)], .9, .14),
 crate=([(WD % "wood_breaking_01", 0, 0, 1, 0, 0), (KI % "impactPlank_medium_001", 0, 0, 1, 3, 0), (KI % "impactWood_heavy_001", 0, 0, 1, 0, 0)], .5, .18), rail=([(KI % "impactMetal_light_002", 0, 0, .9, 0, 0), (WD % "metal_spring_01", 0, .4, .8, -14, .03, dict(lp=4500))], .4, .13),
 splash=([(WA % "splash_05", 0, 0, 1, 0, 0), (WA % "splash_03", 0, 0, .9, 0, 0)], .9, .17), ice=([(KI % "impactGlass_medium_001", 0, 0, .9, 3, 0), (BF % "glass_breaking_02", 0, 0, .7, -4, 0, dict(lp=5000)), (KU % "glass_001", 0, 0, .9, -8, .03), (BF % "glass_breaking_04", 0, 0, .7, -10, .08, dict(lp=5000))], .9, .14),
 fire=([(RP % "spell_fire_07", 0, 0, .75, 0, 0), (RP % "spell_fire_05", .2, .7, .8, -6, .05, dict(lp=4000))], .85, .17), firework=([(BG % "fw_05", 0, 0, 1, 0, 0), (BG % "fw_04", .5, 1.0, 1, -8, .15)], 1.1, .17), meteor=([(BG % "bang_10", 0, 0, .7, 0, 0), (BF % "rock_falling_03", 0, 0, .7, -8, .1)], 1.2, .19), rumble=([(BG % "bang_03", 0, 0, .4, -3, 0, dict(lp=1200)), (M2 % "thunder_01", 0, 3.4, .7, 0, 0, dict(lp=900, fo=1.6))], 3.4, .15),
 thunder=([(ES % "4-156993-A-19", 2.28, 1.3, 1, 0, 0, dict(raw=1, fo=.6)), (BG % "bang_09", 0, 0, .8, -5, 0)], 1.2, .19), zap=([(LP % "machine_04", 0, .35, 1.1, 0, 0, dict(lp=5000)), (BF % "breaking_03", 0, .3, 1.2, -3, 0)], .5, .14), shield=([(WA % "bubble_01", 0, 0, .9, 0, 0), (ST % "09", 0, 0, 1.2, -7, .03)], .75, .15), bees=([(ES % "3-104761-B-7", 0.05, 1.5, 1.3, 0, 0, dict(raw=1, hp=120, fi=.08, fo=.35))], 1.1, .13), squawk=([(ES % "4-188287-A-9", .02, .45, 1.15, 0, 0)], .55, .15))
# حلقات متصلة بلا نقرة: (ملف، بداية، طول الحلقة، سرعة، ترشيح من-إلى، RMS)
LOOPS = dict(jet=(ES % "3-117504-A-16", .5, 3.2, 1.15, 160, 2600, .13), river=(WA % "loop_water_01", .1, 2.8, .9, 150, 4500, .09), carve=(M2 % "air_01", .3, 1.9, .75, 300, 4200, .09), cart=(LP % "ambient_03", 1.0, 3.2, 1.25, 110, 3200, .11))
def loop(p, a, d, r, lo, hi, rms):
    x = load(p); n = np.arange(int(a * SR), len(x) - 1, r); x = np.interp(n, np.arange(len(x)), x); x = flt(flt(x, lo, "high"), hi, "low"); N = int(d * SR); X = int(.35 * SR); assert len(x) >= N + X, (p, len(x) / SR)
    x = x[:N + X]; e = np.sqrt(np.convolve(x * x, np.ones(6400) / 6400, "same")) + 1e-6; x = x / e ** .6; w = np.linspace(0, 1, X); y = x[:N].copy(); y[:X] = x[:X] * np.sqrt(w) + x[N:] * np.sqrt(1 - w); y *= rms / np.sqrt(np.mean(y * y)); return np.clip(y, -.9, .9)
def hoof():          # أربع خطوات على رمل صلب، طولها ثابت لتطابق سرعة الركض
    y = np.zeros(int(.72 * SR))
    for i in range(4):
        x = lay((KI % "footstep_wood_%03d" % i, 0, .15, 1.2, -3 * (i % 2), 0)); x += 0; z = lay((KI % "footstep_grass_%03d" % i, 0, .15, .9, -5, 0)); k = int(.18 * i * SR); m = max(len(x), len(z)); q = np.zeros(m); q[:len(x)] += x; q[:len(z)] += z; y[k:k + m] += q[:len(y) - k]
    y = flt(y, 110, "high"); return y * .11 / np.sqrt(np.mean(y * y))
def save(y, name):
    p = os.path.join(OUT, name + ".ogg"); subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "libvorbis", "-q:a", "3", p], input=y.astype(np.float32).tobytes(), check=True)
def main(want):
    os.makedirs(OUT + "/voice", exist_ok=True)
    for n, (l, d, v) in FX.items():
        if not want or n in want: save(mix(l, d, v), "s_" + n)
    for n, a in LOOPS.items():
        if not want or n in want: save(loop(*a), "s_" + n)
    if not want or "hoof" in want: save(hoof(), "s_hoof")
    for c, ks in V.items():
        if want and c not in want: continue
        for k, a in ks.items():
            o = dict(fi=.004, fo=.09, lp=6500)
            if len(a) > 4: o["robot"] = 1
            save(mix([(a[0], a[1], a[2], a[3], 0, 0, o)], VMAX[k], .19 if k != "jump" else .15), "voice/%s_%s" % (c, k))
if __name__ == "__main__": main(sys.argv[1:])
