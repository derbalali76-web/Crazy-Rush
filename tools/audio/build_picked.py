"""أصوات اللعبة كما اختارها علي بأذنه (27 ديسمبر 2026): تُقصّ وتُوازن فقط، بلا تغيير نبرة ولا مزج.
التشغيل: SND_SRC=/مجلد/المصادر python3 tools/audio/build_picked.py   (المصادر والتراخيص في assets/audio/LICENSES.md)"""
import numpy as np, os, subprocess
SR = 32000; S = os.environ.get("SND_SRC", "/home/claude/snd") + "/"; OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/audio/")
KI = "cc0/kenney_interfacesounds/Audio/%s.ogg"; SW = "cc0/Micro Pack - Organic Wooshes/Swish %d.wav"; WM = "cc0/warfork-cc0/sounds/players/male/%s.ogg"; ES = "esc/audio/%s.wav"
PICK = {"s_coin": KI % "confirmation_002", "s_punch": "pp/mx_punch.mp3", "s_hit": "pp/mx_boing.mp3", "s_jump": SW % 4, "s_fall": "pp/whistle_drop.mp3", "s_boost": SW % 3, "s_gift": KI % "confirmation_001", "s_click": KI % "click_002", "s_cheer": ES % "5-221568-A-22",
 "voice/ow1": "pp/boss_ow.mp3", "voice/ow2": WM % "pain50", "voice/ow3": WM % "pain100", "voice/win": "cc0/warfork-cc0/sounds/vsay/yeehaa.ogg",
 "voice/laugh1": ES % "4-164243-A-26", "voice/laugh2": ES % "3-118487-A-26", "voice/laugh3": ES % "1-72695-A-26", "voice/laugh4": ES % "5-259514-A-26", "voice/laugh5": ES % "3-119459-A-26", "voice/laugh6": ES % "1-33658-A-26"}
MUSIC = {"quest": "Princess Quest (No Boing)", "go": "Go (No Vocal)"}
def main():
    os.makedirs(OUT + "voice", exist_ok=True)
    for n, p in PICK.items():
        x = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", S + p, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout, np.float32).copy()
        h = 160; e = np.array([np.abs(x[i:i + h]).max() for i in range(0, max(1, len(x) - h), h)]); k = np.where(e > e.max() * .015)[0]; x = x[k[0] * h:(k[-1] + 2) * h][:int(SR * 2.6)]
        f = min(len(x) // 4, 3200); x[-f:] *= np.linspace(1, 0, f); w = min(len(x), 6400)
        r = max(np.sqrt(np.mean(x[i:i + w] ** 2)) for i in range(0, max(1, len(x) - w + 1), 800)); x *= min(.18 / r, .95 / np.abs(x).max())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", "4", OUT + n + ".ogg"], input=x.astype(np.float32).tobytes(), check=True)
    for n, p in MUSIC.items():      # جودة 2 (نحو 80 كيلوبت): الأصل 320 يزيد حجم اللعبة 4 ميغابايت بلا فرق على الهاتف
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", S + "mus/c/Audio/three-red-hearts-prepare-to-dev-download/Three Red Hearts - %s.ogg" % p, "-vn", "-map_metadata", "-1", "-ar", "44100", "-c:a", "libvorbis", "-q:a", "2", OUT + n + ".ogg"], check=True)
main()
