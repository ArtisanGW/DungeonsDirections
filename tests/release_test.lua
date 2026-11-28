-- The release: what the zip holds and what the game reads. From the repo root:
-- luajit tests/release_test.lua (run.sh runs it).
local function readFile(path) local file = assert(io.open(path, "rb")); local text = file:read("*a"); file:close(); return text end
local toc = readFile("DungeonDirections.toc"):gsub("\r", "")
assert(toc:match("## Version: @project%-version@"), "the version comes from the tag")
assert(toc:match("## IconTexture: Interface\\Icons\\INV_Misc_Map_01"), "its icon in the AddOns list: the game's map icon")
for file in toc:gmatch("\n([%w_/]+%.lua)") do readFile(file) end
local shippedArt = io.popen("find Code -type f ! -name '*.lua' ! -name 'LICENSE.txt'"):read("*a")
assert(shippedArt == "", "only the game's own art: no image files shipped\n" .. shippedArt)
assert(readFile("Code/Routes/LICENSE.txt"):find("Copyright (c) 2026 Checkov23", 1, true), "the copied routes keep their MIT licence")
local packaging = readFile(".pkgmeta")
assert(packaging:find("package-as: DungeonDirections\n", 1, true), "the zip's folder is the addon's name")
for _, ignored in ipairs({ "tests", "tools", "Data" }) do
    assert(packaging:find("\n  - " .. ignored .. "\n", 1, true), ignored .. " left out of the zip")
end
assert(packaging:find("manual%-changelog:"), "the hand-written changelog")
assert(readFile("CHANGELOG.md"):find("\n## %d+%.%d+%.%d+\n"), "a Major.Minor.Patch section")
assert(readFile("LICENSE"):find("GNU GENERAL PUBLIC LICENSE", 1, true), "GPL-3.0")
print("release_test: ok")
