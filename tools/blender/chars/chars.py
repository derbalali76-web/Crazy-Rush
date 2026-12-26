"""الشخصيات الاثنتا عشرة وأزياؤها. كل دالة f(c) تعيد (القطع، منطقة الوجه). c=0 الأساسي، 1..6 بترتيب CostumeStoreScreen.COSTUMES."""
from face import *

SKIN, SKIN2 = '#f9b37c', '#ffc9a0'


class KF:
    """مواصفات وجه طفل: العينان والحاجبان والفم ثلاثية الأبعاد، ولوحة v لما يُرسم على الجلد (ندبة، قناع)."""
    def __init__(s, **k): s.__dict__.update(k)
    def __getattr__(s, n): return getattr(s.__dict__['v'], n)


def kid_eyes(iris, brow_c, lash=False, ang=.30, w=20, h=23.5, bw=20, bth=3.2, mouth='teeth', z=0, drop=3.4, ex=16.0, line='#1a0f14', look=(.6, 0), extra=None, brow_z=16.2, lid=None, bx=5.0):
    v = Cv(76, 56, 12)
    if extra: extra(v)
    return KF(v=v, iris=iris, brow_c=brow_c, lash=lash, ang=ang, w=w, h=h, bw=bw, bth=bth, mouth=mouth, z=z, drop=drop, ex=ex, line=line, brow_z=brow_z, lid=lid, bx=bx)


def face_head(jaw=1.0, girl=False):
    """رأس طفل بخدين ممتلئين وذقن صغيرة وتجويف خفيف للعينين وأنف بارز كما في الصور."""
    c = U(ell((0, 0, 146), (36, 33, 31.5)), MIR(ell((13.0 * jaw, 12, 130), (17.5, 18.5, 14.0))), ell((0, 14, 122), (14.5 * jaw, 17, 10.5)), k=12)
    c = SUB(c, MIR(ell((15, 41, 142), (12, 10.5, 12))), k=7)
    return U(c, ell((0, 33.0, 130.6), (2.9, 3.2, 2.3) if girl else (3.6, 3.8, 2.9)), k=4)


def kid(sk, e, ears=True, jaw=1.0, blush='#ff7a5a'):
    girl = jaw < 1; H = face_head(jaw, girl); hp = face_decal(kid_skin(sk, blush), e.v.img())
    M = {'teeth': lambda: Mouth(H, 123.4, 10.4, 3.0, 5.2, 1.1, .8, depth=10), 'open': lambda: Mouth(H, 124.6, 9.4, 3.0, 8.0, .5, .3, depth=10)}[e.mouth]()
    base.FACE_W['m'] = M; INFO.update(gap=M.gap, smile=e.mouth); M.cut(hp)
    E = eyes(H, hp, 15.0, 139.5 + e.z, (e.w * .5, 6.4, e.h * .5), 2.4, e.iris, e.lid or sk, e.line, e.ang, .52 if girl else .46, e.lash, brow_=(e.brow_c, e.bx, e.bw * 1.05, 137 + e.brow_z + e.z, e.drop, e.bth * 1.25) if e.brow_c else None)
    L = [P_('head', SUB(H, M.hole(), k=1.3), hp, 'face', .8, 3.0, 1.0)] + E + M.parts(3.7 if e.mouth == 'teeth' else 2.3, 2.2 if e.mouth == 'teeth' else 0)
    if e.__dict__.get('mask'):
        P = [(0, 4.6), (10, 10.6), (24, 13.4), (35, 10.6), (37, 2), (31, -8), (18, -12), (7, -8.4), (0, -4.4)]; P = P + [(-x, y) for x, y in P[::-1][1:-1]]; q = bez([P[-1]] + P + [P[0]], 60)[:, [0, 2]] if False else np.array(P, f32); g = lambda P_: poly2(q, P_[:, 0], P_[:, 2] - 140.5); eye_ = MIR(ell((15.0, surf(H, 15, 139.5) - 2.4, 139.5), (9.6, 20, 9.6), (0, 0, -20)))
        L.append(P_('dmask', SUB(Node(lambda P_: np.maximum(np.maximum(H(P_) - 1.3, g(P_) * .8), -P_[:, 1]), (-38, 0, 124), (38, 44, 158)), eye_, k=.8), Paint(e.mask[0], .75).line(Node(g, [-INF] * 3, [INF] * 3), 2.2, e.mask[1], .8), 'head', .7, 1.0, hide=2))
    if ears: L.append(P_('ears', kid_ears(), Paint(sk).fill(MIR(ell((40, .5, 137), (3.6, 4, 6))), '#e58a58', w=1.0), 'head', .8, .6))
    return L


# ================================================================== بومبو
def bombo_hair(low=False, flat=False):
    hc = '#6b2f16'; cap = INT(OFF(kid_head(), 2.0), plane(0, .62, -1, -140.5), k=1.5)
    if low: return [P_('hair', cap if flat else U(cap, *hair_spikes([(-112, -6, 12, 6.4, (-.3, -.3, -1.0)), (112, -6, 12, 6.4, (.3, -.3, -1.0)), (-140, -10, 14, 7, (-.2, -.3, -1.1)), (140, -10, 14, 7, (.2, -.3, -1.1)), (180, -10, 15, 7.6, (0, -.3, -1.2)), (-160, -12, 13, 7, (-.1, -.3, -1.1)), (160, -12, 13, 7, (.1, -.3, -1.1))]), k=3), Paint(hc, .4).strands((0, -4, 146), .2), 'head', 1.05, 1.2)]
    rows = [(-46, 50, 22, 7.6, (-.35, -.1, 1.0)), (-22, 56, 29, 9, (-.10, -.15, 1.2)), (6, 58, 33, 9.6, (.16, -.1, 1.2)), (34, 55, 28, 9, (.42, -.15, 1.2)), (-70, 62, 26, 8.4, (-.4, -.4, 1.0)), (0, 80, 30, 9.6, (.1, -.7, 1.0)), (70, 60, 27, 8.4, (.45, -.4, 1.0)), (-125, 58, 28, 9, (-.3, -.7, .9)), (180, 64, 30, 9.6, (0, -.8, .9)), (125, 58, 28, 9, (.3, -.7, .9)),
            (-90, 34, 17, 6.6, (-.4, -.6, .7)), (90, 34, 17, 6.6, (.4, -.6, .7)), (-118, 26, 21, 7.8, (-.4, -.6, .5)), (118, 26, 21, 7.8, (.4, -.6, .5)), (-150, 34, 25, 8.6, (-.3, -.8, .6)), (150, 34, 25, 8.6, (.3, -.8, .6)), (180, 38, 27, 9, (0, -.9, .7)), (-135, -2, 14, 6.6, (-.4, -.5, -.5)), (135, -2, 14, 6.6, (.4, -.5, -.5)), (-162, -8, 15, 7, (-.2, -.5, -.6)), (162, -8, 15, 7, (.2, -.5, -.6)), (180, 4, 17, 7.6, (0, -.8, -.2))]
    return [P_('hair', U(cap, *hair_spikes(rows), k=3.0), Paint(hc, .45).grad(2, 150, 210, '#5a2612', '#9a481f', .9).strands((0, -4, 146), .20), 'head', 1.05, 2.0)]


def headtails(red, z=150): return [P_('knot', ell((0, -36.5, z), (4.2, 3.2, 4.6)), red, 'head', .8, .3), P_('tails', U(ribbon([(0, -36, z), (-8, -50, z - 1), (-13, -66, z - 9), (-20, -84, z - 5)], [3.2, 6.0, 7.2, 5.4]), ribbon([(0, -36, z - 1), (7, -48, z - 7), (10, -62, z - 18), (18, -78, z - 19)], [3.0, 5.4, 6.4, 4.8])), Paint(red, .3).fur(.10, 5), 'hair', .8, 1.0, hide=.8)]


def gloves(red, white=WH, stripe=True):
    p = Paint(white, .5)
    if stripe: p.line(half((0, 1, 0), 0), 2.6, red).fill(MIR(XF(slab(2, -1.2, 1.2), (0, 0, 0), A(UA + FA - 5), ARMROT)), red)
    return [P_('gloves', boxing_glove(), Paint(red, .92), 'forearm', .9, 1.2), P_('cuffs', cuff(UA + FA - 9, UA + FA - .5, 7.4, 1.4, .8), p, 'forearm', .8, .8)]


def bombo(c=0):
    b = Body(SKIN); v = kid_eyes(('#4a200c', '#c8702a'), '#3a1c10', w=18.5, h=20.5, brow_z=11.6, bth=3.6, bx=4.0); v.c.save(); v.c.translate(-25.5, -7); v.c.rotate(.35); v.poly([(-4, -2), (4, -2), (4, 2), (-4, 2)]).fill('#f5c08a', keep=True).stroke('#c97a40', .4); v.c.restore()
    L = kid(SKIN, v, c not in (4, 5)); red = '#e01f22'
    side = P_('sideburn', MIR(chain([(34.5, 8, 146), (34.2, 10, 138), (32.6, 12, 131)], [3.0, 2.6, .5], ((1, 0, 0), .5))), Paint('#3e1d10'), 'head', .8, .25)
    skinarm, skinleg = arms(b, SKIN), legs(SKIN)
    if c == 0:
        tank = SUB(slab(2, 40, 104), ell((0, 6, 108), (10.5, 40, 17)), MIR(ell((29, 0, 101), (11.0, 40, 22)))); tp = Paint(SKIN).fill(tank, WH).line(tank, 1.3, red).decal(emblem('star', 15, red), (0, 14, 84), (19.5, 19.5)).decal(emblem('star', 17, red), (0, -14, 84), (22, 22), d=(0, -1, 0))
        L += bombo_hair() + [side, P_('band', headband(156, 37.4, -.5, 5.2, .925, -9), Paint(red, .3).line(XF(half((0, 0, 1), 0), (0, 0, 0), (0, 0, 157.6), (-9, 0, 0)), .6, '#ff6a5a'), 'head', .9, .8)] + headtails(red)
        L += [P_('torso', INT(b.T, slab(2, 63, 120)), tp, 'hips'), shorts(b, red, hem=WH, side=WH), skinarm, skinleg, socks(WH, red)] + belt(b, 66.5, '#8a1218', 2.4, '#f2f2f8', 'star') + gloves(red) + shoes(red, WH, WH, 'star', edge='#d8dae8', tongue=WH)
    elif c == 1:      # الحارس الملكي
        t = Paint('#17171f').fur(.22, 2.6); L += bombo_hair(True) + [side, P_('bearskin', FURRY(U(chain([(0, -2, 164), (0, -3, 190)], [35.5, 31], ((0, 1, 0), .92)), k=1), 1.8, 4), t, 'head', 1.3, 1.5)] + [P_('chin', INT(tor((0, 2, 139), 33.5, 1.2, (90, 0, 0), 1.0, 1.4), slab(2, 100, 140)), Paint(GOLD, .8), 'head', .8, .5), P_('badge', prism([(x * 8, z * 8) for x, z in [(-.8, -.6), (-1, .6), (-.4, .1), (0, .9), (.4, .1), (1, .6), (.8, -.6)]], 1.4, (0, 34.5, 176), None, .5, 1.0), Paint(GOLD, .9), 'head', .8, .5)]
        p = Paint(red, .2).fur(.05, 5).line(slab(0, -.2, .2), 1.4, GOLD, .8)
        for z in (76, 82, 88, 94): p.line(INT(slab(2, z, z + .2), slab(0, -9, 9), half((0, -1, 0), 0)), 1.3, GOLD, .8)
        L += [top(b, red, 2.2, (60, 104), (8, 6), None, p), coat_skirt(b, red, GOLD, 50, 70, .35), sleeves(red), cuffs(GOLD, line=red), pants(b, '#1c1c2a', paint=Paint('#1c1c2a').fill(INT(slab(1, -1.6, 1.6), Node(lambda P: 9 - np.abs(P[:, 0]), [-INF] * 3, [INF] * 3)), red)), epaulettes()] + belt(b, 67, WH, 2.6, GOLD, out=1.6) + gloves(red, GOLD, False)[:1] + boots('#15151d', '#15151d', GOLD, 32, gloss=.9)
    elif c == 2:      # الفايكينغ
        L += bombo_hair(True) + [side] + viking(); L += [P_('torso', b.T, Paint(SKIN), 'hips'), chestplate(b, '#2f5fb8', GOLD, None), skinarm, collar_fur(b, '#a87848', 97, 17.5, 7.5), coat_skirt(b, '#6b4526', '#a87848', 46, 70, 0, .02), pants(b, '#4a5a78')] + pauldrons('#2f5fb8') + belt(b, 67, '#5a3416', 3.0, GOLD, 'star6', out=1.4) + gloves('#c0502a', '#a87848', False) + boots('#6b4526', '#3a2412', '#a87848', 30, None, None, '#a87848')
    elif c == 3:      # الملاكم الذهبي
        g = '#ffb60a'; L += [side, *hood(g, '#8a5200', open_=(30, 25), paint=Paint(g, .7).fur(.08, 6).decal(emblem('star', 15, '#3a2408'), (0, 36, 172), (19.5, 19.5), d=(0, 1, .7), depth=12), point=6), *bombo_hair(True, True)]
        L += [P_('torso', INT(b.T, slab(2, 63, 120)), Paint(SKIN), 'hips'), top(b, g, 2.2, (62, 100), (14, 14), frontgap(5, .16), Paint(g, .7).fur(.08, 6).decal(emblem('star', 20, '#3a2408'), (0, -18, 84), (26, 26), d=(0, -1, 0))), coat_skirt(b, g, '#8a5200', 44, 72, .45, paint=Paint(g, .7).fur(.08, 6)), short_sleeves(g, '#8a5200', 17), skinarm, skinleg, shorts(b, '#3a2408', hem=g), socks(WH, g)] + belt(b, 67, GOLD, 4.0, GOLD, 'star', '#3a2408', 7.5, 6, '#fff0b0') + gloves(g, '#fff0b0', True) + shoes(g, WH, '#fff0b0', 'star', '#3a2408', edge='#d8dae8')
    elif c == 4: L += bombo_hair(True) + winter_hat('#2f7ae8', gog=('#7a5a3a', '#ff9a2a', '#5a4030')) + parka(b, '#2f7ae8', WH, em=('snow', WH), scarf_=('#ff8a1a', '#ffd23a')) ; L = [q for q in L if q.name != 'hands'] + gloves('#2f7ae8', WH, True)[:1]
    elif c == 5: L += bombo_hair(True, True) + samurai(); L += [top(b, '#2a1a1e', 1.6), chestplate(b, '#b51f22', GOLD, None, 3.2), sleeves('#2a1a1e'), coat_skirt(b, '#b51f22', GOLD, 44, 72, .22, .02, bone='shorts'), pants(b, '#2a1a1e')] + pauldrons('#b51f22', GOLD, 1.12) + belt(b, 68, '#e8b020', 3.2, None, out=2.6) + gloves(red, GOLD, False) + boots('#b51f22', '#2a1a1e', GOLD, 31)
    elif c == 6: L += bombo_hair(True, True) + [side, P_('band', headband(153, 37.0, -.5, 4.2, .925, -6), Paint(red, .3), 'head', .9, .6)] + shell_helmet(WH, (31, 26), 141, 6.5, '#2f6ae8') + ear_discs(WH, '#ffd23a') + spacesuit(b); L = [q for q in L if q.name != 'hands'] + gloves('#2f5fe0', WH, False)[:1]
    return L, FACE


