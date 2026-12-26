"""Draws what an addon shows to a picture without the game, to look at. The game's own pictures are coloured squares.
Needs Pillow, lua5.1 and Playwright for node. Usage, from the root of any of the addons:
python3 <the-pod>/tools/test/preview.py <scenario.lua> <out.png> [words for the scenario ...]
A scenario returns function(game, ...), which loads the addons (game.lua) and opens what there is to see. It gives back the
frame to draw, or nothing for the whole screen. BACK=picture.jpg in front puts a picture behind it."""
import glob
import os
import shutil
import subprocess
import sys
import tempfile

from PIL import Image, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
scenario, out = sys.argv[1], os.path.abspath(sys.argv[2])
tmp = tempfile.mkdtemp()
fonts = {os.path.basename(path): path for path in glob.glob("Media/Fonts/*.ttf") + glob.glob(HERE + "/../../Media/Fonts/*.ttf")}
with open(tmp + "/letters.lua", "w", encoding="utf-8") as file:  # how wide each letter is at size 1, by font
    file.write("return {")
    for name, path in fonts.items():
        shutil.copy(path, tmp)
        font = ImageFont.truetype(path, 100)
        letters = [(f"\\{c}", chr(c)) for c in range(32, 127)] + [(c, c) for c in "…·×"]
        file.write(f'["{name}"]={{' + ",".join(f'["{key}"]={font.getlength(c) / 100:.3f}' for key, c in letters) + "},")
    file.write("}")
if os.getenv("BACK"):
    shutil.copy(os.getenv("BACK"), tmp + "/back.jpg")
subprocess.run(["lua5.1", HERE + "/draw.lua", tmp, scenario, *sys.argv[3:]], check=True)
for line in open(tmp + "/pictures.txt"):
    name, path = line.rstrip("\n").split("\t")
    if name == "size":
        width, height = path.split()
    else:
        Image.open(path).save(f"{tmp}/{name}")
script = f"""const {{ chromium }} = require('playwright');
(async () => {{ const browser = await chromium.launch({{ args: ['--allow-file-access-from-files'] }});
const page = await browser.newPage({{ viewport: {{ width: {width}, height: {height} }}, deviceScaleFactor: 1.5 }});
await page.goto('file://{tmp}/page.html'); await page.waitForTimeout(300); await page.screenshot({{ path: '{out}' }}); await browser.close(); }})();"""
subprocess.run(["node", "-e", script], check=True)
