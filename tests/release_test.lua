-- The release: what the zip holds and what the game reads. From the repo root:
-- luajit tests/release_test.lua (run.sh runs it).
local function readFile(path) local file = assert(io.open(path, "rb")); local text = file:read("*a"); file:close(); return text end
local toc = readFile("DungeonsDirections.toc"):gsub("\r", "")
assert(toc:match("## Version: @project%-version@"), "the version comes from the tag")
assert(toc:match("## IconTexture: Interface\\Icons\\INV_Misc_Map_01"), "its icon in the AddOns list: the game's map icon")
for file in toc:gmatch("\n([%w_/]+%.lua)") do readFile(file) end
local shippedArt = io.popen("find Code -type f ! -name '*.lua' ! -name 'LICENSE.txt' | sort"):read("*a")
assert(shippedArt == "Code/Media/CREDITS.md\nCode/Media/Hero.tga\n",
    "the game's own art, and only the hero's sheet with its credits shipped\n" .. shippedArt)
assert(readFile("Code/Media/CREDITS.md"):find("https://rvros.itch.io/animated-pixel-hero", 1, true), "the hero's author credited")
local heroSheet = readFile("Code/Media/Hero.tga")
assert(heroSheet:byte(3) == 2 and heroSheet:byte(17) == 32, "the hero's sheet: a 32-bit .tga, not compressed")
assert(heroSheet:byte(13) + heroSheet:byte(14) * 256 == 512 and heroSheet:byte(15) + heroSheet:byte(16) * 256 == 128,
    "the hero's sheet: 512 by 128, sides the game can read")
assert(readFile("Code/Routes/LICENSE.txt"):find("Copyright (c) 2026 Checkov23", 1, true), "the copied routes keep their MIT licence")
local packaging = readFile(".pkgmeta")
assert(packaging:find("package-as: DungeonsDirections\n", 1, true), "the zip's folder is the addon's name")
for _, ignored in ipairs({ "tests", "tools", "Data" }) do
    assert(packaging:find("\n  - " .. ignored .. "\n", 1, true), ignored .. " left out of the zip")
end
assert(packaging:find("manual%-changelog:"), "the hand-written changelog")
assert(readFile("CHANGELOG.md"):find("\n## %d+%.%d+%.%d+\n"), "a Major.Minor.Patch section")
assert(readFile("LICENSE"):find("GNU GENERAL PUBLIC LICENSE", 1, true), "GPL-3.0")
print("release_test: ok")