# ================================================================== زيكو
def ziko_head(b1, navy, em='star', emc='#e6ebf5', tails=True, plain=False, iris=('#0a3ab0', '#4ab8ff')):
    H = U(face_head(1.0), ell((0, 5, 127), (28, 27, 17)), k=8); H = U(H, ell((0, 31, 128), (9, 6, 9)), k=8)
    slot = Node(lambda P: np.where(P[:, 1] > 0, (np.sqrt((P[:, 0] / 31) ** 4 + ((P[:, 2] - 143.0) / 11.0) ** 4) ** .5 - 1) * 14, 9.), [-60, 0, 100], [60, 60, 200]); mask = ell((0, 32, 121), (34, 30, 16.0))
    hp = Paint(SKIN); hp.fill(Node(lambda P: -slot(P), slot.lo, slot.hi), b1).fill(INT(mask, half((0, -1, 0), -2)), navy).line(slot, .7, navy); hp.L.append(lambda P, N, C, A: (C * (1 + .06 * np.sin((P[:, 2] + .3 * np.abs(P[:, 0])) * .9) * (P[:, 2] < 134))[:, None], A))
    base.FACE_W['m'] = Mouth(H, 125, 11, 1.0, 4.0, spread=1.1); INFO.update(gap=4.0, mask=1); E = eyes(H, hp, 15.0, 142.0, (9.6, 6.4, 9.6), 2.4, iris, SKIN, ang=.42, open_=.40, brow_=('#241c30', 4.0, 21, 151.0, 4.6, 4.0)); L = [P_('head', H, hp, 'face', .85, 2.2)] + E
    if plain: return L
    L.append(P_('cap', INT(OFF(SK, 2.6), plane(0, .10, -1, -160)), Paint(b1, .2).fur(.07, 8).line(slab(0, -.1, .1), .5, '#0a1a5a', k=.4), 'head', 1.0, .9)); L.append(P_('band', headband(160, 37.0, -.5, 6.4, .93, -5), Paint(navy, .25).fur(.06, 5), 'head', .9, .9)); L.append(P_('emb', prism(star_pts(0, 0, 9.5, .5, 5), 1.5, (0, 35.5, 161), (6, 0, 0), .7, 1.2), Paint(emc, .9), 'head', .8, .6))
    if tails:
        L.append(P_('pony', U(curve([(0, -24, 172), (-5, -40, 184), (-10, -58, 180), (-13, -76, 160)], [4.5, 9.5, 11, .8], 14, ((1, .2, 0), .7)), curve([(2, -24, 170), (7, -42, 172), (11, -58, 160), (12, -72, 144)], [4, 8, 8.6, .8], 14, ((1, -.2, 0), .7)), k=2), Paint(b1, .25).fur(.16, 5, (0, 1, -.4)), 'hair', .95, 1.3)); L.append(P_('tie', tor((0, -26, 173), 4.6, 2.2, (55, 0, 0)), navy, 'head', .8, .4))
        L.append(P_('bandtails', U(ribbon([(0, -35, 158), (-10, -50, 156), (-18, -68, 146), (-28, -86, 152)], [4, 7.4, 8.6, 6.6]), ribbon([(0, -35, 156), (6, -50, 148), (9, -66, 134), (18, -82, 132)], [3.6, 6.8, 7.8, 5.6])), Paint(b1, .25).fur(.10, 6), 'hair', .85, 1.1, hide=.8))
    return L


def ninja_body(b, b1, navy, sash, wrap=WH, em='star', emc='#e6ebf5', skinhand=SKIN, shoe=None):
    p = Paint(b1, .15).fur(.06, 5).fill(INT(MIR(plane(1.0, 0, -.55, -47)), half((0, -1, 0), 0), slab(2, 84, 110)), navy).line(INT(plane(1, 0, -.55, -44), half((0, -1, 0), 0)), 1.0, '#0a1a5a', k=.6)
    L = [top(b, b1, 1.8, (60, 103), (9, 6), None, p), coat_skirt(b, b1, None, 47, 70, .20, .02, bone='shorts'), short_sleeves(b1, None, 15), arms(b, SKIN, paint=Paint(SKIN).fill(MIR(XF(slab(2, -26, -19), (0, 0, 0), SH, ARMROT)), wrap).fill(MIR(XF(slab(2, -24, -21.6), (0, 0, 0), SH, ARMROT)), navy)), cuffs(wrap, UA + FA - 12, UA + FA - 1, 7.4, .5, .3, navy), hands(navy, 1.0, .3, skinhand),
         pants(b, navy, (11.4, 9.4, 8.2), 24, Paint(navy).fill(slab(2, 44, 48.5), wrap)), kneepads('#2a3052')] + shoes(shoe or b1, WH, None, em, WH, None, WH, edge='#c8cde0', high=27, panel=None)
    L.append(P_('ankle', MIR(tor((14.8, -3.6, 28), 8.8, 2.0, (0, 0, 0), 1, 1.8)), Paint(wrap, .4), 'shin', .8, .6))
    sp = Paint(sash, .25).fur(.08, 5); L.append(P_('sash', U(tor((0, 0, 67), b.R + 1.6, 1.8, None, b.sq + .02, 2.2), chain([(b.R * .98, 7, 96), (6, 18.5, 84), (-9, 18, 73), (-15, 11, 68)], 2.6, ((0, 1, 0), .5)), chain([(b.R * .98, -5, 97), (6, -18, 86), (-9, -18, 74), (-15, -11, 68)], 2.6, ((0, 1, 0), .5)), k=1), sp, 'hips', .85, 1.1))
    L.append(P_('sashtails', U(ribbon([(-12, -14, 67), (-16, -30, 63), (-20, -46, 56), (-24, -60, 60)], [3, 5, 6, 4.6], 1.2, (1, 0, 0)), ribbon([(-10, -14, 66), (-10, -28, 56), (-10, -42, 46), (-14, -54, 46)], [3, 4.6, 5.2, 4], 1.2, (1, 0, 0))), sp, 'tail', .9, .9, hide=.8)); L.append(P_('sashstar', prism(star_pts(0, 0, 6.8, .5, 5), 1.4, (0, b.R * b.sq + 4, 67), None, .5, .8), Paint(emc, .9), 'hips', .8, .4)); return L


def ziko(c=0):
    b = Body(SKIN, .96); bl, nv = '#1a49e6', '#1d2450'
    if c == 0: L = ziko_head(bl, nv) + ninja_body(b, bl, nv, '#e02530')
    elif c == 1: L = ziko_head('#d81f26', '#2a1a22') + ninja_body(b, '#d81f26', '#2a1a22', '#ffc420', shoe='#d81f26')
    elif c == 2:
        L = ziko_head('#1c1826', '#14111c', plain=True, iris=('#7a2ae0', '#e0a0ff')); L[0].paint.fill(half((0, -1, 0), 0), '#120e1a')
        for q in L:
            if q.name in ('lids', 'brows'): q.paint = Paint('#1c1826', .3)
            if q.name == 'eyes': q.paint.L.append(lambda P, N, C, A: (C * .55 + hexc('#a04aff') * .45, np.full(len(P), GLOW + .22)))
        L += hood('#2c2540', '#6a3ab0', point=12, open_=(30, 26)) + ninja_body(b, '#2c2540', '#14111c', '#7a3ae0', '#4a4060', emc='#c08aff', skinhand='#14111c', shoe='#2c2540') + cape('#241d38', '#6a3ab0', 'star', '#8a4af0', ragged=1.0)
    elif c == 3: L = ziko_head('#c81e1a', '#1a1016', plain=True) + dragon_head() + ninja_body(b, '#c81e1a', '#1a1016', GOLD, GOLD, emc=GOLD, shoe='#c81e1a') + pauldrons('#c81e1a', GOLD, .95)
    elif c == 4: L = ziko_head('#d8efff', '#2a6ab8', plain=True) + hood('#8fd0f5', None, point=6, open_=(29, 24), furrim=WH, paint=Paint('#8fd0f5', .2).fur(.06, 6).decal(emblem('snow', 13, WH), (0, 36, 172), (17, 17), d=(0, 1, .7), depth=12)) + ninja_body(b, '#8fd0f5', '#2a6ab8', '#2a6ab8', WH, 'snow', '#e8fbff', shoe='#5ab0ee') + [collar_fur(b, WH)] + cape('#5ab0ee', WH, 'snow', WH, fur=True)
    elif c == 5: L = ziko_head(GOLD, '#1a1720', plain=True) + samurai('#1f1c28', GOLD, GOLD) + ninja_body(b, '#1f1c28', '#14121a', GOLD, GOLD, emc=GOLD, shoe='#1f1c28') + [chestplate(b, '#e8a81a', '#1f1c28', None, 3.0)[0]] + pauldrons('#e8a81a', '#1f1c28', 1.08)
    else:
        L = ziko_head('#3a2f66', '#1c1838', plain=True); p = Paint('#3a2f66', .8).line(MIR(ell((0, -2, 178), (24, 60, 22))), 1.2, '#38e0ff', GLOW); L += shell_helmet('#3a2f66', (31, 17), 145, 4.4, None, p, 112) + ear_discs('#3a2f66', '#38e0ff', 145, 38, 8) + visor('#c03aff', '#1c1838', 145, 11)
        L += ninja_body(b, '#3a2f66', '#1c1838', '#c03aff', '#38e0ff', 'bolt', '#38e0ff', '#1c1838', '#3a2f66') + chestplate(b, '#4a3d80', '#38e0ff', '#c03aff') + pauldrons('#4a3d80', '#38e0ff')
    if c in (2, 4): L = [q for q in L if isinstance(q, list) or q.name not in ('sashtails',)]
    return L, FACE


# ================================================================== روبو
def robo_parts(y, k='#23232e', g='#2ab4ff', face=True, ant=True, headp=None, em=None, trim=None):
    H = U(box((0, 0, 145), (39, 31, 27), 20), k=1); f_ = INT(box((0, 26, 145), (30.5, 12, 17.5), 10), half((0, -1, 0), 0)); v = Cv(76, 48, 12)
    for s in (1, -1):
        for r, a in ((12, .16), (10.6, .26), (9.4, .4)): v.ell(s * 14, 2, r, r * 1.10).fill(g, a)
    p = Paint(y, .75).line(slab(0, -.1, .1), .45, '#8a5a00' if y.startswith('#ff') else '#5a6070', k=.5).line(INT(slab(2, 160, 160.2), Node(lambda P: P[:, 1] - 18, [-INF] * 3, [INF] * 3)), .45, '#5a4a30', k=.5); face_ = box((0, 30, 145), (30.5, 30, 17.5), 10); p.fill(INT(face_, half((0, -1, 0), 0)), '#0e1330', .98).line(INT(face_, half((0, -1, 0), 0)), 1.4, k, .6); p.L.append(lambda P, N, C, A: (C + (np.array([.25, .35, .6], f32) - C) * ((P[:, 1] > 20) & (np.abs(P[:, 0]) < 27) & (P[:, 2] > 153) & (P[:, 2] < 160))[:, None] * .28, A))
    p.decal(v.img(), (0, 25, 145), (76, 48), amin=.3, glow=GLOW); M = Mouth(H, 122.6, 7.6, 2.2, 4.6, depth=8); W['m'] = M; INFO.update(gap=4.6, led=1, eye=[14, surf(H, 14, 147), 147], r=[8, 1.4, 9]); M.cut(p, '#1a1420', '#3a2a10')
    L = [P_('head', SUB(H, M.hole(), k=1.0), p, 'face', .9, 2.2), P_('mouthglow', ell((0, M.y - 6.5, 120), (6.4, 1.2, 1.5)), Paint(g).fill(slab(2, 0, 400), g, GLOW), 'jaw', .6, .2, hide=3), P_('eyes', MIR(ell((14, surf(H, 14, 147), 147), (7.4, 1.5, 8.4))), Paint('#ffffff').fill(slab(2, 0, 400), '#e8fbff', GLOW).line(MIR(ell((14, surf(H, 14, 147), 147), (6.6, 9, 7.6))), 1.4, g, GLOW), 'eye', .6, .7, 1.2)]
    if headp: headp(L)
    L.append(P_('earo', MIR(cyl((39.5, 0, 145), 14, 5.6, 2.6, (0, 90, 0))), Paint(y, .75), 'head', .9, .9)); L.append(P_('eari', MIR(cyl((44, 0, 145), 10.4, 4.4, 1.6, (0, 90, 0))), Paint(k, .7).line(MIR(cyl((48, 0, 145), 6.2, 9, .3, (0, 90, 0))), 2.2, g, GLOW), 'head', .8, .8))
    if ant: L += [P_('antb', U(cyl((0, -2, 173), 8.5, 2.6, 1.2), cyl((0, -2, 180), 2.8, 7, .8)), Paint(k, .6), 'head', .8, .5), P_('ant', ell((0, -2, 190), 7.6), Paint(y if ant is True else ant, .95), 'head', .8, .5)]
    B = U(ell((0, 0, 86), (22, 17, 15)), ell((0, 0, 77), (15, 12.5, 10)), k=8); bp = Paint(y, .75).line(slab(0, -.1, .1), .45, '#8a5a00' if y.startswith('#ff') else '#5a6070', k=.5).fill(cyl((0, 17, 86), 7.6, 14, .4, (90, 0, 0)), k, .7).fill(cyl((0, 17, 86), 5.6, 14, .4, (90, 0, 0)), '#d8f8ff', GLOW).line(cyl((0, 17, 86), 5.4, 14, .4, (90, 0, 0)), 1.6, g, GLOW)
    if em: bp.decal(emblem(em[0], 17, em[1]), (0, -15, 86), (22, 22), d=(0, -1, 0))
    else: bp.line(INT(box((0, -16, 87), (10, 9, 7), 3), half((0, 1, 0), 0)), .7, k).fill(INT(MIR(box((5, -16, 87), (1.4, 9, 4.4), .7)), half((0, 1, 0), 0)), g, GLOW)
    L.append(P_('torso', B, bp, 'hips', 1.0, 1.2)); L.append(P_('neck', chain([(0, 0, 96), (0, 0, 122)], 9), Paint(k, .4), 'hips', .9, .4)); wp = Paint(k, .4); wp.L.append(lambda P, N, C, A: (C * (1 + .5 * (np.sin(P[:, 2] * 1.9) > .2))[:, None], A)); L.append(P_('waist', cyl((0, 0, 68), 11.5, 7, 1.5, sq=.9), wp, 'hips', .9, .5)); L.append(P_('pelvis', U(ell((0, 0, 60), (16.5, 13, 8)), MIR(ell((13, 0, 59), (8, 9.5, 8))), k=4), Paint(y, .75).fill(MIR(cyl((20, 0, 59), 4, 5, .5, (0, 90, 0))), k), 'hips', .9, .8))
    jp = Paint(k, .4); L += [P_('joints', MIR(chain([A(1), A(UA), A(UA + FA)], [5.4, 5.6, 5.2])), jp, 'arm', .9, .6, hide=2), P_('shoulder', MIR(ell(A(-1), (9.2, 9.2, 9.0))), Paint(y, .75), 'armu', .9, .7), P_('uparm', cuff(7, 15, 7.6, 2.2), Paint(y, .75), 'armu', .85, .6)]
    fp = Paint(y, .75).fill(MIR(XF(box((7.5, 0, 0), (3, 3.4, 5.6), 1), (0, 0, 0), A(UA + 13), ARMROT)), g, GLOW); L += [P_('foream', MIR(XF(cyl((0, 0, 0), 11.2, 10, 3.4, R1=8.0), (0, 0, 0), A(UA + 13), ARMROT)), fp, 'forearm', .95, 1.0), P_('hands', fist(1.08), Paint(k, .8), 'forearm', .85, 1.5)]
    L += [P_('legj', MIR(chain([LEGP(56), LEGP(40), LEGP(26)], [6.4, 7.0, 6.4])), jp, 'leg', .9, .6, hide=2), P_('thighp', MIR(cyl((13.6, 0, 48.5), 9.6, 4.6, 2.2)), Paint(y, .75), 'thigh', .85, .6)]
    up, so = boot(35, 3.4, 1.12); L += [P_('shoes', U(up, MIR(ell((15.4, 14, 11), (13, 13, 9))), k=4), Paint(y, .75).fill(slab(2, 0, 7.8), k, .6).fill(MIR(cyl((25, -3, 26), 4.6, 5, .5, (0, 90, 0))), '#d8f8ff', GLOW).line(MIR(cyl((25, -3, 26), 5.0, 5, .5, (0, 90, 0))), 1.6, g, GLOW), 'shin', .95, 1.5), P_('soles', so, Paint(k, .5).fill(half((0, 0, 1), 1.4), g, GLOW).line(half((0, 0, 1), 4.0), 1.7, g, GLOW), 'shin', .9, .9)]
    return L


