-- The release: what the zip holds and what the game reads. From the repo root:
-- luajit tests/release_test.lua (run.sh runs it).
local function readFile(path) local file = assert(io.open(path, "rb")); local text = file:read("*a"); file:close(); return text end
local toc = readFile("ForeverDungeonRoutesCompanion.toc"):gsub("\r", "")
assert(toc:match("## Version: @project%-version@"), "the version comes from the tag")
assert(toc:match("## IconTexture: Interface\\AddOns\\ForeverDungeonRoutesCompanion\\Media\\icon%-64%.png"), "its icon in the AddOns list")
assert(readFile("Media/icon-64.png"):sub(2, 4) == "PNG", "the icon is a PNG")
for file in toc:gmatch("\n([%w_]+%.lua)") do readFile(file) end
local packaging = readFile(".pkgmeta")
assert(packaging:find("package-as: ForeverDungeonRoutesCompanion\n", 1, true), "the zip's folder is the addon's name")
for _, ignored in ipairs({ "tests", "CURSEFORGE.md", "Media/screenshots", "Media/icon.svg", "Media/icon-400.png" }) do
    assert(packaging:find("\n  - " .. ignored .. "\n", 1, true), ignored .. " left out of the zip")
end
assert(packaging:find("manual%-changelog:"), "the hand-written changelog")
assert(readFile("CHANGELOG.md"):find("\n## %d+%.%d+%.%d+\n"), "a Major.Minor.Patch section")
assert(readFile("LICENSE"):find("GNU GENERAL PUBLIC LICENSE", 1, true), "GPL-3.0")
print("release_test: ok")
