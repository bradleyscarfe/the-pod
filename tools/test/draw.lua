-- Writes what the stand-in for the game shows to a page. Used by preview.py, which says how.
local here = debug.getinfo(1, "S").source:match("^@(.*)draw%.lua$")
local folder, scenario = arg[1], arg[2]
local game = dofile(here .. "game.lua")
game.letters = dofile(folder .. "/letters.lua")
local shown = dofile(scenario)(game, unpack(arg, 3)) -- the frame to draw alone, or nothing for the whole screen
local MARGIN = 24

local Z = { BACKGROUND = 0, BORDER = 20, ARTWORK = 40, OVERLAY = 60, HIGHLIGHT = 80 }
local STRATA = { BACKGROUND = 0, LOW = 1, MEDIUM = 2, HIGH = 3, DIALOG = 4, FULLSCREEN = 5, FULLSCREEN_DIALOG = 6, TOOLTIP = 7 }
local html, pictures, count = {}, {}, 0
local function rgba(c, alpha) return ("rgba(%d,%d,%d,%.3f)"):format(c[1] * 255, c[2] * 255, c[3] * 255, (c[4] or 1) * (alpha or 1)) end
local function picture(path)
	local file = game.file(path) .. ".tga"
	if not pictures[file] then
		count = count + 1
		pictures[file] = count .. ".png"
	end
	return pictures[file]
end
local function escape(words)
	return (words:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub("|c%x%x(%x%x%x%x%x%x)", '<span style="color:#%1">'):gsub("|r", "</span>"))
end

local left, bottom, wide, high = 0, 0, game.width, game.height
if shown then
	left, bottom, wide, high = game.rect(shown)
	left, bottom, wide, high = left - MARGIN, bottom - MARGIN, wide + 2 * MARGIN, high + 2 * MARGIN
end