RFACE = ((0, 0, 145), 44, 30, 1.8)
def robo(c=0):
    b = Body('#fff', 1.0)
    if c == 0: return robo_parts('#ffb80a'), RFACE
    if c == 1: return robo_parts('#dfe5f2', '#2a3048', '#2ab4ff', em=('star', '#2ab4ff')), RFACE
    if c == 2:
        L = robo_parts('#6a7d3a', '#23261c', '#4ad0ff', ant='#ff3a2a', em=('star', '#ffd23a')); p = Paint('#4e5e2c', .4); p.L.append(lambda P, N, C, A: (np.where((noise(P, 16, 5) > .54)[:, None], hexc('#3a4722'), np.where((noise(P, 14, 9) > .60)[:, None], hexc('#8a9a54'), C)), A)); p.decal(emblem('star', 14, '#ffd23a'), (0, 34, 170), (18, 18), d=(0, 1, .6))
        L.append(P_('armorcap', INT(box((0, 0, 149), (42, 34, 29), 20), slab(2, 158, 200)), p, 'head', 1.1, 1.0)); L.append(P_('ant2', MIR(U(chain([(41, -4, 156), (41, -10, 186)], [2.2, 1.2]), ell((41, -10, 188), 3.4))), Paint('#ff3a2a', .6), 'head', .8, .5)); L += backpack('#4e5e2c', '#23261c', ('star', '#ffd23a'), straps=False); return L, RFACE
    if c == 3:
        L = robo_parts('#ccd5e6', '#2a2f42', '#2ab4ff', ant=False, em=('star', GOLD)); L += [P_('dome', INT(box((0, 0, 149), (42, 34, 30), 21), slab(2, 160, 200)), Paint('#aeb9d0', .9).fill(slab(0, -2.4, 2.4), GOLD, .85).fill(slab(2, 159, 163), GOLD, .85), 'head', 1.0, 1.0)] + knight(plume='#e0222a')[-1:] + cape('#d0202a', GOLD, 'star', GOLD) + pauldrons('#ccd5e6', GOLD); return L, RFACE
    if c == 4:
        L = robo_parts('#8fdcff', '#2a62a8', '#ffffff', ant='#e8fbff', em=('snow', WH)); S = []
        for a, z, l in [(q, zz, ll) for zz, ll, k0 in ((166, 17, 0), (176, 15, .5)) for q in (np.arange(6) + k0) * np.pi / 3]: n = np.array([np.sin(a), np.cos(a) * .8, .9]); c0 = np.array([np.sin(a) * 28, np.cos(a) * 20, z - 4]); S.append(chain([c0, c0 + n * l * .4, c0 + n * l], [4, 4.6, .4]))
        for s_ in (0,): S.append(MIR(chain([A(3, 5), A(-2, 14), A(-6, 23)], [5, 4.4, .4])))
        L.append(P_('shards', U(*S[:-1]), Paint('#bff0ff', .95).grad(2, 160, 192, '#58c0f5', '#f2fdff', .9), 'head', .9, 1.4)); L.append(P_('shards2', S[-1], Paint('#bff0ff', .95), 'armu', .9, .6)); return L, RFACE
    if c == 5: L = robo_parts('#ffc21a', '#7a4a08', '#38c8ff', ant=False, em=('crown', '#fff4c0')); L += crown(GOLD, '#38c8ff', 169, 24, 7, 13, 7) + cape('#fff0c8', GOLD, 'crown', GOLD) + pauldrons('#ffc21a', '#fff0c0'); return L, RFACE
    L = robo_parts('#eef1fa', '#2a2f52', '#a84aff', ant=False, em=('planet', '#a84aff')); L += [P_('spaceshell', SUB(INT(box((0, -2, 147), (43, 36, 32), 24), half((0, 1, 0), 22)), box((0, 30, 145), (35, 24, 22), 14), k=1), Paint(WH, .6).fill(slab(0, -3, 3), '#2f6ae8').decal(emblem('star', 13, '#ffd23a'), (30, 0, 160), (17, 17), d=(1, 0, .5)), 'head', 1.1, 1.3)] + backpack(WH, '#2f6ae8', ('planet', '#a84aff', GLOW), straps=False); return L, RFACE


# ================================================================== لولو
def girl_hair(pink, dark, back=True, hat=True, tip=None):
    cap = INT(OFF(kid_head(.96), 2.2), plane(0, .95, -1, -139), k=1.5); F = []
    for s in (-1, 1): F += [curve([(s * 3, 30, 170), (s * 18, 33, 161), (s * 31, 23, 149), (s * 36.5, 13, 132), (s * 33, 17, 120)], [5, 8.4, 7.4, 5.4, .5], 14, ((s * .5, 1, 0), .62)), curve([(s * 26, 14, 163), (s * 38, 5, 148), (s * 40, 2, 128), (s * 34, 6, 113)], [6, 7.6, 6.4, .5], 12, ((1, .2, 0), .66))]
    F.append(curve([(4, 30, 170), (-6, 36, 163), (-16, 35, 155), (-21, 31, 149)], [5, 6.4, 4.6, .4], 10, ((0, 1, 0), .6))); p = Paint(pink, .5).strands((0, -4, 146), .17).grad(2, 112, 170, dark, pink, .45)
    if tip: p.grad(2, 110, 150, tip, pink, .5)
    L = [P_('hair', U(cap, *F, k=3), p, 'head', 1.0, 2.0)]
    if back:
        B = [curve([(x, -24, 152), (x * 1.25, -42, 140 + dz), (x * 1.6, -64, 124 + dz), (x * 2.0 + dx, -86, 118 + dz * 1.6), (x * 1.8 + dx, -98, 126 + dz * 2)], [r, r * 1.05, r * .9, r * .5, .5], 20) for x, dz, dx, r in ((-19, 0, -4, 12), (-7, 9, 0, 12.5), (7, -4, 2, 12.5), (19, 5, 5, 12), (0, -14, 0, 11))]
        L.append(P_('hairback', U(*B, k=5), Paint(pink, .5).fur(.30, 4, (0, 1, .35)).grad(1, -98, -30, tip or dark, pink, .6), 'hair', 1.2, 2.0, hide=2.5))
    return L


def lulu_body(b, main, trim=GOLD, capec=None, em='star', emc=GOLD, sk=SKIN2, furt=None, top2=None):
    p = Paint(main, .25).fur(.06, 5).line(plane(0, 0, 1, 70), 1.2, trim, .7).line(INT(ell((0, 20, 101), (12, 22, 12)), half((0, -1, 0), 0)), 1.6, trim, .8)
    L = [P_('torso', b.T, Paint(sk), 'hips'), top(b, main, 1.5, (58, 98), (12, 13), None, p), skirt(b, main, trim, 45, .10, .040), arms(b, sk, (6.0, 5.2, 4.9)), legs(sk, (8.0, 6.8, 6.2)), hands(sk, .92, .2), P_('capelet', SUB(INT(OFF(b.T, 3.6), slab(2, 91, 104)), ell((0, 5, 106), (11, 16, 9)), frontgap(1, .5, 101)), Paint(capec or main, .25).line(slab(2, 91.4, 91.6), 2.0, trim, .8), 'hips', .9, .8)]
    L += [cuffs(main, UA + FA - 11, UA + FA - 1, 6.8, 1.2, .3)]; L[-1].paint.fill(MIR(XF(half((0, 0, -1), -1.5), (0, 0, 0), A(UA + FA - 9), ARMROT)), trim).fill(MIR(XF(half((0, 0, 1), 1.0), (0, 0, 0), A(UA + FA - 2.5), ARMROT)), trim)
    L += belt(b, 71, '#7a2ab0' if not top2 else top2, 1.9, None) + [P_('beltstar', prism(star_pts(0, 0, 5.6, .5), 1.4, (0, b.R * b.sq + 3.5, 71), None, .5, .8), Paint(emc, .9), 'hips', .8, .4)]
    L += boots(main, '#8a5a1a', trim, 33, trim, (em, emc), furt, 2.6) + cape(capec or main, trim, em, emc, zb=36, w1=33, ew=22)
    if furt: L.append(collar_fur(b, furt, 99, 15, 5.4))
    return L


def lulu(c=0):
    b = Body(SKIN2, .86); pk, pd = '#ff4fc0', '#b8209a'; extra = None
    if c == 6:
        pass
    L = kid(SKIN2, kid_eyes(('#0f4ad0', '#58c8ff'), '#8a2a7a', True, .07, 19.5, 22.5, 16, 2.2, 'open', drop=1.4, brow_z=15.0, bx=6.5), jaw=.96)
    L.append(P_('earring', MIR(prism([(0, 4.4), (2.8, 0), (0, -4.4), (-2.8, 0)], 1.2, (39.5, 1, 124), (0, 0, 90), .4, .8)), Paint('#ff8af0', .95), 'head', .7, .3))
    if c == 0: L += girl_hair(pk, pd) + witch_hat('#5a1fc8') + lulu_body(b, '#5a1fc8')
    elif c == 1: L += girl_hair(pk, pd) + witch_hat('#c81e22', band='#7a0e14') + lulu_body(b, '#c81e22', top2='#7a0e14')
    elif c == 2: L += girl_hair(pk, pd) + witch_hat('#2f8a2f', '#8ad84a', None, band='#8ad84a', flowers=['#ffffff', '#ffd6ea']) + lulu_body(b, '#2f8a2f', '#a8e05a', em='flame', emc='#d8ff8a', top2='#1a5a20')
    elif c == 3:
        L += girl_hair(pk, pd) + witch_hat('#1c2a8a') + lulu_body(b, '#1c2a8a', top2='#0e1650')
        for q in L:
            if q.name in ('hatcone', 'hatbrim', 'cape', 'skirt'): q.paint.L.append(lambda P, N, C, A: (C + (hexc('#fff0a0') - C) * (noise(P, 2.0, 4) > .80)[:, None], A))
    elif c == 4: L += girl_hair('#ff7ad0', '#c03aa0') + witch_hat('#5ab4f0', WH, '#ffffff', None, fur=WH, band=WH) + lulu_body(b, '#6abcf2', WH, em='snow', emc=WH, furt=WH, top2='#2a7ac8')
    elif c == 5: L += girl_hair('#ff5ac0', pd) + crown(GOLD, '#ff3a9a', 168, 27, 7, 15, 7, front=6) + lulu_body(b, '#fff0f6', GOLD, '#ff7ac0', em='crown', emc=GOLD, top2=GOLD) + pauldrons(GOLD, '#ff7ac0', .72)
    else:
        L += girl_hair('#c84aff', '#5a2ab8', tip='#38d0ff') + witch_hat('#2a1f5a', '#38e0ff', '#38e0ff', band='#c03aff') + visor('#38e0ff', '#1a1438', 152, 8) + lulu_body(b, '#2a1f5a', '#38e0ff', em='bolt', emc='#38e0ff', top2='#c03aff')
    return L, FACE


# ================================================================== دينو
def dino_head(g='#43b81f', cream='#ffd9a0', spikes=True, ears_only=False):
    up = U(ell((0, -4, 149), (32, 32, 28)), ell((0, 24, 146), (24.5, 29, 13.5)), ell((0, 42, 147), (19, 14, 12)), MIR(ell((8.6, 49, 154), (7.0, 6.2, 5.4))), MIR(ell((16, 13, 165), (13.0, 12.5, 12.5))), ell((0, -6, 124), (22, 22, 16)), k=8); jaw = U(ell((0, 21, 118.5), (21.5, 29, 8.0), (-9, 0, 0)), ell((0, -4, 124), (25, 20, 12)), k=6); hinge(-2, 128, 19)
    mouth = ell((0, 24, 130.6), (28, 32, 9.5)); p = Paint(g, .3).fur(.07, 4).fill(INT(ell((0, -2, 120), (30, 50, 15)), half((0, -1, 0), 4)), cream).fill(mouth, '#7a1018'); W.pop('m', None)
    E = eyes(up, p, 16.0, 163.5, (9.6, 6.6, 10.8), 1.6, ('#6a2c08', '#e8862a'), g, ang=.30, open_=.44, yaw=24, gaze=.16, brow_=('#1e5210', 5.0, 21, 174, 4.4, 4.6)); p.fill(MIR(ell((8, 54.5, 156), (2.8, 4, 2.4))), '#123a0a'); p.L.append(lambda P, N, C, A: (C * (1 + .10 * (P[:, 2] - 150) / 30)[:, None], A))
    L = [P_('head', up, p, 'head', 1.0, 2.0)] + E + [P_('jaw', jaw, Paint(cream, .25).fill(INT(ell((0, 19, 130), (18.4, 27, 10), (-9, 0, 0)), plane(0, .16, -1, -119)), '#8a1420'), 'jaw', 1.0, 1.2), P_('tongue', U(ell((0, 22, 121.6), (10.5, 19, 4.0), (-9, 0, 0))), Paint('#ff5a62', .6).line(slab(0, -.1, .1), .6, '#d83a4c', k=.6), 'jaw', .8, .5, hide=2.5)]
    T_ = [spike((np.sin(a) * 21.5, 27 + np.cos(a) * 26, 138.0), (np.sin(a) * 21.5, 27.5 + np.cos(a) * 26, 131.0 - (1.5 if abs(a) > 1 else 0)), 3.0, n=4) for a in np.linspace(-1.55, 1.55, 9)]; L.append(P_('teeth', U(*T_), Paint('#fffdf4', .7), 'head', .8, 1.0))
    L.append(P_('teethl', U(*[spike((np.sin(a) * 17.5, 23 + np.cos(a) * 22, 117.5), (np.sin(a) * 17.5, 23 + np.cos(a) * 22, 126), 2.8, n=4) for a in (-1.25, -.75, .75, 1.25)]), Paint('#fffdf4', .7), 'jaw', .8, .5))
    if spikes: L.append(P_('spikes', U(*[XF(prism([(-9 * s, -5), (-1.5, 15 * s), (9 * s, -5)], 2.4, (0, 0, 0), (0, 0, 90), 1.8, 1.4), (0, 0, 0), (0, y, z), (r, 0, 0)) for y, z, s, r in ((10, 178, .95, -8), (-9, 180, 1.12, 14), (-27, 168, 1.12, 48), (-36, 148, 1.0, 82), (-32, 128, .8, 100))]), Paint('#ff7a1a', .35).grad(2, 120, 196, '#e84a12', '#ffa03a', .5), 'head', 1.0, 1.2))
    return L


