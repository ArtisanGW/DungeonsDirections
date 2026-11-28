local _, addon = ...

-- Proof of concept, off until /fdrc world: the step's line drawn on the screen as if it lay on the
-- floor. Inside dungeons the game hides where you stand, so the line starts at your feet at the
-- step's start (entering, a kill, another step, /fdrc reset) and follows you by reckoning: the way
-- you face (when the game tells it) and your speed. The camera is taken to be right behind you,
-- looking down "pitch" degrees from GetCameraZoom() yards, with the cameraFov CVar across the screen;
-- the floor is taken as flat. So it goes wrong when you turn the camera on its own, walk backwards or
-- sideways, or the floor goes up or down. With no facing from the game the line stays as drawn.

local WorldLine = {}
addon.WorldLine = WorldLine

local PIECE_YARDS = 2    -- the line is drawn in pieces this long, so that it bends with the view
local DRAW_YARDS = 80    -- how far from you the line is drawn
local FOCUS_HEIGHT = 1.8 -- the camera looks at this height above your feet
local NEAR_YARDS = 0.5   -- pieces closer to the camera than this are left out
local THICKNESS = 4
local CHECK_SECONDS = 0.25 -- how often the step is looked at again
local DEFAULT_PITCH, DEFAULT_FOV, DEFAULT_ZOOM = 20, 90, 15

local frame
local lines = {}
local shape, stepID
local position = { x = 0, y = 0 } -- where you stand, in the shape's yards (x right, y ahead)
local sinceCheck = 0

local function plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

local function settings()
	addon.settings.world = addon.settings.world or {}
	return addon.settings.world
end

-- The way you face, in the shape's yards (one yard long); nil when the game doesn't tell.
local function facingInShape()
	local facing = plain(GetPlayerFacing())
	if type(facing) ~= "number" or not shape then return nil end
	local east, north = -math.sin(facing), math.cos(facing)
	local headingEast, headingNorth = shape.heading.east, shape.heading.north
	return east * headingNorth - north * headingEast, east * headingEast + north * headingNorth
end

-- A floor point (x right, y ahead, in yards) on the screen, seen by a camera behind someone standing
-- at camera.x, camera.y and facing camera.forwardX, camera.forwardY. Returns screen x, y from the
-- middle and the depth, or nil behind the camera.
function WorldLine.Project(pointX, pointY, camera)
	local forwardX, forwardY = camera.forwardX, camera.forwardY
	local cosine, sine = math.cos(camera.pitch), math.sin(camera.pitch)
	local eyeX = camera.x - forwardX * camera.zoom * cosine
	local eyeY = camera.y - forwardY * camera.zoom * cosine
	local eyeHeight = FOCUS_HEIGHT + camera.zoom * sine
	local towardX, towardY, towardHeight = pointX - eyeX, pointY - eyeY, -eyeHeight
	local depth = (towardX * forwardX + towardY * forwardY) * cosine - towardHeight * sine
	if depth < NEAR_YARDS then return nil end
	local across = towardX * forwardY - towardY * forwardX
	local up = (towardX * forwardX + towardY * forwardY) * sine + towardHeight * cosine
	return across / depth * camera.scale, up / depth * camera.scale, depth
end

local function line(used)
	local made = lines[used]
	if not made then
		made = frame:CreateLine(nil, "ARTWORK")
		made:SetThickness(THICKNESS)
		lines[used] = made
	end
	made:Show()
	return made
end

