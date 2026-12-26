-- A scenario for preview.py: the options menu on a page of the example: lines, lists, rows, groups or own.
return function(game, key, theme)
	ThePodDB = { theme = theme }
	game.items = { [2447] = { "Peacebloom", 1 }, [765] = { "Silverleaf", 2 } }
	game.load("ThePod", game.folders.ThePod or debug.getinfo(1, "S").source:match("^@(.*)tools/test/options%.lua$"):gsub("/$", ""):gsub("^$", "."))
	local Example = game.load("Example", "tools/test/Example")
	game.login()
	Example.OpenOptions(key)
	game.tick(1)
	return ThePodOptions
end