def dino_beanie(col='#3a9ae8'):
    """قلنسوة صوف على مؤخرة رأس الديناصور خلف عينيه، بحافة فرو وكرة."""
    sk = U(ell((0, -4, 149), (32, 32, 28)), ell((0, -6, 124), (22, 22, 16)), k=8); cut = plane(0, 1, -.30, -45.0); b = Node(lambda P: np.abs((P[:, 1] - .30 * P[:, 2] + 45.0) / 1.044) - 3.6, [-INF] * 3, [INF] * 3); p = Paint(col, .15).fur(.07, 6)
    for a in (2.3, -2.3, 3.14): p.decal(emblem('snow', 13, WH), (np.sin(a) * 30, np.cos(a) * 28, 156), (17, 17), d=(np.sin(a), np.cos(a), .4), depth=12, amin=.3)
    return [P_('cap', INT(OFF(sk, 3.0), cut, slab(2, 126, 230)), p, 'head', 1.0, 1.4), P_('furring', FURRY(INT(OFF(sk, 5.6), b, slab(2, 122, 230), k=2), 1.4, 4), Paint(WH).fur(.14, 2.6), 'head', 1.1, 1.3), P_('pom', FURRY(ell((0, -26, 178), 9.0), 2.0, 3.6), Paint(WH).fur(.16, 2.4), 'head', 1.0, .7)]


DFACE = ((0, 0, 156), 38, 34, 1.9)
def dino_tail(g='#43b81f', cream='#ffd9a0', sp='#ff7a1a'):
    pts = [(0, -8, 62), (0, -26, 54), (0, -46, 54), (0, -64, 64), (0, -78, 80)]; L = [P_('tail', curve(pts, [14, 13, 10, 6.5, .8], 22), Paint(g, .3).fur(.07, 4).fill(Node(lambda P: P[:, 2] - np.interp(-P[:, 1], [8, 26, 46, 64, 78], [56, 47, 48, 60, 80]), [-INF] * 3, [INF] * 3), cream), 'tail', 1.1, 1.3)]
    if sp: L.append(P_('tailsp', U(*[XF(prism([(-6 * s, -4), (-1, 11 * s), (6 * s, -4)], 1.8, (0, 0, 0), (0, 0, 90), 1.4, 1.0), (0, 0, 0), (0, y, z), (r, 0, 0)) for y, z, s, r in ((-22, 67, 1.1, 8), (-38, 64, 1.05, -5), (-53, 67, .9, -24), (-66, 75, .7, -40))]), Paint(sp, .35), 'tail', .9, .8))
    return L


def dino(c=0):
    g, cr = '#43b81f', '#ffd9a0'; b = Body(g, 1.08); L = dino_head(g, cr, c in (0, 2, 3, 6) and c != 2 and c != 6); L += dino_tail(g, cr); A_ = arms(b, g, (7.6, 7.0, 6.6)); Hn = hands(g, 1.05)
    T = lambda col: P_('torso', b.T, Paint(g, .2).fill(INT(ell((0, 16, 80), (15, 14, 24)), half((0, -1, 0), 0)), cr), 'hips')
    if c == 0:
        y = '#ffae1a'; L += [T(g), top(b, y, 1.8, (64, 99), (13, 13), None, Paint(y, .2).fur(.07, 5).line(ell((0, 3, 108), (13, 21, 13)), 2.4, '#2a7a18').line(slab(2, 65, 65.2), 1.4, '#c86a08').decal(emblem('bolt', 17, '#ffd84a', '#c86a08', .7), (0, 16, 82), (22, 22)).decal(emblem('bolt', 20, '#ffd84a', '#c86a08', .7), (0, -16, 82), (26, 26), d=(0, -1, 0))), A_, Hn, cuffs('#2a2420', UA + FA - 11, UA + FA - 3, 7.6, .3, .3), shorts(b, '#1f6a1a', 42, y, None), legs(g, (9.2, 8.2, 7.6)), socks(WH, None, (22, 32), 9.2)]
        L.append(P_('cuffrim', U(cuff(UA + FA - 13, UA + FA - 10.4, 8.0, 1.0), cuff(UA + FA - 3.4, UA + FA - .8, 8.2, 1.0)), Paint('#e87a1a', .3), 'forearm', .8, .7)); L.append(P_('straps', INT(SHELL(OFF(b.T, 3.0), 1.2), MIR(slab(0, 10, 16)), slab(2, 66, 104)), Paint('#6a4a2a', .3).line(slab(2, 88, 88.4), 1.8, '#d8c8a0', .7), 'hips', .9, .8)); L += belt(b, 65.5, '#5a3e22', 2.4, '#f0ead8', bw=5, bh=4.6, out=.8)
        L += shoes('#2a8a1e', WH, None, 'bolt', '#ffd84a', y, WH, '#ff8a1a', edge='#d0c8b8', tread='#8a4a1a', panel=None)
    elif c in (1, 5):
        h, sh, tr = ('#9a6a34', '#c8b078', '#5a3a1a') if c == 1 else ('#5a3018', '#f0e0c0', '#c88a1a'); L += brim_hat(h, tr, gem='#38c8ff' if c == 1 else None, z=15, curl=.013 if c == 1 else .018); L += goggles('#c8902a', '#38b8ff', '#5a3a1a', 186, 25, 24, s=.7) if c == 1 else [P_('skullb', prism(star_pts(0, 0, 6, .5), 1.4, (0, 33, 182), None, .5, .8), Paint(GOLD, .9), 'head', .8, .3)]
        L += [T(g), top(b, sh, 1.8, (60, 101), (11, 11), frontgap(1.5, .12), Paint(sh, .1).fur(.08, 5).line(MIR(box((9.5, 18, 86), (5, 9, 5), 1)), .7, tr)), short_sleeves(sh, tr, 18), A_, Hn, cuffs(tr, UA + FA - 10, UA + FA - 2, 7.8, .5, .3), shorts(b, '#7a5a34' if c == 1 else '#4a2e1a', 40, tr), legs(g, (9.2, 8.2, 7.6))] + belt(b, 66, tr, 2.8, GOLD, out=1.4) + boots('#6a4424', '#3a2412', tr, 32, None, None, None, 1.6, GOLD) + scarf('#d8402a' if c == 1 else '#ffb62a', False, 101, 14, 4.4, front=True)
        if c == 1: L += [P_('pack', box((0, -24, 82), (14, 8, 14), 5), Paint('#8a5a2a', .2).line(slab(0, -.2, .2), .8, tr).line(slab(2, 87, 87.2), 1.0, tr), 'hips', 1, .9), P_('roll', chain([(-15, -24, 100), (15, -24, 100)], 6.4), Paint('#b88a4a').line(MIR(slab(0, 8.9, 9.1)), 2, tr), 'hips', .9, .7)]
        else: L += [P_('chest', box((0, -25, 82), (15, 8.5, 12), 3), Paint('#7a4a1e', .3).fill(slab(2, 87, 90), GOLD, .85).fill(MIR(slab(0, 9.5, 12)), GOLD, .85).fill(box((0, -34, 88), (3, 3, 4), .8), GOLD, .9), 'hips', 1, .9), P_('coins', U(*[ell((x, -25 + y, 94 + z), (3.4, 3.4, 3.0)) for x, y, z in ((-9, 0, 0), (-3, 3, 1.4), (3, -2, 1.2), (9, 1, 0), (0, 0, 3.4))]), Paint('#ffd84a', .95), 'hips', .8, .7)]
    elif c == 2:
        L += [q for q in knight(plume='#e0222a', open_=(34, 30), oz=146) if q.name in ('plume',)]; m = Paint('#b9c4d8', .9).fill(slab(0, -2.4, 2.4), GOLD, .85); L.append(P_('helm', U(INT(OFF(ell((0, -4, 149), (32, 32, 28)), 3.6), plane(0, .55, -1, -148), half((0, 1, 0), 4)), INT(OFF(ell((0, -4, 149), (32, 32, 28)), 3.6), half((0, 1, 0), 4), slab(2, 150, 200))), m, 'head', 1.0, 1.3)); L.append(P_('visorup', INT(tor((0, 2, 172), 28, 3.4, (-24, 0, 0), .95, 1.6), half((0, -1, 0), -2)), Paint('#b9c4d8', .9).fill(slab(0, -1.4, 1.4), GOLD), 'head', .9, .7))
        L += [top(b, '#7a8498', 1.6), chestplate(b, '#b9c4d8', GOLD, None, 3.4), sleeves('#8a94aa'), cuffs('#b9c4d8', UA + 4, UA + FA, 9.0, 1.4, .9), Hn, coat_skirt(b, '#d0202a', GOLD, 45, 72, .22, .02, bone='shorts'), pants(b, '#7a8498'), kneepads('#b9c4d8', GOLD)] + pauldrons('#b9c4d8', GOLD, 1.1) + belt(b, 68, '#5a3a1a', 2.8, GOLD, out=2.6) + boots('#9aa6bc', '#4a5266', GOLD, 33, None, None, None, 1.8, None, .85) + cape('#d0202a', GOLD, 'crown', GOLD, zb=44, w1=32)
    elif c == 3: L += crown(GOLD, '#ff2a3a', 173, 23, 7, 13, 7) + [T(g)] + royal(b, '#c81e2a', capec='#c81e2a', glove=g)
    elif c == 4: L += dino_beanie() + parka(b, '#3a9ae8', WH, em=('snow', WH), glove='#2a6ac0', scarf_=('#ffffff', '#3a9ae8'))
    else:
        o = ell((0, 30, 146), (36, 60, 36)); w = P_('helm', SUB(OFF(ell((0, -4, 151), (34, 34, 32)), 5), INT(o, half((0, -1, 0), 0)), k=1), Paint(WH, .7).fill(slab(0, -3, 3), '#2f6ae8'), 'head', 1.1, 1.6); L += [w] + ear_discs(WH, '#ffd23a', 148, 38, 9) + [P_('hant', U(chain([(30, -10, 178), (34, -14, 196)], 1.2), ell((34, -14, 198), 3)), Paint('#ff5a4a', .6), 'head', .8, .3)] + spacesuit(b, glove=WH)
    return L, DFACE


# ================================================================== بيبو
def bibo_head(pk='#ff9ccc', deep='#ff5fa8', white='#fff4fa', ears=True):
    H = U(SK, MIR(ell((18, 13, 129), (17, 17.5, 13.5))), ell((0, 28, 128), (14, 12, 9)), ell((0, 22, 119), (12, 14, 7)), k=10); H = SUB(H, MIR(ell((15.5, 42, 145), (11.5, 12, 12))), k=7)
    tuft = MIR(U(spike((27, 8, 133), (51, -4, 137), 9, (0, 0, -2)), spike((26, 10, 126), (48, 0, 123), 9, (0, 0, -2)), spike((23, 12, 120), (39, 4, 111), 8, (0, 0, -1)), k=4)); wm = U(ell((0, 34, 121), (22, 26, 12.5)), MIR(ell((28, 14, 124), (22, 26, 12)), ), k=6); p = Paint(pk, .15).fur(.08, 3).fill(wm, white, w=1.6)
    L = animal(H, p, dict(z=125.6, w=11.0, lift=3.4, gap=8.4, skew=.4, dip=-1.2, depth=11), dict(ex=15.4, ez=142.5, r=(10.0, 6.6, 12.0), iris=('#8a0a44', '#ff4a8a'), ang=.12, open_=.56, lash=True, yaw=22, irx=.66), ('#6a1a3a', 6, 15, 152.6, 1.6, 3.0), pk, teeth=0, buck=4.4, lip='#8a2a4a'); y = surf(H, 0, 131.5)
    L += [P_('nose', U(ell((0, y + .6, 131.8), (4.2, 2.4, 2.5)), ell((0, y + .4, 130.2), (2.2, 2.0, 2.2)), k=1.6), Paint('#d82a4a', .9), 'head', .7, .4), P_('tufts', tuft, Paint(white).grad(0, 20, 50, white, white).fur(.10, 3).fill(MIR(plane(-.2, 0, -1, -134.5)), pk, w=2), 'head', 1.0, 1.1)]
    if ears:
        e1 = [(13, -4, 172), (20, -8, 192), (27, -22, 212), (31, -44, 216), (32, -62, 204)]; ear = curve(e1, [6, 10, 12, 11, 6], 20, ((-.35, .75, .45), .5)); inn = curve([(x, y + 5 - i * 1.2, z + i * 1.1) for i, (x, y, z) in enumerate(e1[:4])], [2.5, 5.6, 7.4, 5], 14, ((-.35, .75, .45), .55)); L.append(P_('earm', MIR(ear), Paint(pk, .15).fur(.08, 3).fill(MIR(inn), deep, w=.6).fill(MIR(ell((32, -62, 204), 11)), white, w=4), 'ear', 1.0, 1.5))
    return L


