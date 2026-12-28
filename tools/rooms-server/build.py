"""يضع PRIVACY.md داخل worker.js كصفحة. usage: python3 tools/rooms-server/build.py"""
import html, json, pathlib, re

here = pathlib.Path(__file__).parent
ar, en = (here / "../../PRIVACY.md").read_text().split("\n---\n")


def md(t):
    out, li = [], False
    for ln in t.strip().split("\n"):
        s = html.escape(ln.strip(), quote=False)
        s = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", s)
        s = re.sub(r"(https://[^\s)<]+)", r'<a href="\1">\1</a>', s)
        if s.startswith("- ") != li:
            li = not li
            out.append("<ul>" if li else "</ul>")
        if s.startswith("### "): out.append(f"<h2>{s[4:]}</h2>")
        elif s.startswith("# "): out.append(f"<h1>{s[2:]}</h1>")
        elif s.startswith("- "): out.append(f"<li>{s[2:]}</li>")
        elif s: out.append(f"<p>{s}</p>")
    return "".join(out) + ("</ul>" if li else "")


page = ('<!doctype html><html lang="ar"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Crazy Rush: Privacy</title>'
        '<style>body{margin:0;background:#f4f7ff;color:#14204a;font:17px/1.7 system-ui,sans-serif}article{max-width:760px;margin:auto;padding:24px 20px}h1{font-size:28px}h2{font-size:20px;margin-top:30px}a{color:#1f63d8;word-break:break-all}hr{border:0;border-top:1px solid #c5d0ee}</style>'
        f'<p style="text-align:center;margin:18px 0 0"><a href="#en">English</a></p><article dir="rtl">{md(ar)}</article><hr><article id="en" lang="en" dir="ltr">{md(en)}</article></html>')
w = here / "worker.js"
w.write_text(re.sub(r"const POLICY = .*", lambda m: "const POLICY = " + json.dumps(page, ensure_ascii=False) + ";      // filled by build.py", w.read_text()))
print(len(page))
