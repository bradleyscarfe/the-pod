"""Writes tools/test/api.lua: the methods and events the game's own documentation lists, so that the test refuses any
other. Usage, from the repo's root: python3 tools/test/make_api.py <wow-ui-source>/Interface/AddOns
(github.com/Gethe/wow-ui-source, branch forever)."""
import pathlib
import re
import sys

DOCS = pathlib.Path(sys.argv[1]) / "Blizzard_APIDocumentationGenerated"
BASE = ["SimpleFrameScriptObjectAPI", "SimpleObjectAPI", "SimpleScriptRegionAPI", "SimpleScriptRegionResizingAPI", "SimpleAnimatableObjectAPI"]
REGION, FRAME = BASE + ["SimpleRegionAPI"], BASE + ["SimpleFrameAPI"]
KINDS = {
    "Frame": FRAME, "Button": FRAME + ["SimpleButtonAPI"], "EditBox": FRAME + ["SimpleEditBoxAPI"], "StatusBar": FRAME + ["SimpleStatusBarAPI"],
    "Cooldown": FRAME + ["FrameAPICooldown"], "Minimap": FRAME + ["MinimapFrameAPI"], "GameTooltip": FRAME + ["FrameAPITooltip"],
    "Texture": REGION + ["SimpleTextureBaseAPI", "SimpleTextureAPI"], "MaskTexture": REGION + ["SimpleTextureBaseAPI", "SimpleMaskTextureAPI"],
    "FontString": REGION + ["SimpleFontStringAPI"], "Font": ["SimpleFontAPI", "SimpleFrameScriptObjectAPI"],
    "AnimationGroup": ["SimpleAnimGroupAPI", "SimpleFrameScriptObjectAPI", "SimpleObjectAPI"], "Alpha": ["SimpleAnimAPI", "SimpleAnimAlphaAPI", "SimpleObjectAPI"],
}
groups = sorted({group for used in KINDS.values() for group in used})
out = ["-- Written by make_api.py from the game's own documentation.", "return {", "\tgroups = {"]
for group in groups:
    text = (DOCS / f"{group}Documentation.lua").read_text()
    out.append(f'\t\t{group} = "{" ".join(sorted(set(re.findall(r"Name = .(\w+).,\s+Type = .Function.", text))))}",')
out += ["\t},", "\tkinds = {"]
out += [f"\t\t{kind} = {{ {', '.join(chr(34) + group + chr(34) for group in used)} }}," for kind, used in KINDS.items()]
events = sorted({event for path in DOCS.glob("*.lua") for event in re.findall(r'LiteralName = "(\w+)"', path.read_text())})
out += ["\t},", f'\tevents = "{" ".join(events)}",', "}", ""]
(pathlib.Path(__file__).parent / "api.lua").write_text("\n".join(out))