def bibo(c=0):
    pk, wh = '#ff9ccc', '#fff4fa'; b = Body(pk, .90); L = bibo_head(); hot = '#ff3f9e'; Hn = hands(wh, 1.02, .2); L.append(P_('tail', FURRY(ell((0, -22, 62), 9.5), 2.0, 3.6), Paint(wh).fur(.14, 2.6), 'hips', 1.1, .7)); lg = legs(pk, (8.4, 7.2, 6.8))
    def outfit(m, tr, em=None, hoodp=None, sh=None, shoe=None): return [top(b, m, 2.0, (61, 102), (10, 9), None, hoodp), sleeves(m, (9.0, 8.4, 8.2)), cuffs(tr, UA + FA - 7, UA + FA, 8.6, .5, .5), Hn, shorts(b, sh or m, 43, tr), lg, socks(WH, tr)] + shoes(shoe or m, WH, WH, None, edge='#ffd0e4')
    if c == 0:
        L.append(P_('band', headband(162, 37.4, -.5, 5.4, .93, -7), Paint('#ffc21a', .4).decal(emblem('carrot', 11, '#ff8a1e'), (0, 36, 160.5), (12.5, 12.5)), 'head', .9, 1.4)); hp = Paint(hot, .2).fur(.05, 5).line(INT(plane(0, 0, 1, 90), half((0, -1, 0), 0)), 1.2, WH).decal(emblem('bunny', 15, WH), (0, 16, 78), (19.5, 19.5)).decal(emblem('bunny', 18, WH), (0, -16, 80), (23, 23), d=(0, -1, 0)); L += outfit(hot, '#ffc21a', None, hp, hot); 
        for q in L:
            if q.name == 'shoes': q.paint.decal(emblem('bunny', 11, WH), (25, -2.5, 14.5), (14.3, 14.3), d=(1, 0, .12), mirror=True, depth=9)
            if q.name == 'shorts': q.paint = Paint(hot, .2); q.paint.L.append(lambda P, N, C, A: (np.where(((np.abs(P[:, 0]) % 8) < 3.6)[:, None] & (np.abs(P[:, 0]) > 8)[:, None], hexc(WH), C), A)); q.paint.decal(emblem('carrot', 8, '#ff8a1e', bg=WH), (19, 6, 55), (10.4, 10.4), d=(1, .3, 0), mirror=True)
        L.append(P_('hoodb', tor((0, -4, 101), 14, 4.6, (20, 0, 0), .8, .8), Paint(hot, .2).fur(.05, 5), 'hips', .95, .8))
    elif c == 1: L += [P_('hatb', disc(50, 46, lambda x, y: 163 - .004 * (x * x + y * y), 1.5), Paint('#ffe08a', .15).fur(.14, 2.4), 'head', 1.1, 1.0), dome('#ffe08a', 3.4, 162, 158, Paint('#ffe08a', .15).fur(.14, 2.4), 'cap')] + flower_ring(['#ffffff', '#ff7ab8', '#ffb0d8'], 166, 35, 9) + outfit('#a8dc4a', '#ffffff', None, None, '#ff8ac4', '#a8dc4a')
    elif c == 2:
        o = '#ff8a1e'; L += [q for q in hood(o, None, point=0, open_=(31, 27), oz=140, paint=Paint(o, .2).fur(.08, 5).line(slab(2, 168, 168.2), .7, '#d8600a', k=.7).line(slab(2, 152, 152.2), .7, '#d8600a', k=.7))]; L.append(P_('leafs', U(*[curve([(0, -4, 178), (x * .6, -5 + y * .4, 190), (x, -5 + y, 200)], [3.4, 5.4, 2.6], 8) for x, y in ((0, 2), (-10, -4), (10, -4), (0, -12))], k=1), Paint('#3fc23a', .3).fur(.2, 3), 'head', .9, .8)); L += outfit(o, '#3fc23a', None, Paint(o, .2).fur(.08, 5).line(slab(2, 74, 74.2), .7, '#d8600a').line(slab(2, 88, 88.2), .7, '#d8600a'), o, '#3fc23a')
    elif c == 3:
        p = Paint(WH, .8).fill(slab(0, -5, 5), '#e02a3a', .8).fill(MIR(slab(0, 6.5, 8)), BK); L += shell_helmet(WH, (35, 31), 137, 3.8, None, p, 132) + goggles('#2a2a36', '#ff9a2a', BK, 166, 30, 22, s=.95); s_ = Paint('#e02a3a', .4).fill(INT(slab(2, 80, 87)), WH).decal(emblem('star', 15, BK), (0, -16, 84), (19.5, 19.5), d=(0, -1, 0)); L += [top(b, '#e02a3a', 2.2, (60, 103), (8, 6), None, s_), sleeves('#e02a3a', paint=Paint('#e02a3a', .4).fill(MIR(XF(half((0, 0, -1), 6), (0, 0, 0), SH, ARMROT)), WH)), cuffs(BK, UA + FA - 7, UA + FA, 9, .6), hands('#e02a3a', 1.02, .4), pants(b, WH, paint=Paint(WH, .3).fill(slab(1, -2.6, 2.6), '#e02a3a'))] + belt(b, 67, BK, 2.4, SILV, out=1.6) + boots('#e02a3a', '#2a2a36', BK, 30)
    elif c == 4: L += winter_hat('#58b8f2', pom=True, flaps=False, zf=178, zb=150) + parka(b, '#58b8f2', WH, em=('snow', WH), glove=WH, scarf_=('#2f8ae0', WH), pantsc='#e8f4ff')
    elif c == 5: L += crown(GOLD, '#ff3a9a', 170, 24, 7, 11, 6, front=6) + [top(b, '#ff8ad0', 1.8, (60, 98), (13, 13), None, Paint('#ff8ad0', .3).fur(.05, 5).line(slab(2, 70, 70.2), 1.6, GOLD, .8)), skirt(b, '#ff8ad0', GOLD, 40, .12, .044), P_('puff', MIR(ell(A(4, 1), (11, 11, 10))), Paint('#ffc0e6', .2).fur(.08, 4), 'armu', .9, .8), arms(b, pk), cuffs(GOLD, UA + FA - 8, UA + FA - 2, 7, .5), Hn, lg] + belt(b, 70, GOLD, 1.8, None, gem=(GOLD, '#ff3a9a')) + boots('#ff5fb0', '#c8308a', GOLD, 28) + cape('#c85ae8', GOLD, 'crown', GOLD, zb=36, w1=32)
    else: L = [q for q in L if q.name != 'lash'] + visor('#c83aff', '#e8ecf8', 145, 12) + headphones(WH, '#c83aff', 146) + [top(b, '#e8ecf8', 2.4, (60, 103), (8, 6), None, Paint('#e8ecf8', .6).line(MIR(ell((0, 0, 84), (13, 60, 16))), 1.6, '#c83aff', GLOW).fill(slab(2, 66, 68), '#3a3458')), sleeves('#e8ecf8', paint=Paint('#e8ecf8', .6).fill(MIR(XF(slab(2, -UA - 4, -UA + 1), (0, 0, 0), SH, ARMROT)), '#3a3458')), cuffs('#3a3458', line='#c83aff'), hands(WH, 1.02, .5), pants(b, '#3a3458', paint=Paint('#3a3458', .4).fill(slab(2, 42, 46), '#e8ecf8').line(slab(2, 34, 34.3), 1.2, '#c83aff', GLOW))] + shoes('#e8ecf8', '#3a3458', None, 'bolt', '#c83aff', glow='#c83aff', lace=None, high=30)
    return L, ((0, 0, 142), 40, 38, 2.0)


# ================================================================== بطبوط
def penguin_head(nv='#20285e', gog=False):
    H = U(SK, ell((0, 3, 126), (31, 29, 18)), k=12); H = SUB(H, MIR(ell((16, 44, 146), (11, 12, 12))), k=7)
    wm = U(MIR(ell((14.5, 32, 145), (17.5, 30, 20.5))), MIR(ell((14, 32, 124), (21, 30, 15))), k=4); p = Paint(nv, .25).fur(.06, 4).fill(INT(wm, half((0, -1, 0), -3)), '#ffffff', w=.3); v = Cv(76, 60, 12)
    for s in (1, -1): v.ell(s * 26.5, -11, 6.4, 3.8).fill('#ff7a8a', .6)
    face_decal(p, v.img(), 142); W.pop('m', None); E = eyes(H, p, 16.2, 145.5, (10.2, 6.6, 12.4), 2.4, ('#5a1408', '#c8502a'), nv, ang=.30, open_=.46, yaw=22, brow_=('#10143a', 6, 19, 157, 4.0, 4.2)); bk = '#ffb81a'
    up = INT(curve([(0, 22, 135), (0, 36, 137.5), (0, 47, 134.5), (0, 54, 129)], [14, 11.6, 7.0, 1.8], 12, ((0, 0, 1), .62)), plane(0, -.10, -1, -134.0)); lo = INT(curve([(0, 22, 124), (0, 35, 121), (0, 46, 120)], [12, 9.4, 3.4], 10, ((0, 0, 1), .8)), plane(0, .24, 1, 130.8)); hinge(18, 131, 23)
    inn = Paint(bk, .7).fill(OFF(INT(curve([(0, 20, 129), (0, 36, 131), (0, 47, 130)], [11.4, 9.0, 4.4], 10, ((0, 0, 1), .5)), slab(2, 100, 200)), 0), '#8a1420')
    return [P_('head', H, p, 'head', .9, 1.9)] + E + [P_('beaku', up, inn, 'head', .75, 1.0), P_('mouthin', ell((0, 25, 129), (9.4, 11, 6.0)), Paint('#6a0f1c', .4), 'head', .8, .3), P_('beakl', lo, Paint(bk, .7).fill(ell((0, 33, 126.4), (8.8, 13, 6.4)), '#8a1a22'), 'jaw', .75, .8), P_('tongue', ell((0, 33, 123.6), (5.4, 9, 2.6), (-7, 0, 0)), Paint('#ff5a62', .6), 'jaw', .7, .3, hide=2.5)]


def batboot(c=0):
    nv, wh = '#20285e', '#ffffff'; b = Body(nv, 1.10, .9, 6); L = penguin_head(); belly = Paint(nv, .2).fur(.05, 4).fill(INT(ell((0, 20, 78), (17, 20, 26)), half((0, -1, 0), 0)), wh); T = P_('torso', b.T, belly, 'hips', 1.0, 1.0); lw = legs(nv, (10.5, 9.2, 8.4), paint=Paint(nv, .2).fill(INT(slab(0, -40, 40), half((0, -1, 0), -2), slab(2, 38, 80)), wh)); Hn = hands(nv, 1.0, .3); L.append(P_('tailp', spike((0, -16, 58), (0, -33, 50), 9), Paint(nv), 'hips', 1.0, .4))
    def pirate(m, trim, bw='#8a5426', epa=False, bootc='#6a3e1e', sleevep=None): return [T, lw, top(b, m, 2.4, (62, 101), (11, 12), frontgap(8, .02), Paint(m, .15).fur(.05, 5).line(frontgap(8, .02), 3.4, trim, .75)), coat_skirt(b, m, trim, 42, 72, .62, .016, back=6), sleeves(m, (10.4, 9.8, 9.8)), cuffs(trim, UA + FA - 11, UA + FA - 1, 10, 1.6, .7, m), Hn] + belt(b, 67, bw, 3.4, GOLD, bw=7, bh=6, bg=bw) + boots(bootc, '#4a2a12', trim, 31, trim, None, None, 2.4, GOLD, .4, '#3a200e') + (epaulettes() and [epaulettes()] if epa else [])
    ponytail = P_('pony', curve([(0, -30, 150), (-6, -48, 156), (-12, -66, 146), (-20, -86, 128)], [6, 11, 11, 1], 16, ((1, 0, .2), .55)), Paint(nv, .2).fur(.12, 5, (0, 1, 0)), 'hair', 1.0, 1.0)
    bag = [P_('bag', box((-(b.R + 7), -3, 60), (6.4, 10.5, 9.5), 3.4), Paint('#a8622a', .35).line(slab(2, 60, 60.3), 1.2, '#6a3a14').fill(box((-(b.R + 13), -3, 60), (4, 2.4, 4), .8), GOLD, .8), 'hips', .9, .8), P_('bagstrap', chain([(-(b.R + 5), 2, 68), (-8, b.R * b.sq + 3.5, 80), (8, b.R * b.sq + 2.5, 92), (17, 8, 101)], 2.4, ((0, 1, 0), .5)), Paint('#a8622a', .35), 'hips', .85, .6), P_('bagstrapb', chain([(-(b.R + 5), -8, 68), (-8, -b.R * b.sq - 4.5, 82), (8, -b.R * b.sq - 3.5, 94), (17, -7, 102)], 2.4, ((0, 1, 0), .5)), Paint('#a8622a', .35), 'hips', .85, .6)]
    if c == 0: L += captain_hat(nv) + pirate('#20285e', GOLD) + bag + [ponytail] + scarf('#e0222a', True, 100, 14.5, 4.6, front=True)
    elif c == 1: L += captain_hat('#1c3a9a', GOLD, '#e0222a', 'anchor', GOLD, '#ffffff') + pirate('#1c3a9a', GOLD, '#ffffff', True, '#15151f') + [ponytail] + cape('#d8222a', GOLD, 'anchor', GOLD, zb=36)
    elif c == 2: L += captain_hat('#1a1a22', '#8a8fa0', '#7a0e14', 'skull', WH) + pirate('#1f1f2a', '#a8842a', '#3a2412', False, '#1a1a22') + scarf('#7a0e14', True, 100, 14.5, 4.6, front=True) + bag; L.append(P_('patchb', tor((0, -1, 152), 36.6, 1.0, (-14, 0, 0), .95, 1.4), Paint('#15151d', .3), 'head', .9, .5))
    elif c == 3:
        L += [P_('sailor', U(cyl((0, -2, 173), 35, 8, 5.5, (-4, 0, 0)), k=1), Paint(WH, .2).fur(.04, 5), 'head', 1.1, 1.0), P_('sband', cyl((0, -1.5, 163), 34, 5.2, 1.4, (-4, 0, 0), sq=.94), Paint('#1c3a9a', .3).line(slab(2, 160, 160.2), 1.0, GOLD).decal(emblem('anchor', 11, GOLD), (0, 34, 166), (14, 14)), 'head', .95, .8)]
        st = Paint(WH, .15); st.L.append(lambda P, N, C, A: (np.where((((P[:, 2]) % 9) < 3.2)[:, None], hexc('#1c3a9a'), C), A)); sl = Paint(WH, .15); sl.L.append(lambda P, N, C, A: (np.where((((np.c_[np.abs(P[:, 0]), P[:, 1:]] - SH) @ AD % 9) < 3.2)[:, None], hexc('#1c3a9a'), C), A)); L += [T, top(b, WH, 2.0, (60, 101), (11, 12), None, st), sleeves(WH, paint=sl), Hn, P_('scol', SUB(INT(OFF(b.T, 3.4), slab(2, 88, 104)), ell((0, 5, 106), (12, 17, 10)), frontgap(2, .8, 102)), Paint('#1c3a9a', .2).line(slab(2, 89.4, 89.6), 1.2, WH), 'hips', .9, .8), pants(b, '#1c3a9a', (13, 11, 10))] + scarf('#e0222a', False, 99, 14.5, 3.6, front=True) + belt(b, 66, WH, 2.4, GOLD, out=1.4) + shoes('#1c3a9a', WH, WH, 'anchor', WH)
    elif c == 4: L += hood('#3a9ae0', None, point=0, furrim='#fff6e8', open_=(32, 27), oz=140) + goggles('#a8702a', '#38c8ff', '#5a3a1a', 170, 32, 26, s=.86) + parka(b, '#3a9ae0', '#fff6e8', em=('snow', WH), glove='#1c5aa0', bootc='#6a4424', belt_='#6a4424')
    elif c == 5: L += crown(GOLD, '#1ac8b8', 169, 27, 7, 15, 7, front=5) + royal(b, '#12908a', '#d8fff6', GOLD, '#1ac8b8', nv, capec='#0e5a8a', em=('anchor', GOLD), erm=False, pantsc='#0e5a8a')
    else:
        k, y = '#1c2030', '#ffc81a'; p = Paint(k, .5).fill(MIR(slab(0, 16.5, 19)), y); L += goggles(y, '#58d0ff', BK, 164, 32, 16, s=1.12) + [P_('snork', chain([(40, 10, 140), (44, 4, 156), (45, -2, 192)], 2.8), Paint(y, .7).fill(slab(2, 182, 188), '#ff5a2a'), 'head', .9, .6), P_('wetcap', INT(OFF(U(SK, ell((0, 3, 126), (30, 28, 18)), k=12), 1.8), plane(0, .9, -1, -139)), Paint(k, .5).fill(slab(0, -2.4, 2.4), y), 'head', 1.0, 1.0)]
        L += [top(b, k, 1.8, (58, 103), (9, 8), None, p.line(slab(0, -.2, .2), .8, '#8a90a8')), sleeves(k, (9.6, 8.8, 8.4), paint=Paint(k, .5).fill(MIR(XF(slab(2, -14, -11), (0, 0, 0), SH, ARMROT)), y)), cuffs(y, UA + FA - 5, UA + FA - 1, 8.6, .4), hands(k, 1.0, .5), pants(b, k, (13, 11, 10), 22, Paint(k, .5).fill(slab(2, 40, 43), y))] + belt(b, 66, '#3a4258', 2.8, SILV, out=1) + backpack(y, k, tanks=True, b=b) + shoes(y, k, None, None, lace=None, high=24, tread='#3a4258')
    return L, FACE


# ================================================================== كونغ
def panda_head(ears=True):
    H = U(ell((0, 0, 145), (38, 34, 32)), MIR(ell((17, 10, 128), (21, 20, 15))), ell((0, 29, 129.5), (13.5, 12, 9)), ell((0, 22, 119), (14, 15, 7.5)), k=11); H = SUB(H, MIR(ell((15.5, 44, 145), (11, 12, 11))), k=7); bk = '#1d1c26'; patch = MIR(ell((17.5, 24, 141.5), (13.0, 26, 14.4), (0, -26, 0)))
    p = Paint('#fbfbff', .12).fur(.05, 4).fill(patch, bk, w=.7); L = animal(H, p, dict(z=125.2, w=11.0, lift=3.6, gap=6.4, skew=1.2, dip=-1.4, depth=11), dict(ex=15.4, ez=142.0, r=(8.6, 6.0, 9.4), iris=('#5a2408', '#e8802a'), line='#08070c', ang=.36, open_=.40, yaw=20, irx=.68), ('#0c0b12', 4.0, 17, 151.0, 4.4, 3.4), bk, teeth=2.6, lip='#3a3440'); y = surf(H, 0, 133)
    L.append(P_('nose', U(ell((0, y + .4, 133.4), (5.2, 2.8, 3.0)), ell((0, y + .2, 131.2), (2.6, 2.4, 2.6)), k=2), Paint('#15141c', .97), 'head', .7, .4))
    if ears: L.append(P_('pears', MIR(ell((27, -6, 172), (11, 7, 11), (0, 0, 0))), Paint(bk, .2).fur(.10, 3).fill(MIR(ell((26.4, 0, 172), (6.2, 6, 6.2))), '#7a2a30', w=1.0), 'head', .95, .7))
    return L