for n, o in ipairs(game.made) do
	local s = o._
	local region = s.kind == "Texture" or s.kind == "FontString"
	if (region or s.kind == "Minimap" or s.kind == "EditBox") and o:IsVisible() and s.layer ~= "HIGHLIGHT" then
		local alpha, strata, clip, p = 1, nil, nil, o
		while p do
			alpha = alpha * (p._.alpha or 1)
			strata, clip = strata or p._.strata, clip or p._.clips and p or nil
			p = p._.parent
		end
		local x, y, w, h = game.rect(o)
		if alpha > 0 and w > 0 and h > 0 then
			local level = region and s.parent:GetFrameLevel() or o:GetFrameLevel()
			local z = (STRATA[strata or "MEDIUM"] or 2) * 100000 + level * 200 + (region and (Z[s.layer] or 40) + (s.sub or 0) + 10 or 50) + (s.kind == "FontString" and 5 or 0)
			local style = ("position:absolute;z-index:%d;left:%.2fpx;top:%.2fpx;width:%.2fpx;height:%.2fpx;opacity:%.3f;"):format(z, x - left, bottom + high - y - h, w, h, alpha)
			if clip then
				local cx, cy, cw, ch = game.rect(clip)
				style = style .. ("clip-path:inset(%.2fpx %.2fpx %.2fpx %.2fpx);"):format(math.max(0, y + h - cy - ch), math.max(0, x + w - cx - cw), math.max(0, cy - y), math.max(0, cx - x))
			end
			local tint = s.tint or { 1, 1, 1, 1 }
			if s.kind == "Minimap" then
				html[#html + 1] = ('<div style="%sbackground:#6b5a3c;border-radius:%s"></div>'):format(style, tostring(s.mask):find("Round") and "50%" or "0")
			elseif s.kind == "FontString" or s.kind == "EditBox" then
				if s.words and s.words ~= "" then
					local size, lines = (s.size or 12) * game.scaleOf(o), s.kind == "EditBox" and { s.words } or o:Lines()
					for i, line in ipairs(lines) do
						lines[i] = escape(line)
					end
					local tall = s.kind == "FontString" and o:GetStringHeight() * game.scaleOf(o) or h
					if h > tall + 0.5 then -- a box taller than its words: they are in its middle, or at its top
						style = style .. ("transform:translateY(%.2fpx);"):format(s.upright == "TOP" and 0 or (h - tall) / 2)
						h = tall
					end
					html[#html + 1] = ('<div style="%s%swhite-space:nowrap;margin:-3px 0;padding:3px 0;font:%.1fpx/%.1fpx \'%s\';color:%s;text-align:%s;%s">%s</div>'):format(style, s.w and s.w > 0 and "overflow:hidden;text-overflow:ellipsis;" or "", size, h / #lines, s.file or "Roboto-Regular.ttf",
						rgba(tint), (s.justify or s.kind == "EditBox" and "LEFT" or "CENTER"):lower(), s.flags == "OUTLINE" and "text-shadow:0 0 2px #000,0 0 2px #000,0 0 1px #000" or "", table.concat(lines, "<br>"))
				end
			elseif s.picture then
				local path = tostring(s.picture)
				local name = path:match("[^\\]+$")
				if path:find("WHITE8X8") or path:find("AddOns") and name == "White" then
					html[#html + 1] = ('<div style="%sbackground:%s"></div>'):format(style, rgba(tint))
				elseif path:find("AddOns") then
					local file, c = picture(path), s.coord
					if s.slice then
						html[#html + 1] = ('<div style="%sbackground:%s;-webkit-mask-box-image:url(%s) %d fill / %.2fpx stretch"></div>'):format(style, rgba(tint), file, s.slice, s.slice * game.scaleOf(o))
					elseif name == "Dash" then
						html[#html + 1] = ('<div style="%sbackground:%s;-webkit-mask:repeating-linear-gradient(%s,#000 0 4px,transparent 4px 8px)"></div>'):format(style, rgba(tint), w > h and "90deg" or "0deg")
					else
						c = c and #c == 4 and c or { 0, 1, 0, 1 }
						local flip = ("transform:scale(%d,%d);"):format(c[1] > c[2] and -1 or 1, c[3] > c[4] and -1 or 1)
						c = { math.min(c[1], c[2]), math.max(c[1], c[2]), math.min(c[3], c[4]), math.max(c[3], c[4]) }
						local across, down = w / (c[2] - c[1]), h / (c[4] - c[3])
						local where = ("url(%s) %.2fpx %.2fpx / %.2fpx %.2fpx no-repeat"):format(file, -c[1] * across, -c[3] * down, across, down)
						local plain = tint[1] == 1 and tint[2] == 1 and tint[3] == 1 -- a picture in its own colours
						-- cut off outside the turn, so a flipped corner is cut where it shows
						html[#html + 1] = ('<div style="%s"><div style="width:100%%;height:100%%;%s%s"></div></div>'):format(style, flip,
							plain and "background:" .. where or ("background:%s;-webkit-mask:%s"):format(rgba(tint), where))
					end
				elseif s.cell then
					html[#html + 1] = ('<div style="%sbackground:#ddd;clip-path:polygon(50%% 0,100%% 50%%,50%% 100%%,0 50%%)"></div>'):format(style)
				else -- a picture of the game's
					local round = s.masked and tostring(s.masked._.picture):find("Round") and "border-radius:50%" or ""
					html[#html + 1] = ('<div style="%sbackground:linear-gradient(135deg,hsl(%d 35%% 45%%),hsl(%d 40%% 22%%));%s"></div>'):format(style, n * 47 % 360, n * 47 % 360, round)
				end
			end
		end
	end
end
local faces = ""
for file in pairs(game.letters) do
	faces = faces .. ("@font-face{font-family:'%s';src:url(%s)}"):format(file, file)
end
local page = io.open(folder .. "/page.html", "w")
page:write("<meta charset=utf-8><style>" .. faces .. "body{margin:0;overflow:hidden;background:url(back.jpg) 0 0/cover,linear-gradient(#7a5a48,#8a6a44 55%,#5a4028)}</style>" .. table.concat(html, "\n"))
page:close()
local list = io.open(folder .. "/pictures.txt", "w")
for file, name in pairs(pictures) do
	list:write(name, "\t", file, "\n")
end
list:write("size\t", math.ceil(wide), " ", math.ceil(high), "\n")
list:close()
