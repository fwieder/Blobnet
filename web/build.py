# Turns blobnet.html (the same file as the Claude artifact) into an installable web app in build/pages.
#   python3 web/build.py          then: python3 -m http.server -d build/pages
import re, shutil
from pathlib import Path
root = Path(__file__).resolve().parent.parent
web, out = root/"web", root/"build"/"pages"
version = re.search(r'^config/version="(.+)"$', (root/"project.godot").read_text(), re.M)[1]

def once(text, old, new):
    assert text.count(old) == 1, f"Expected exactly once in blobnet.html, found {text.count(old)}: {old}"
    return text.replace(old, new)

game = (web/"blobnet.html").read_text()
game, n = re.subn(r'<title>.*?</title>\n|<meta name="claude:[^>]*>\n|<link href="https://fonts\.[^>]*>\n', "", game)
assert n == 4, f"The head of blobnet.html has changed ({n})"
# Collecting game data only works inside Claude, so it is off here
game = once(game, "datenAn=true,ablage", "datenAn=false,ablage")
game = once(game, "datenAn=localStorage.getItem('blobnetz-daten-aus')!=='1';", "")
assert "https://fonts" not in game

page = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<title>Blobnet</title>
<meta name="description" content="Connect, supply, grow: a network building game.">
<meta name="theme-color" content="#0e131a">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="Blobnet">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<link rel="manifest" href="manifest.webmanifest">
<link rel="apple-touch-icon" href="icon-180.png">
<link rel="icon" href="icon-192.png">
{(web/"app.html").read_text()}</head>
<body>
{game}
<script>
{(web/"app.js").read_text().replace("VERSION", version)}</script>
</body>
</html>
"""
shutil.rmtree(out, ignore_errors=True); out.mkdir(parents=True)
(out/"index.html").write_text(page)
(out/"sw.js").write_text((web/"sw.js").read_text().replace("VERSION", version))
for f in ("manifest.webmanifest", "icon-180.png", "icon-192.png", "icon-512.png"): shutil.copy(web/f, out)
for w in (600, 800): shutil.copy(root/"schrift"/f"nunito-latin-{w}-normal.woff2", out/f"nunito-{w}.woff2")
shutil.copy(root/"schrift"/"LICENSE.txt", out/"LICENSE_Nunito.txt")
print("Web app", version, "in", out)