def bamboo_hat(col='#ffc84a', crown_=True):
    n = Node(lambda P: np.maximum((np.abs(P[:, 2] - (187 - .52 * np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2 + 60))) - 1.5) * .85, np.sqrt(P[:, 0] ** 2 + P[:, 1] ** 2) - 62), [-63, -63, 150], [63, 63, 190]); p = Paint(col, .4)
    def ribs(P, N, C, A):
        r = np.hypot(P[:, 0], P[:, 1]); a = ang(P); m = (np.abs(np.sin(a * 10)) * r < 1.4) | (np.abs((r % 12) - 6) < .4); C = np.where(m[:, None], C * .66, C); C = C * (1 + .06 * np.sin(r * 2.2))[:, None]; C = np.where((r > 58.5)[:, None], hexc('#e09a1a'), C); return C, A
    p.L.append(ribs); L = [P_('bamboo', n, p, 'head', 1.2, 1.7)]
    if crown_: L += crown(GOLD, None, 184, 14.5, 5, 11, 7)
    return L


def beads(z=100, R=17.5, n=11, col='#e01f22'):
    B = [ell((np.sin(a) * R, np.cos(a) * R * .95 + 1, z - 4 * np.cos(a) - (2.5 if abs(a) < .4 else 0)), 4.5) for a in np.arange(n) * 2 * np.pi / n]; return [P_('beads', U(*B), Paint(col, .95), 'hips', .85, 1.3)]


def kung(c=0):
    bk, wh = '#1d1c26', '#fbfbff'; b = Body(wh, 1.16, .92, 6); L = panda_head(c not in (3, 6)); T = P_('torso', b.T, Paint(wh, .1).fur(.05, 4).fill(half((0, 0, -1), -92), bk, w=.6), 'hips'); paw = lambda s=1.06: hands(bk, s, .2)
    def robe(m, tr, pt, em='swirl', emc=GOLD, inner=None): 
        pp = Paint(pt, .15).fur(.05, 5).decal(emblem(em, 16, emc), (22, 9, 50), (21, 21), d=(.75, .66, 0), mirror=True, depth=10); q = Paint(m, .25).fur(.06, 5).line(frontgap(7, .10), 3.6, tr, .75).decal(emblem(em, 24, emc), (0, -20, 84), (31, 31), d=(0, -1, 0))
        return [T, top(b, m, 2.4, (62, 101), (13, 13), frontgap(7, .10), q), coat_skirt(b, m, tr, 47, 71, .50, .022, back=3), sleeves(m, (11, 10.6, 11)), cuffs(tr, UA + FA - 8, UA + FA - 1, 11, .8, .7), pants(b, pt, (15, 14, 12), 26, pp)]
    def sash(col): return [P_('sash', tor((0, 0, 68), b.R + 1.4, 1.9, None, b.sq + .02, 2.8), Paint(col, .25).fur(.10, 4), 'hips', .9, .8), P_('knotk', U(ell((3, b.R * b.sq + 4, 67), (5, 3.4, 4.6)), MIR(ell((8, b.R * b.sq + 3.4, 69), (6.4, 2.8, 4.4), (0, 24, 0))), ribbon([(2, b.R * b.sq + 4, 65), (-1, b.R * b.sq + 6, 55), (-3, b.R * b.sq + 6, 45)], [3, 4.6, 5.2], 1.3), ribbon([(5, b.R * b.sq + 4, 65), (10, b.R * b.sq + 5, 56), (14, b.R * b.sq + 4, 49)], [3, 4.2, 4.8], 1.3), k=1), Paint(col, .25).fur(.10, 4), 'hips', .85, .9)]
    sh = lambda m, tr: boots(m, '#8a4a1a', tr, 24, None, None, None, .6, None, .4, '#5a2a0e') + [P_('ankw', MIR(cyl((14.7, 0, 25), 9.4, 4, 2)), Paint(wh, .1), 'shin', .85, .5)]
    if c == 0: L += bamboo_hat() + beads() + robe('#d8201f', GOLD, '#26242e') + sash('#e0262a') + [paw()] + sh('#c81e22', GOLD)
    elif c == 1: L += bamboo_hat('#e8d088') + beads(col='#8a4a1a') + robe('#f2ead8', '#8a5a1a', '#6a4a2a', 'paw', '#8a5a1a') + sash('#8a5a1a') + [paw()] + sh('#6a4a2a', '#c8a05a')
    elif c == 2: L += captain_hat('#1c1c2a', GOLD, '#c81e22', 'star', GOLD, '#e0222a') + [top(b, '#23233a', 2.4, (62, 102), (10, 9), None, Paint('#23233a', .2).fur(.05, 5).line(MIR(slab(0, 7.9, 8.1)), 1.4, GOLD, .8).fill(MIR(U(*[ell((8, 24, z), (1.8, 9, 1.8)) for z in (76, 84, 92)])), GOLD, .9)), coat_skirt(b, '#23233a', GOLD, 45, 71, .4), sleeves('#23233a', (11, 10.4, 10.4)), cuffs('#c81e22', line=GOLD), epaulettes(), paw(), pants(b, wh, (14, 12.4, 11))] + belt(b, 68, '#c81e22', 3.0, GOLD, 'star', '#c81e22', out=1.6) + boots('#15151f', '#15151f', GOLD, 33, gloss=.9) + cape('#c81e22', GOLD, 'star', GOLD)
    elif c == 3: L += dragon_head() + robe('#c81e1a', GOLD, '#8a1410', 'flame', GOLD) + sash(GOLD) + [paw()] + sh('#c81e1a', GOLD) + pauldrons('#c81e1a', GOLD, 1.05)
    elif c == 4: L += hood('#2f8ad8', None, point=0, furrim=WH, open_=(34, 28), oz=140) + goggles('#c8902a', '#58d0ff', '#5a3a1a', 172, 33, 26, s=.88) + parka(b, '#2f8ad8', WH, em=('snow', WH), glove=bk, belt_='#6a4424')
    elif c == 5: L += crown(GOLD, '#b03aff', 168, 29, 7, 15, 8, front=4) + royal(b, '#5a24a8', '#fff0d0', GOLD, '#ff2a5a', bk, capec='#5a24a8', em=('swirl', GOLD), pantsc='#fff0d0') + beads(103, 17, 11, GOLD)
    else: L += hood('#1c1a24', '#8a1418', point=14, open_=(34, 28), oz=140) + [T, top(b, '#26232f', 2.4, (60, 102), (9, 8), None, Paint('#26232f', .15).fur(.06, 5).line(plane(1, 0, -.55, -42), 1.6, '#c81e22')), coat_skirt(b, '#26232f', '#8a1418', 45, 71, .25, .02), sleeves('#26232f', (11, 10, 9.6)), cuffs('#c81e22', UA + FA - 11, UA + FA - 1, 9.6, .4, .3, '#1c1a24'), paw(), pants(b, '#1c1a24', (14, 12.6, 11))] + sash('#c81e22') + sh('#26232f', '#c81e22') + cape('#1c1a24', '#8a1418', 'paw', '#c81e22', ragged=1.0)
    return L, ((0, 0, 140), 42, 36, 2.0)


# ================================================================== سوسو
def flame_hair(c1, c2, c3, crown_z=0):
    cap = INT(OFF(kid_head(.96), 2.2), plane(0, .85, -1, -141), k=1.5); F = []
    for s in (-1, 1): F += [curve([(s * 2, 31, 168), (s * 17, 34, 160), (s * 30, 25, 148), (s * 36, 15, 134), (s * 40, 14, 122)], [5, 8.6, 7.8, 5.6, .5], 14, ((s * .5, 1, 0), .62)), curve([(s * 30, 8, 158), (s * 39, 0, 142), (s * 40, -4, 124), (s * 46, -10, 112)], [6, 7.4, 6.4, .5], 12, ((1, .2, 0), .7))]
    rows = [(-30, 62, 24, 8.6, (-.2, -.8, 1.2)), (10, 66, 30, 9.6, (.1, -.9, 1.3)), (45, 60, 24, 8.6, (.3, -.8, 1.1)), (-80, 50, 26, 9, (-.6, -1.0, .8)), (80, 50, 26, 9, (.6, -1.0, .8)), (180, 82, 32, 10.5, (0, -.8, 1.0)), (-135, 58, 32, 10, (-.6, -.7, 1.0)), (135, 58, 32, 10, (.6, -.7, 1.0)), (180, 56, 32, 10.5, (.1, -.6, 1.2)), (-108, 26, 28, 9.4, (-.9, -.7, .5)), (108, 26, 28, 9.4, (.9, -.7, .5)), (-140, 34, 32, 10.5, (-1.0, -.5, .5)), (140, 34, 32, 10.5, (1.0, -.5, .5)), (-128, 6, 30, 10, (-1.2, -.3, -.15)), (128, 6, 30, 10, (1.2, -.3, -.15)), (-160, 14, 30, 11, (-.5, -.3, -1.1)), (160, 14, 30, 11, (.5, -.3, -1.1)), (180, 30, 32, 11.5, (0, -.2, -1.2)), (-140, -14, 26, 10, (-.8, -.2, -1.0)), (140, -14, 26, 10, (.8, -.2, -1.0)), (180, -10, 28, 11, (0, -.2, -1.3))]
    c0 = np.array([0, -2, 146], f32); a1, a2, a3 = hexc(c1), hexc(c2), hexc(c3)
    def base(P, N): r = np.linalg.norm((P - c0) / np.array([1, 1, .95], f32), axis=1) + 5 * (noise(P, 5, 3) - .5); t = np.clip((r - 46) / 16, 0, 1)[:, None]; u = np.clip((r - 58) / 12, 0, 1)[:, None]; k = (P[:, 1] < 14)[:, None]; return a1 + ((a2 - a1) * t + (a3 - a2) * u) * k
    return [P_('hair', U(cap, *F, *hair_spikes(rows), k=3.2), Paint(base, .5).strands((0, -4, 146), .16), 'head', 1.1, 2.4)]


def wings(c1='#e0261a', c2='#ff7a1a', c3='#ffe04a', s=1.28):
    F = []
    for i, (a, l, r) in enumerate([(78, 62, 6.6), (62, 62, 6.8), (46, 58, 6.8), (30, 52, 6.6), (14, 45, 6.2), (-2, 38, 5.8), (-18, 31, 5.4)]):
        t = np.radians(a); d = np.array([np.cos(t), -.12, np.sin(t)]); p0 = np.array([9 + i * .4, -17.5, 93 - i * 2.6]); F.append(curve([p0, p0 + d * l * .5 * s + (0, -2, 0), p0 + d * l * s], [r * .7, r, .6], 9, ((.1, 1, 0), .34)))
    for i, (a, l, r) in enumerate([(66, 34, 6.4), (44, 32, 6.4), (22, 28, 6.0), (0, 22, 5.6)]): t = np.radians(a); d = np.array([np.cos(t), -.1, np.sin(t)]); p0 = np.array([8, -20, 92 - i * 2.4]); F.append(curve([p0, p0 + d * l * .5 * s, p0 + d * l * s], [r * .8, r, .6], 7, ((.1, 1, 0), .34)))
    a1, a2, a3 = hexc(c1), hexc(c2), hexc(c3); o = np.array([6, -17, 90], f32)
    def base(P, N): r = np.linalg.norm(np.c_[np.abs(P[:, 0]), P[:, 1:]] - o, axis=1) + 6 * (noise(P, 4, 2) - .5); t = np.clip((r - 14) / 20, 0, 1)[:, None]; u = np.clip((r - 34) / 16, 0, 1)[:, None]; return a1 + (a2 - a1) * t + (a3 - a2) * u
    return [P_('wings', MIR(U(*F, k=.8)), Paint(base, .45), 'wing', 1.0, 2.4, hide=.8)]


def tiara(col=GOLD, gem='#ff1a2a', z=161):
    b = tor((0, -.5, z), 36.6, 1.7, (-10, 0, 0), .94, 1.7); f = prism([(-15, -3), (-9, 3), (0, 14), (9, 3), (15, -3), (0, -8)], 1.4, (0, 35.5, z + 6), (8, 0, 0), .7, 1.0); return [P_('tiara', U(INT(b, half((0, -1, 0), 14)), f, k=1), Paint(col, .9), 'head', .85, 1.1), P_('tgem', prism([(0, 7), (4.4, 0), (0, -7), (-4.4, 0)], 2.4, (0, 36.4, z + 6), (8, 0, 0), .5, 1.4), Paint(gem, .98).grad(2, z, z + 12, gem, '#ff9aa0', .6), 'head', .7, .5)]


def sosu(c=0):
    b = Body(SKIN2, .86); sk = SKIN2
    def fm(v): taper(v, [(-7, 15.5), (0, 10.2), (7, 15.5)], [.3, 1.5, .3], '#ffc420'); taper(v, [(-6, 19), (0, 14.6), (6, 19)], [.3, 1.2, .3], '#ffc420')
    ir = {4: ('#0a3ab0', '#58c8ff'), 6: ('#6a1a5a', '#ff6ab8')}.get(c, ('#4a1c08', '#e07a1e')); br = {4: '#2a4a9a', 6: '#a02a6a'}.get(c, '#5a1410'); L = kid(sk, kid_eyes(ir, br, True, .12, 19.5, 22.5, 17, 2.4, 'open', drop=2.0, brow_z=14.6, bx=6.0, extra=fm), jaw=.96); L.append(P_('earring', MIR(ell((39.5, 1, 124), (2.8, 2.8, 3.8))), Paint(GOLD, .95), 'head', .7, .3))
    def body(m, tr, gem, wg=None, arm=None):
        p = Paint(m, .35).fur(.05, 5).line(INT(ell((0, 18, 100), (13, 24, 12)), half((0, -1, 0), 0)), 1.8, tr, .85); R = [P_('torso', b.T, Paint(sk), 'hips'), top(b, m, 1.6, (58, 96), (13, 14), None, p), skirt(b, m, tr, 43, .12, .042), arms(b, sk, (6.0, 5.2, 4.9)), legs(sk, (8.0, 6.8, 6.2)), cuffs(m, UA + FA - 11, UA + FA - 1, 7.2, 1.0, .4, tr), hands(m, .96, .4)] + pauldrons(tr, m, .74) + belt(b, 70, tr, 2.0, None, gem=(tr, gem), out=.8) + boots(m, '#7a3a12', tr, 34, tr, None, None, 2.4)
        R.append(P_('bootwing', MIR(U(*[curve([(24, -4, 20 + i * 2), (30, -10 - i, 25 + i * 4), (32, -17 - i, 31 + i * 5)], [2.4, 3.2, .4], 6, ((1, 0, 0), .4)) for i in range(3)], k=.6)), Paint(tr, .8), 'shin', .8, .7)); return R + (wings(*wg) if wg else [])
    if c == 0: L += flame_hair('#d81a1a', '#ff5a14', '#ffc02a') + tiara() + body('#d01c20', GOLD, '#ff1a2a', ()) or []
    if c == 0: L += wings()
    elif c == 1: L += flame_hair('#f0901a', '#ffb82a', '#fff08a') + tiara(GOLD, '#ff4a1a') + body('#f0a01a', '#fff0b0', '#ff3a1a') + wings('#f08a10', '#ffc42a', '#fff6b0')
    elif c == 2: L += flame_hair('#7a1410', '#e0400e', '#ff9a1a') + captain_hat('#1c161c', GOLD, '#c81e22', 'flame', '#ff7a1a', '#ff3a1a') + body('#2a161a', '#ff7a1a', '#ff3a1a') + wings('#5a100c', '#e84a10', '#ffb02a')
    elif c == 3: L += flame_hair('#d81a1a', '#ff5a14', '#ffc02a') + dragon_head('#e02a18') + body('#e02a18', GOLD, '#ffb01a') + wings()
    elif c == 4: L += flame_hair('#5a8af0', '#8ac8ff', '#f0fbff') + ice_crown(SILV, '#8ae0ff', 164, 30) + body('#4a8ae8', '#e8f6ff', '#2ad0ff') + wings('#3a7ae0', '#8ad0ff', '#f4fdff')
    elif c == 5: L += flame_hair('#c8141c', '#f0401a', '#ffb02a') + crown(GOLD, '#ff1a3a', 167, 28.5, 7, 15, 7, front=6) + body('#a81428', GOLD, '#ff1a3a') + wings() + cape('#a81428', WH, 'flame', GOLD, zb=36, w1=32) + [collar_fur(b, WH, 99, 14.5, 5)]
    elif c == 6: L += flame_hair('#ff4aa0', '#ff8ac8', '#ffe0a0') + flower_ring(['#ffffff', '#ffc0e0', '#ff7ab8'], 163, 36.5, 10, tilt=2) + body('#ff8ac0', '#fff0c8', '#ff4aa0') + wings('#ff6ab0', '#ffb0d8', '#fff4d8')
    return L, FACE


