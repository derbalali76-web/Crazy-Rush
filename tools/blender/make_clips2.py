"""دورات حركة جديدة (جري/انعطاف/اندفاع/وقوف/هبوط): تأرجح أذرع واضح بعكس الأرجل. ترتيب الدوران Godot (Y*X*Z)."""
import json, math, os
H = os.path.dirname(os.path.abspath(__file__)); N = 24
L1, L2, REST, U = 36.7, 61.3, 98.0, .0068      # طول الفخذ والساق حتى النعل وارتفاع الورك (وحدات النحت) ومقياسها بالمتر
SLOW = 2.0                                     # المقطع مكتوب بنصف السرعة (عينات أكثر لحظة التلامس)؛ FoxyGLB.RUN_SLOW يعيدها
N = 48
def cr(pts, x):
    """Catmull-Rom غير منتظم مبسط بين نقاط (زمن، قيمة...)."""
    i = max(j for j in range(1, len(pts) - 2) if pts[j][0] <= x + 1e-9); p0, p1, p2, p3 = pts[i - 1:i + 3]; h = p2[0] - p1[0]; t = (x - p1[0]) / h; o = []
    for k in (1, 2):
        m1 = (p2[k] - p0[k]) / (p2[0] - p0[0]) * h; m2 = (p3[k] - p1[k]) / (p3[0] - p1[0]) * h
        o.append((2*t**3 - 3*t*t + 1) * p1[k] + (t**3 - 2*t*t + t) * m1 + (3*t*t - 2*t**3) * p2[k] + (t**3 - t*t) * m2)
    return o
def cyc(length, amp, lean, duty, roll=0.0, yaw=0.0, abd=.42, low=80.0, hop=8.0, front=50.0, back=58.0):
    """القدم ثابتة على الأرض أثناء التلامس (IK بعظمتين)، ثم طيران قصير. arms كما كانت."""
    mid = .335; hd = duty / 2
    def hip(u):
        f = ((u - mid) + .25) % .5 - .25
        if abs(f) < hd: return low + 2 * (f / hd) ** 2
        x = (abs(f) - hd) / (.25 - hd) * .5; return low + 2 + 4 * hop * x * (1 - x)
    v = (front + back) / duty * (1 - duty)      # سرعة القدم الأرضية بوحدة طور التأرجح
    sw = [(-.05, -back + .05 * v, -low - 2), (0, -back, -low - 2), (.16, -70, -56), (.36, -54, -38), (.56, 2, -46), (.76, 50, -54), (.91, front + 11, -68), (1, front, -low - 2), (1.05, front - .05 * v, -low - 2)]
    def leg(u):
        ph = (u - (mid - hd)) % 1.0
        x, y = (front - (front + back) * ph / duty, -hip(u)) if ph <= duty else cr(sw, (ph - duty) / (1 - duty))
        d = min(math.hypot(x, y), L1 + L2 - .4); kn = math.pi - math.acos((L1*L1 + L2*L2 - d*d) / (2*L1*L2)); q = math.acos((L1*L1 + d*d - L2*L2) / (2*L1*d))
        return math.atan2(x, -y) + q + lean, -kn
    fr = []
    for i in range(N + 1):
        u = i / N; s = math.sin(math.tau * u); l, kl = leg(u); r, kr = leg(u + .5)
        fr.append([.70 + (hip(u) + 11.0 - REST) * U / .98, -lean, .22 * s + yaw, .05 * s + roll, lean * .8, -.17 * s - yaw * .4, -roll * .5,
                   -.10 - amp * s, 0, -abd, 1.38 - .32 * s, 0, 0, -.10 + amp * s, 0, abd, 1.38 + .32 * s, 0, 0,
                   l, 0, 0, kl, 0, 0, r, 0, 0, kr, 0, 0])
    return dict(frames=fr, length=length * SLOW, loop=True, godot=True)
C = {"run": cyc(.43, 1.12, .24, 0.075), "turn_l": cyc(.43, 1.05, .24, 0.075, .36, .38), "turn_r": cyc(.43, 1.05, .24, 0.075, -.36, -.38), "dash": cyc(.36, 1.35, .44, 0.08, abd=.5, low=77.0, front=52, back=56)}
idle = []
for i in range(31):
    u = i / 30; b = math.sin(math.tau * 2 * u); sw = math.sin(math.tau * u)
    idle.append([.672 + .006 * b, -.05, .06 * sw, 0, .05, -.10 * sw, .03 * sw, .12 + .04 * b, 0, -.14 - .03 * b, .75 + .05 * b, 0, 0, .02 - .04 * b, 0, .14 + .03 * b, .85 - .05 * b, 0, 0, .10, 0, -.06, -.22, 0, 0, -.06, 0, .06, -.16, 0, 0])
C["idle"] = dict(frames=idle, length=4.0, loop=True, godot=True)
old = json.load(open(os.path.join(H, "foxy_clips.json")))
la = old["land"]
for f in la["frames"]: f[7:19] = [.15, 0, -.75, .7, 0, 0, .15, 0, .75, .7, 0, 0]
la["godot"] = True; C["land"] = la
json.dump(C, open(os.path.join(H, "clips2.json"), "w"))
