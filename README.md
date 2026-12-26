# The Pod

What my addons for **World of Warcraft: Forever** share: the look, the windows, the libraries and one options menu. [The Interface Pod](https://github.com/bradleyscarfe/the-interface-pod), [The Quest Pod](https://github.com/bradleyscarfe/the-quest-pod) and [The Item Pod](https://github.com/bradleyscarfe/the-item-pod) need it. On its own it does nothing but show its options.

> **Made with AI, for fun.** This addon, including its code, artwork and this page, was made with AI.

## Install

1. Download this repository with **Code > Download ZIP** and unzip it.
2. Rename the folder to exactly `ThePod`.
3. Move it to `World of Warcraft\_forever_\Interface\AddOns\`, beside the addons that need it.
4. Restart the game. A `/reload` doesn't find new files.

Without it, or with it switched off in the AddOns list, the game doesn't load the addons that need it.

## Options

`/pod` opens the options of every addon in one window. Under **General** you choose dark or light colours and turn the animations off, for all of them at once. Each addon's own command (`/hud`, `/quest options`, `/item`) goes to its own part.

Each addon still saves its own settings. The Pod saves only the colours and the animations, and takes over what you had chosen in an addon before.

## Joining, for an addon

In the `.toc`:

```
## Group: ThePod
## Dependencies: ThePod
```

The game then loads The Pod first, and lists the addon under it in the AddOns list.

In its first file:

```lua
local FOLDER, MyAddon = ...

ThePod.RegisterAddon(FOLDER, MyAddon, {
	order = 40, -- where in the options menu
	onLoad = function() -- its saved variables are there
		MyAddonDB = ThePod.FillDefaults(MyAddonDB or {}, { repair = true })
	end,
})

MyAddon.AddPage({ key = "general", title = "General", icon = "general", settings = {
	{ type = "toggle", label = "Auto repair", note = "At every vendor that can.", store = function() return MyAddonDB end, key = "repair" },
} })
MyAddon.OnLogin(function() end)
MyAddon.OpenOptions()
```

- `Core/Addons.lua` says at its top what an addon gets when it joins: events, messages, start-up, parts, and waiting for the end of a fight.
- `Options/Pages.lua` says what a page can be and lists every type of setting: switches, choices, sliders, fields for text, numbers and money, buttons, headings, lists of items, named texts and an editor for groups. A page can also be drawn by the addon itself.
- `tools/test/Example` is a whole addon that uses each of them.

## What is in it

| Folder | |
| --- | --- |
| `Core` | Events, joining, the shared settings, the colours and gaps (`Config.lua`), animations |
| `Lib` | Classes, item and money helpers, queues for slow work, bags |
| `Widgets` | The fonts and sizes (`Widget.lua`), windows, lists, tables, buttons, fields, menus, tooltips. Each file says at its top how it is used |
| `Options` | The options menu |
| `Media` | Fonts and pictures. The pictures are white and get their colour in the game |

Colours are read when something is made, so a change of theme needs a reload.

## Working on it

- `lua5.1 tools/test/run.lua` runs The Pod and the example addon in a small stand-in for the game and checks them. The other addons' tests use the same stand-in, and expect this repository in a folder `the-pod` beside theirs, or where the variable `THE_POD` says.
- `python3 tools/test/preview.py tools/test/options.lua out.png lines light` draws the options menu to look at without the game.
- `python3 tools/media/make_look.py` draws the icons, corners and circles in `Media`.

## Credits

Made by Brad with the help of AI. Text is set in [Roboto, Roboto Mono and Roboto Serif](Media/Fonts/Roboto-OFL.txt), used under the SIL Open Font License. Most icons are [Material Symbols](https://fonts.google.com/icons) by Google, used under the [Apache License 2.0](tools/media/icons/MaterialSymbols-LICENSE.txt).