# ================================================================== زين
def swept_hair(c1, c2, shade=None, low=False):
    cap = INT(OFF(kid_head(), 2.4), plane(0, .70, -1, -143), k=1.5); F = [curve([(-6, 26, 172), (6, 38, 168), (18, 38, 158), (26, 33, 147)], [6, 9, 8, .5], 12, ((0, 1, 0), .7)), curve([(-4, 27, 173), (-14, 38, 166), (-24, 34, 155), (-31, 28, 146)], [6, 8.6, 7.4, .5], 12, ((0, 1, 0), .7)), curve([(12, 24, 172), (26, 30, 164), (36, 22, 150), (39, 16, 136)], [6, 8.4, 6.8, .5], 12, ((.6, 1, 0), .7)), curve([(0, 28, 172), (0, 39, 165), (4, 40, 155), (9, 38, 148)], [5, 7, 5.6, .4], 10, ((0, 1, 0), .7))]
    rows = [(-25, 62, 24, 8.6, (-.2, -.7, 1.1)), (20, 64, 28, 9.4, (.1, -.8, 1.2)), (60, 58, 24, 8.4, (.4, -.7, 1.0)), (-70, 56, 25, 8.6, (-.4, -.8, .9)), (180, 82, 29, 10, (0, -.9, 1.0)), (-130, 58, 29, 9.6, (-.6, -.8, .9)), (130, 58, 29, 9.6, (.6, -.8, .9)), (180, 56, 29, 10.4, (.1, -.7, 1.1)), (-100, 28, 24, 8.4, (-.8, -.8, .4)), (100, 28, 24, 8.4, (.8, -.8, .4)), (-142, 32, 28, 10, (-1.0, -.5, .4)), (142, 32, 28, 10, (1.0, -.5, .4)), (-128, 4, 24, 9, (-1.1, -.3, -.3)), (128, 4, 24, 9, (1.1, -.3, -.3)), (-160, 14, 26, 10.4, (-.5, -.3, -1.1)), (160, 14, 26, 10.4, (.5, -.3, -1.1)), (180, 28, 28, 11, (0, -.2, -1.2)), (-145, -14, 20, 9, (-.6, -.2, -1.0)), (145, -14, 20, 9, (.6, -.2, -1.0)), (180, -10, 23, 10, (0, -.2, -1.3))]
    if low: rows = rows[8:]
    return [P_('hair', U(cap, *F, *hair_spikes(rows), k=3.0), Paint(c1, .5).grad(2, 126, 196, shade or c2, c1, .75).strands((0, -4, 146), .15), 'head', 1.05, 2.3)]


def zain_face(mk, ir=('#0a3ac8', '#4ab8ff'), edge=None, brow_=None):
    def ex(v):
        P = [(0, 8.4), (10, 14.6), (24, 17), (34, 13.6), (36, 4), (31, -6), (18, -10), (7, -6.4), (0, -2.4)]; v.smooth(P + [(-x, y) for x, y in P[::-1][1:-1]], True)
        if edge: v.stroke(edge, 2.0, keep=True)
        v.fill(mk)
    e = kid_eyes(ir, brow_, False, .36, 18.5, 18.5, 19, 3.0, 'teeth', drop=3.6, lid=mk); e.mask = (mk, edge); return e


def hero_suit(b, m, k, tr=GOLD, em='bolt', emc='#ffd84a', plate=SILV, sk=SKIN, capec=None, sleevec=None):
    p = Paint(m, .4).fill(half((0, 0, -1), -93), k).line(slab(2, 92.4, 92.6), 1.8, plate, .9).fill(MIR(ell((21, 0, 78), (7, 40, 13))), k).decal(emblem(em, 17, emc), (0, 16, 82), (22, 22)); L = [top(b, m, 1.8, (58, 103), (8, 6), None, p), short_sleeves(k, m, 15), arms(b, sk), cuffs(m, UA + FA - 14, UA + FA - 1, 8.0, .8, .7, plate), hands(m, 1.02, .4, sk if sleevec is None else None), pants(b, k, (11.4, 9.6, 8.6), 24, Paint(k, .4).fill(slab(2, 45, 48), tr, .7).fill(slab(2, 50, 70), m)), kneepads(m, plate)] + belt(b, 66, tr, 2.4, tr, bw=5, bh=4, bg=k, out=1.2) + shoes(m, WH, None, em, emc, plate, WH, edge=plate, high=27, tread='#2a5ac8'); L.append(P_('cufft', cuff(UA + FA - 15, UA + FA - 12.4, 8.8, 1.0), Paint(tr, .8), 'forearm', .8, .5)); return L


def zain(c=0):
    b = Body(SKIN); bl, k = '#1a56e8', '#1b1c28'
    if c == 0: L = kid(SKIN, zain_face('#1450d8', edge='#0a2a80')) + swept_hair('#e4e2f4', '#9a98cc') + hero_suit(b, bl, k) + scarf(bl, True, 101, 14, 5.0, ('bolt', '#7ae0ff'))
    elif c == 1: L = kid(SKIN, zain_face('#0a2a9a', edge='#38c8ff')) + swept_hair('#e4f2ff', '#5aa8f0') + hero_suit(b, '#12309a', '#0c1230', '#38c8ff', emc='#7af0ff', plate='#8ad8ff') + cape('#1a4ae8', '#38c8ff', 'bolt', '#d8f8ff', zb=34) + scarf('#1a4ae8', False, 101, 14, 4.8)
    elif c == 2: L = kid(SKIN, zain_face('#5a4a9a', edge=GOLD)) + swept_hair('#d8dcf0', '#8a90c0') + hero_suit(b, '#4a4a78', '#23233a', GOLD, emc=GOLD, plate=GOLD) + pauldrons('#6a6aa8', GOLD, .95, 'bolt', GOLD) + cape('#3a3a6a', GOLD, 'bolt', GOLD, zb=34, ragged=.8) + [P_('leaf', MIR(U(*[curve([(33, 8 - i * 9, 158 + i * 2.5), (38, 4 - i * 9, 163 + i * 3), (40, -3 - i * 9, 170 + i * 3)], [1.6, 3, .4], 6, ((1, 0, 0), .4)) for i in range(4)], k=.5)), Paint(GOLD, .9), 'head', .8, .8)]
    elif c == 3: L = kid(SKIN, zain_face('#17171f', edge=GOLD)) + swept_hair('#2a2a36', '#0e0e14', '#15151c') + hero_suit(b, '#20202a', '#101016', GOLD, emc=GOLD, plate=GOLD) + cape('#15151c', GOLD, 'bolt', GOLD, zb=34) + scarf('#15151c', False, 101, 14, 4.8)
    elif c == 4: L = kid(SKIN, zain_face('#2a8ae0', edge=WH)) + swept_hair('#f0f8ff', '#8ac4f0') + parka(b, '#2a8ae0', WH, em=('snow', WH), glove='#1a5ab0', bootc='#2a8ae0', pantsc='#1a3a7a')
    elif c == 5: L = kid(SKIN, zain_face('#1a3ac0', edge=GOLD)) + swept_hair('#e4e2f4', '#9a98cc', low=True) + crown(GOLD, '#2a8aff', 171, 29.5, 7, 14, 7, front=4) + royal(b, '#1a3ac0', '#e8f0ff', GOLD, '#2a8aff', '#1a3ac0', capec='#1a3ac0', em=('bolt', GOLD))
    else: L = kid(SKIN, zain_face('#2a5ae0', edge='#8ae0ff')) + swept_hair('#e4e2f4', '#9a98cc', low=True) + headphones(WH, '#38c8ff', 142) + spacesuit(b, em=('bolt', '#ffd23a'), light='#38c8ff')
    return L, FACE


# ================================================================== آرثر
def wolf_head(fur='#dfe6fb', sh='#7d9be8', dark='#4a6ad0', ears=True):
    H = U(SK, MIR(ell((17, 11, 129), (15, 17, 13))), ell((0, 30, 131.5), (14.5, 17, 9.5)), ell((0, 43, 133.5), (9.5, 9.5, 7)), ell((0, 26, 119.5), (12.5, 17, 7)), k=9); H = SUB(H, MIR(ell((15.5, 42, 146), (11, 12, 10))), k=7); v = Cv(76, 56, 12)
    for s in (1, -1): v.smooth([(s * 4, 3), (s * 14, 12), (s * 30, 15), (s * 33, 3), (s * 20, -6), (s * 8, -4)], True).fill(sh)
    p = Paint(fur, .15).fur(.09, 3).fill(INT(plane(0, .30, -1, -157), half((0, 1, 0), 60)), sh, w=2.5); face_decal(p, v.img(), 142)
    L = animal(H, p, dict(z=126.4, w=13.0, lift=4.0, gap=9.4, skew=.6, dip=-1.0, depth=16, pw=.75), dict(ex=15.2, ez=143.2, r=(9.0, 6.2, 8.8), iris=('#0a4ac8', '#68e0ff'), line='#141a3a', ang=.44, open_=.32, yaw=22), ('#ffffff', 3.6, 23, 152.5, 5.6, 5.4), sh, teeth=2.0, lip='#2a2440', fangs=((-8.4, 5.6, 2.0), (8.4, 5.6, 2.0), (-4.4, 3.6, 1.3), (4.4, 3.6, 1.3)))
    L.append(P_('fangsl', MIR(spike((6.2, surf(H, 6, 118) - 2.0, 117.6), (6.2, surf(H, 6, 118) - 1.6, 123.2), 1.8, n=4)), Paint('#ffffff', .8), 'jaw', .6, .3, hide=2)); L.append(P_('nose', U(ell((0, 51.6, 138), (5.4, 3.8, 3.8)), ell((0, 50.6, 135.6), (2.6, 3, 2.6)), k=2), Paint('#15182a', .97), 'head', .75, .4)); T_ = []
    for s in (-1, 1): T_ += [spike((s * 28, 8, 138), (s * 48, -6, 136), 9.5, (0, 0, -3)), spike((s * 27, 10, 129), (s * 46, -4, 121), 9.5, (0, 0, -3)), spike((s * 22, 12, 121), (s * 36, 2, 107), 8.6, (0, 0, -2)), spike((s * 12, 16, 116), (s * 18, 10, 101), 7.6, (0, 0, -1))]
    L.append(P_('mane', U(*T_, *hair_spikes([(-60, 58, 20, 8.6, (-.4, -.8, .8)), (60, 58, 20, 8.6, (.4, -.8, .8)), (0, 78, 24, 9.6, (0, -.9, 1.0)), (-125, 58, 30, 10, (-.6, -.8, .9)), (125, 58, 30, 10, (.6, -.8, .9)), (180, 60, 32, 11, (0, -.7, 1.1)), (-98, 28, 28, 9.6, (-.9, -.8, .4)), (98, 28, 28, 9.6, (.9, -.8, .4)), (-142, 34, 32, 11, (-1.0, -.5, .4)), (142, 34, 32, 11, (1.0, -.5, .4)), (-122, 4, 30, 10.4, (-1.2, -.3, -.2)), (122, 4, 30, 10.4, (1.2, -.3, -.2)), (-160, 14, 32, 11.4, (-.6, -.3, -1.1)), (160, 14, 32, 11.4, (.6, -.3, -1.1)), (180, 30, 34, 12, (0, -.2, -1.2)), (-140, -16, 28, 10.6, (-.8, -.2, -1.0)), (140, -16, 28, 10.6, (.8, -.2, -1.0)), (180, -12, 30, 11.6, (0, -.2, -1.3))]), INT(OFF(SK, 2.2), plane(0, .55, -1, -146)), k=3), Paint(fur, .2).strands((0, -4, 146), .16).grad(2, 104, 190, sh, fur, .55), 'head', 1.1, 2.4))
    if ears: L.append(P_('wears', MIR(spike((20, -2, 170), (31, -6, 200), 9.5, (3, 0, 0), ((0, 1, 0), .5))), Paint(fur, .15).fur(.1, 3).fill(INT(MIR(spike((20, 3, 172), (30, -1, 194), 5.6, (3, 0, 0), ((0, 1, 0), .8))), half((0, -1, 0), 4)), '#8a9ae0', w=.6), 'ear', .95, .8))
    return L


def ice_armor(b, m, dk, tr=GOLD, gem='#38c8ff', furc=WH, capec=None, em='snow', emc=WH):
    L = [top(b, dk, 1.8, (58, 103), (9, 7)), chestplate(b, m, tr, gem, 3.4), sleeves(dk, (8.8, 8.2, 8.2)), cuffs(m, UA + 2, UA + FA - 4, 9.4, .8, .8, tr), cuffs(furc, UA + FA - 5, UA + FA, 9.6, .4, fur=True), hands(m, 1.04, .5), coat_skirt(b, m, tr, 47, 72, .30, .02, bone='shorts'), P_('hemfur', FURRY(tor((0, 0, 47), (b.R + 2.4) * 1.5, 3.2, None, b.sq + .02, 1.0), 1.4, 3.6), Paint(furc).fur(.14, 2.6), 'shorts', 1.1, 1.0), pants(b, dk, (12, 10, 9))] + pauldrons(m, tr, 1.12, em, emc) + belt(b, 69, '#7a4a22', 2.8, None, gem=(tr, gem), out=2.8) + boots(m, WH, tr, 34, None, None, furc, 1.8, tr, .6, '#8ab0f0') + cape(capec or m, furc, em, emc, zb=28, fur=True, w1=38) + [collar_fur(b, furc, 99, 16.5, 6)]
    L[4].name = 'cuffur'; return L