local function draw()
	local forwardX, forwardY = facingInShape()
	if not forwardX then forwardX, forwardY = 0, 1 end
	local options = settings()
	local width = frame:GetWidth()
	local fov = math.rad(options.fov or tonumber(GetCVar("cameraFov")) or DEFAULT_FOV)
	local zoom = plain(GetCameraZoom and GetCameraZoom())
	local camera = {
		x = position.x, y = position.y, forwardX = forwardX, forwardY = forwardY,
		pitch = math.rad(options.pitch or DEFAULT_PITCH),
		zoom = type(zoom) == "number" and zoom or DEFAULT_ZOOM,
		scale = (width / 2) / math.tan(fov / 2),
	}
	local color = addon.Guide.RouteMap().Theme().accent or { 1, 0.82, 0 }
	local used = 0
	for _, run in ipairs(shape.runs) do
		for i = 2, #run do
			local from, to = run[i - 1], run[i]
			local segmentX, segmentY = to.x - from.x, to.y - from.y
			local length = math.sqrt(segmentX * segmentX + segmentY * segmentY)
			local pieces = math.max(1, math.ceil(length / PIECE_YARDS))
			for piece = 1, pieces do
				local startX = from.x + segmentX * (piece - 1) / pieces
				local startY = from.y + segmentY * (piece - 1) / pieces
				local endX, endY = from.x + segmentX * piece / pieces, from.y + segmentY * piece / pieces
				local awayX, awayY = startX - position.x, startY - position.y
				local away = math.sqrt(awayX * awayX + awayY * awayY)
				if away <= DRAW_YARDS then
					local screenStartX, screenStartY = WorldLine.Project(startX, startY, camera)
					local screenEndX, screenEndY = WorldLine.Project(endX, endY, camera)
					if screenStartX and screenEndX then
						used = used + 1
						local drawn = line(used)
						drawn:SetColorTexture(color[1], color[2], color[3], 1 - away / DRAW_YARDS)
						drawn:SetStartPoint("CENTER", frame, screenStartX, screenStartY)
						drawn:SetEndPoint("CENTER", frame, screenEndX, screenEndY)
					end
				end
			end
		end
	end
	for i = used + 1, #lines do lines[i]:Hide() end
end

-- The step shown; a new one starts the line at your feet again.
local function checkStep(force)
	local step = addon.Guide.Describe()
	local id = step and (step.dungeon .. ":" .. step.step)
	if force or id ~= stepID then
		stepID, shape = id, step and step.shape
		position.x, position.y = 0, 0
	end
end

local function onUpdate(_, elapsed)
	sinceCheck = sinceCheck + elapsed
	if sinceCheck >= CHECK_SECONDS then
		sinceCheck = 0
		checkStep(false)
	end
	if not shape then
		for _, made in ipairs(lines) do made:Hide() end
		return
	end
	local forwardX, forwardY = facingInShape()
	local speed = plain(GetUnitSpeed("player"))
	if forwardX and type(speed) == "number" and speed > 0 then
		position.x, position.y = position.x + forwardX * speed * elapsed, position.y + forwardY * speed * elapsed
	end
	draw()
end

-- On or off; true when it is on now.
function WorldLine.Toggle()
	if not frame then
		frame = CreateFrame("Frame", nil, UIParent)
		frame:SetAllPoints(UIParent)
		frame:SetFrameStrata("BACKGROUND")
		frame:Hide()
		frame:SetScript("OnUpdate", onUpdate)
	end
	if frame:IsShown() then
		frame:Hide()
		return false
	end
	checkStep(true)
	frame:Show()
	return true
end

-- Starts the line at your feet again, for when you stand at the step's start.
function WorldLine.Reset()
	if frame and frame:IsShown() then checkStep(true) end
end

-- /fdrc world pitch 25, /fdrc world fov 80: the camera as the drawing takes it; no number: default.
function WorldLine.Set(name, value)
	settings()[name] = tonumber(value)
end

-- What the drawing knows, for the chat: facing from the game, speed, camera.
function WorldLine.Status()
	local options = settings()
	local zoom = plain(GetCameraZoom and GetCameraZoom())
	return ("facing %s, zoom %s, pitch %d, fov %s, %d yd right %d yd ahead"):format(
		facingInShape() and "known" or "unknown", type(zoom) == "number" and ("%.1f"):format(zoom) or "unknown",
		options.pitch or DEFAULT_PITCH, tostring(options.fov or GetCVar("cameraFov") or DEFAULT_FOV),
		position.x, position.y)
end
