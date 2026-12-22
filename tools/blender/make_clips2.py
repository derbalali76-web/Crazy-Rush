"""دورات حركة جديدة (جري/انعطاف/اندفاع/وقوف/هبوط): تأرجح أذرع واضح بعكس الأرجل. ترتيب الدوران Godot (Y*X*Z)."""
import json, math, os
H = os.path.dirname(os.path.abspath(__file__)); N = 24
def cyc(length, amp, lean, leg, roll=0.0, yaw=0.0, abd=.42, hipy=.665):
    fr = []
    for i in range(N + 1):
        u = i / N; s = math.sin(math.tau * u); k = lambda ph: -(.22 + 1.40 * max(0, math.cos(math.tau * (u + ph) - .4)) ** 1.25)
        fr.append([hipy + .06 * abs(s) ** .8, -lean, .27 * s + yaw, .06 * s + roll, lean * .8, -.21 * s - yaw * .4, -roll * .5,
                   -.10 - amp * s, 0, -abd, 1.38 - .32 * s, 0, 0, -.10 + amp * s, 0, abd, 1.38 + .32 * s, 0, 0,
                   .14 + leg * s, 0, 0, k(0), 0, 0, .14 - leg * s, 0, 0, k(.5), 0, 0])
    return dict(frames=fr, length=length, loop=True, godot=True)
C = {"run": cyc(.46, 1.12, .24, .95), "turn_l": cyc(.46, 1.05, .24, .92, .36, .38), "turn_r": cyc(.46, 1.05, .24, .92, -.36, -.38), "dash": cyc(.36, 1.35, .46, 1.10, abd=.5, hipy=.64)}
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