def arthur(c=0):
    b = Body('#dfe6fb', 1.06); bl, dk = '#1c50d0', '#1a2a6a'
    if c == 0: L = wolf_head() + ice_crown() + ice_armor(b, bl, dk)
    elif c == 1: L = wolf_head('#ffffff', '#b8c8f0') + crown(GOLD, '#38c8ff', 167, 29, 7, 15, 7, front=5) + ice_armor(b, '#eef2fc', '#8a9ad0', GOLD, '#38c8ff', WH, '#f4f6ff', 'crown', GOLD)
    elif c == 2:
        L = wolf_head(ears=False); w = '#f4f7ff'; L += [P_('whood', FURRY(U(INT(OFF(SK, 5), plane(0, .62, -1, -150)), ell((0, 28, 176), (13, 15, 8)), MIR(ell((14, 12, 182), (9, 9, 6))), k=6), 1.4, 4), Paint(w).fur(.12, 3).fill(ell((0, 42, 178), (4.6, 4, 3.6)), '#1a1c2e', .9).fill(MIR(ell((9.5, 33, 185), (3.6, 7, 2.2), (0, 20, 0))), '#58d0ff', GLOW), 'head', 1.15, 1.8), P_('whears', MIR(spike((22, -4, 180), (32, -10, 208), 9, (2, 0, 0), ((0, 1, 0), .5))), Paint(w).fur(.12, 3), 'head', .95, .8)] + ice_armor(b, '#8aa8d8', '#3a4a7a', SILV, '#58e0ff', w, '#e8eefc', 'paw', '#5a7ac8')
    elif c == 3: L = wolf_head(ears=False) + knight('#a8c8f0', '#e8fbff', None, (31, 26), 142) + ice_crown(SILV, '#8ae8ff', 168, 31)[-1:] + ice_armor(b, '#7ab0ee', '#2a4a8a', '#e8fbff', '#38e0ff', WH, '#5a9ae8')
    elif c == 4: L = wolf_head(ears=False) + beanie('#3a9ae8') + parka(b, '#3a9ae8', WH, em=('snow', WH), glove='#1c5ab0', scarf_=('#5ab4f5', WH))
    elif c == 5: L = wolf_head('#f4ecff', '#a898d8') + crown(GOLD, '#c03aff', 167, 29.5, 7, 17, 8, front=6) + ice_armor(b, '#e8a81a', '#7a4a10', '#fff0b0', '#c03aff', '#fff6e0', '#6a2ab8', 'crown', GOLD)
    else: L = wolf_head('#aab0d8', '#5a4a9a') + ice_crown('#4a4468', '#b06aff', 166, 29) + ice_armor(b, '#34305a', '#1a1830', '#9a5aff', '#d08aff', '#7a78a8', '#241f48', 'bolt', '#b06aff')
    return L, ((0, 0, 145), 40, 36, 2.0)


# ================================================================== فوكسي
def fox_head(ears=True, tuft=True):
    og = '#ff7f14'; H = U(SK, MIR(ell((19, 12, 129), (16.5, 17, 13.5))), ell((0, 29, 129.5), (15, 15.5, 9)), ell((0, 40, 132), (8.5, 8.5, 6)), ell((0, 25, 120), (12.5, 14, 7)), k=9); H = SUB(H, MIR(ell((15.5, 43, 146), (11, 12, 11))), k=7)
    wm = U(ell((0, 36, 121), (22, 27, 13)), MIR(ell((27, 16, 122), (22, 26, 12.5))), k=6)
    p = Paint(og, .2).fur(.09, 3).fill(wm, '#fff6ea', w=1.0); p.L.append(lambda P, N, C, A: (C * (1 - .16 * ((np.abs(P[:, 0]) < 4.5) & (P[:, 2] > 157) & (P[:, 1] > 0)))[:, None], A))
    L = animal(H, p, dict(z=125.4, w=12.6, lift=4.6, gap=6.4, skew=.6, dip=-1.6, depth=12, pw=.7), dict(ex=15.2, ez=143.5, r=(9.6, 6.4, 11.4), iris=('#5a2008', '#f08a1e'), ang=.26, open_=.48, yaw=22), ('#4a1c0c', 4.6, 20, 154.5, 4.2, 4.4), og, teeth=2.8)
    L.append(P_('nose', U(ell((0, 48.0, 135.8), (5.2, 3.8, 3.6)), ell((0, 47.4, 133.4), (2.6, 3.0, 2.6)), k=2), Paint('#17121a', .98), 'head', .7, .5))
    L.append(P_('tufts', MIR(U(spike((27, 7, 138), (53, -8, 142), 9.5, (0, 0, -3)), spike((27, 9, 130), (53, -4, 129), 9.0, (0, 0, -3)), spike((24, 11, 122), (44, 2, 114), 7.8, (0, 0, -2)), k=3)), Paint(og, .2).fur(.09, 3).fill(MIR(plane(-.10, 0, 1, 129)), '#fff6ea', w=1.6), 'head', 1.0, 1.2))
    if ears: L.append(P_('earf', MIR(spike((22, -3, 166), (39, -8, 211), 14, (4, 0, 2), ((.25, 1, 0), .48))), Paint(og, .2).fur(.09, 3).grad(2, 198, 208, og, '#4a200e', .9).fill(INT(MIR(spike((23, 5, 169), (37.5, 0, 202), 9.0, (4, 0, 2), ((.25, 1, 0), .9))), half((0, -1, 0), 2.0)), '#ff9a9a', w=.8).fill(INT(MIR(spike((21, 6, 168), (27, 4, 184), 5, (0, 0, 0))), half((0, -1, 0), 2)), '#fff6ea', w=1.0), 'ear', 1.0, 1.5))
    if tuft: L.append(P_('ftuft', U(spike((0, 8, 174), (5, 0, 190), 5.4, (0, 0, 2)), spike((-4, 6, 174), (-5, -4, 188), 5, (0, 0, 2)), spike((4, 4, 174), (12, -6, 184), 5, (0, 0, 2)), k=2), Paint(og, .2).fur(.09, 3), 'head', .9, .5))
    return L


def fox_goggles(fr='#b9c8e6', lens='#1f7af0', strap_=BK, z=164.5):
    """نظارة الصورة: إطار واحد زاوي بعدستين مائلتين وحزام."""
    o = [(q[0] * 1.10, q[1] * 1.12) for q in [(.6, -4.5), (1.6, 6.5), (6, 9.5), (17, 9.8), (22, 5), (21, -3.5), (15, -9), (6.5, -8.5)]]; i = [(q[0] * .80 + 2.3, q[1] * .74 + .1) for q in o]; c = (0, 32.2, z); r = (6, 0, -19)
    F = MIR(prism(o, 3.2, c, r, 1.6)); IN = MIR(prism(i, 9, c, r, 1.0)); G = MIR(prism(i, 2.6, c, r, 1.0, 1.6)); lp = Paint(lens, .98).grad(2, z - 7, z + 9, '#0a48d8', '#4ac0ff', .85); lp.L.append(lambda P, N, C, A: (C + (1 - C) * (.75 * (np.abs(((np.abs(P[:, 0]) - 11) * .8 + (P[:, 2] - z) * .6 + 3.6) % 40 - 2.2) < 1.5) + .5 * (np.abs(((np.abs(P[:, 0]) - 11) * .8 + (P[:, 2] - z) * .6 + 8.2) % 40 - 2.2) < .6))[:, None], A))
    return [P_('gogf', SUB(U(F, box((0, 34.5, z + 1.5), (3, 2.4, 3.0), 1.4), k=1.5), IN, k=.8), Paint(fr, .85).fill(MIR(prism([(q[0] * .9 + 1.1, q[1] * .88) for q in o], 12, c, r)), '#2a3a78'), 'head', .75, 1.2), P_('gogl', G, lp, 'head', .75, .8, 1.3), P_('gogs', SUB(tor((0, -1, z - 1.5), 36.2, 1.5, (-4, 0, 0), .94, 3.0), box((0, 34, z), (23, 14, 14), 2)), Paint(strap_, .3).line(slab(2, z - 1.6, z - 1.4), .8, '#4a4a5a'), 'head', .9, .7)]


def fox_tail(tip='#fff8ee', og='#ff7f14'):
    pts = [(0, -12, 60), (2, -28, 53), (5, -48, 57), (7, -65, 76), (5, -66, 100), (1, -54, 116)]; q = bez(pts, 30)
    def tp(P): d = np.linalg.norm(P[:, None] - q[None], axis=2).argmin(1) / (len(q) - 1); return -(d - .60 + .055 * np.sin(np.arctan2(P[:, 0] - 5, P[:, 1] + 60) * 7)) * 100
    return [P_('tail', curve(pts, [5.5, 12.5, 17.5, 17.5, 12, .8], 26), Paint(og, .2).fur(.10, 3).fill(Node(tp, [-INF] * 3, [INF] * 3), tip, w=.8), 'tail', 1.2, 1.7)]


def fox(c=0):
    og = '#ff7f14'; b = Body(og, .94); L = fox_head(c != 6, c == 0) + fox_tail(); A_ = arms(b, og, (6.8, 6.0, 5.8)); lg = legs(og, (8.4, 7.4, 7.0)); Hn = hands('#23232c', 1.0, .3, og)
    if c == 0:
        d = '#1f5fd8'; L += fox_goggles() + [P_('torso', b.T, Paint(WH, .1).fur(.03, 5), 'hips'), top(b, d, 2.0, (68, 100), (12, 13), frontgap(5, .05), Paint(d, .15).fur(.09, 3).line(frontgap(5, .05), 1.4, '#123a90').line(slab(2, 71, 71.2), .6, '#8ab0ff', k=.8).line(slab(2, 91, 91.2), .5, '#123a90').line(MIR(box((11, 20, 82), (4.4, 9, 4.4), .8)), .7, '#123a90').decal(emblem('star', 21, '#ffc21a', '#c87a00', .8), (0, -16, 84), (27, 27), d=(0, -1, 0))), short_sleeves(d, '#4a8af0', 16, (10.2, 9.8)), A_, cuffs(WH, UA + FA - 8, UA + FA - 1, 7.4, .5, .2), Hn, shorts(b, d, 41, '#4a8af0', None, Paint(d, .15).fur(.09, 3)), lg, socks(WH, None, (21, 32), 9.0)]
        L[-8 + 0].name; 
        for q in L:
            if q.name == 'sleeves': q.paint.decal(emblem('star', 10, '#ffc21a', '#c87a00', .6), tuple(np.array(A(5, 9))), (13, 13), d=(.9, 0, .3), mirror=True, depth=8)
        L += belt(b, 66, '#2a2430', 2.4, SILV, bw=4.6, bh=3.8, out=1.0) + scarf('#1fae32', True, 100.5, 13.5, 5.2, ('star', '#ffd84a'), front=True) + shoes('#1e1e28', WH, None, 'star', '#8aff2a', '#58d81a', '#ffe02a', None, edge='#8aff2a', tongue='#2a2a36', high=26)
    elif c == 1: L += captain_hat('#2a1a1e', GOLD, None, 'skull', WH, '#e0222a') + [P_('torso', b.T, Paint('#f4e8d0', .1), 'hips'), top(b, '#a81a22', 2.4, (62, 101), (11, 12), frontgap(6, .05), Paint('#a81a22', .2).fur(.05, 5).line(frontgap(6, .05), 3.2, GOLD, .8)), coat_skirt(b, '#a81a22', GOLD, 40, 72, .55, .017, back=6), sleeves('#a81a22'), cuffs('#2a1a1e', line=GOLD), hands('#23232c', 1.0, .3), pants(b, '#5a1218'), epaulettes()] + belt(b, 67, '#3a2412', 3.0, GOLD, out=.6) + boots('#23181a', '#15100e', GOLD, 32, GOLD, None, None, 2.4, GOLD)
    elif c == 2: L += brim_hat('#7a4a22', '#3a2010', gem='#38c8ff', curl=.017) + [P_('torso', b.T, Paint('#e8c890', .1).fur(.05, 5), 'hips'), top(b, '#8a5426', 2.2, (62, 100), (14, 13), frontgap(6, .06), Paint('#8a5426', .15).fur(.12, 4).line(frontgap(6, .06), 1.6, '#e8c890').decal(emblem('star', 19, GOLD, '#8a5a00', .8), (0, -16, 84), (25, 25), d=(0, -1, 0))), sleeves('#e8c890', (9.0, 8.4, 8.4)), cuffs('#6a3e1a', line=GOLD), hands('#5a3416', 1.0, .2, og), pants(b, '#3a5a98')] + belt(b, 66, '#4a2a12', 3.0, GOLD, 'star', '#ffffff', 6, 5, out=1.4) + scarf('#d8302a', True, 100, 13.5, 4.8, front=True) + boots('#6a3e1a', '#3a2010', '#c88a3a', 34, None, ('star', GOLD), None, 2.2)
    elif c == 3:
        p = Paint('#e0262e', .85).fill(slab(0, -6, 6), WH, .85).line(MIR(slab(0, 7.4, 7.6)), .8, WH); L += shell_helmet('#e0262e', (35, 31), 137, 4.2, None, p, 132) + goggles('#2a2a36', '#38b8ff', BK, 168, 30, 24, s=.95) + [top(b, '#e0262e', 2.2, (58, 103), (8, 6), None, Paint('#e0262e', .4).fill(slab(2, 80, 88), WH).decal(emblem('bolt', 15, '#ffd23a', BK, .7), (0, -16, 84), (19.5, 19.5), d=(0, -1, 0)).line(slab(0, -.2, .2), 1, '#2a2a36')), sleeves('#e0262e', paint=Paint('#e0262e', .4).fill(MIR(XF(slab(2, -18, -11), (0, 0, 0), SH, ARMROT)), WH)), cuffs(BK, UA + FA - 7, UA + FA, 9.2, .6), hands(WH, 1.02, .4), pants(b, '#e0262e', paint=Paint('#e0262e', .4).fill(slab(1, -2.8, 2.8), WH))] + belt(b, 66, BK, 2.6, SILV, out=1.6) + boots(WH, '#2a2a36', '#e0262e', 30, None, ('bolt', '#e0262e'), None, 1.4)
    elif c == 4: L += winter_hat('#2f7ae8', flaps=False, zf=174, zb=150) + parka(b, '#2f7ae8', WH, em=('snow', WH), belt_='#7a4a22', glove='#1c4a9a', bootc='#7a4a22')
    elif c == 5: L += crown(GOLD, '#38c8ff', 170, 24, 7, 14, 7, front=4) + royal(b, '#f0b01a', '#fff6e0', '#fff0b8', '#ff2a3a', WH, '#c8860a', '#c81e2a', ('crown', GOLD))
    else:
        s_, pu, cy = '#e6eaf8', '#8a3aff', '#38e8d8'; p = Paint(s_, .8).fill(slab(0, -3, 3), pu).line(MIR(ell((0, -4, 170), (24, 60, 26))), 1.2, cy, GLOW); L += shell_helmet(s_, (35, 31), 137, 4.4, None, p, 118) + visor('#c84aff', '#3a2a6a', 156, 8) + ear_discs(s_, cy, 146, 39, 9) + [P_('hears', MIR(spike((22, -3, 172), (36, -8, 206), 12, (4, 0, 2), ((.25, 1, 0), .48))), Paint(s_, .8).fill(INT(MIR(spike((23, 5, 175), (35, 0, 199), 7.4, (4, 0, 2), ((.25, 1, 0), .9))), half((0, -1, 0), 2)), pu, GLOW), 'ear', .95, .9)]
        L += [top(b, s_, 2.4, (58, 103), (8, 6), None, Paint(s_, .6).fill(MIR(ell((21, 0, 80), (8, 40, 16))), '#3a2a6a').line(ell((0, 0, 84), (10, 60, 9)), 1.8, cy, GLOW)), sleeves('#3a2a6a', paint=Paint('#3a2a6a', .5).fill(MIR(XF(slab(2, -17, -8), (0, 0, 0), SH, ARMROT)), s_)), cuffs(s_, UA + 3, UA + FA - 1, 9.0, .8, .7, cy), hands('#3a2a6a', 1.02, .5), pants(b, '#3a2a6a', paint=Paint('#3a2a6a', .5).line(slab(2, 44, 44.2), 1.4, cy, GLOW)), kneepads(s_, cy)] + belt(b, 66, pu, 2.4, s_, out=1.4) + shoes(s_, '#3a2a6a', None, 'bolt', pu, pu, None, glow=cy, high=30)
    return L, ((0, 0, 142), 40, 38, 2.0)


ALL = dict(fox=fox, bombo=bombo, ziko=ziko, robo=robo, lulu=lulu, dino=dino, bibo=bibo, batboot=batboot, kung=kung, sosu=sosu, zain=zain, arthur=arthur)
