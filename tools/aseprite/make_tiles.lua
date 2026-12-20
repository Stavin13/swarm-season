-- SWARM SEASON tileset generator (Aseprite 1.3 Lua).
-- Run: aseprite -b --script-param root=D:/Projects/swarm-season --script tools/aseprite/make_tiles.lua
-- Output: assets/aseprite/tiles.aseprite (editable source, 16px grid)
--         assets/textures/tiles/tileset.png (atlas used by Godot)
-- Atlas layout (8 cols x 4 rows, 16x16 tiles):
--   row 0: ground 0-3, trace-h, trace-v, chip, vent
--   rows 1-2: lane, index = mask (N=1 E=2 S=4 W=8), col = mask % 8, row = 1 + mask // 8
--   row 3: build pad, spawn, base pad, server rack, cable, led panel, ground-bright, warning plate

local root = app.params["root"] or "."
local T = 16
local W, H = 8 * T, 4 * T
math.randomseed(1337)

local function hex(s, a)
  s = s:gsub("#", "")
  return app.pixelColor.rgba(tonumber(s:sub(1,2),16), tonumber(s:sub(3,4),16), tonumber(s:sub(5,6),16), a or 255)
end

local C = {
  bg0 = hex("#070b16"), bg1 = hex("#0a1020"), bg2 = hex("#0e1630"), speck = hex("#1a2850"),
  trace = hex("#12324a"), traceHi = hex("#1d5a70"), via = hex("#2aa0a8"),
  lane = hex("#1a1f2e"), lane2 = hex("#1e2436"), laneLine = hex("#262e44"), dash = hex("#3a4766"),
  curbOut = hex("#05070d"), curb = hex("#1f8fb0"), curbHi = hex("#56e3ff"), flow = hex("#2e5f86"),
  pad = hex("#151d30"), pad2 = hex("#1c2740"), padEdge = hex("#2ee6ff"), padDim = hex("#167a8c"),
  red = hex("#ff3060"), redD = hex("#7a1030"), redDD = hex("#3a0818"),
  green = hex("#39ff8a"), greenD = hex("#127a44"), greenDD = hex("#0a3020"),
  metal = hex("#222a3c"), metalHi = hex("#36425c"), metalD = hex("#141a28"),
  amber = hex("#ffb020"), ledG = hex("#40ff80"), black = hex("#05060a"), pin = hex("#7a889e"),
  warnY = hex("#d8b020"), warnK = hex("#18140a"),
}

local img = Image(W, H, ColorMode.RGB)
img:clear(app.pixelColor.rgba(0,0,0,0))

local function px(tx, ty, x, y, c)
  if x >= 0 and x < T and y >= 0 and y < T then img:drawPixel(tx*T + x, ty*T + y, c) end
end
local function rect(tx, ty, x0, y0, x1, y1, c)
  for y = y0, y1 do for x = x0, x1 do px(tx, ty, x, y, c) end end
end

local function ground(tx, ty, seed)
  math.randomseed(seed)
  for y = 0, T-1 do for x = 0, T-1 do
    local r = math.random()
    local c = C.bg0
    if r < 0.35 then c = C.bg1 elseif r < 0.42 then c = C.bg2 end
    px(tx, ty, x, y, c)
  end end
  for i = 1, 3 do px(tx, ty, math.random(0, T-1), math.random(0, T-1), C.speck) end
end

-- row 0: ground
for i = 0, 3 do ground(i, 0, 100 + i) end
ground(4, 0, 200); rect(4, 0, 0, 7, 15, 7, C.trace); rect(4, 0, 0, 8, 15, 8, C.bg0)
px(4, 0, 5, 7, C.traceHi); px(4, 0, 11, 7, C.traceHi)
ground(5, 0, 201); rect(5, 0, 7, 0, 7, 15, C.trace); px(5, 0, 7, 4, C.traceHi); px(5, 0, 7, 12, C.traceHi)
-- chip
ground(6, 0, 202)
rect(6, 0, 4, 4, 11, 11, C.black)
for k = 5, 10, 2 do px(6,0,k,3,C.pin); px(6,0,k,12,C.pin); px(6,0,3,k,C.pin); px(6,0,12,k,C.pin) end
px(6, 0, 5, 5, C.via); rect(6, 0, 6, 9, 9, 9, C.metalHi)
-- vent
ground(7, 0, 203)
rect(7, 0, 3, 3, 12, 12, C.metalD)
for y = 4, 11, 2 do rect(7, 0, 4, y, 11, y, C.metalHi) end

-- rows 1-2: lanes
local function lane(mask)
  local tx, ty = mask % 8, 1 + math.floor(mask / 8)
  local N, E, S, Wd = (mask & 1) ~= 0, (mask & 2) ~= 0, (mask & 4) ~= 0, (mask & 8) ~= 0
  math.randomseed(500 + mask)
  for y = 0, T-1 do for x = 0, T-1 do
    local c = ((x + y) % 2 == 0) and C.lane or C.lane2
    if math.random() < 0.05 then c = C.laneLine end
    px(tx, ty, x, y, c)
  end end
  -- center data-flow dashes along connected axes
  if E or Wd then
    local x0 = Wd and 0 or 6
    local x1 = E and 15 or 9
    for x = x0, x1 do if x % 4 < 2 then px(tx, ty, x, 7, C.dash); px(tx, ty, x, 8, C.dash) end end
  end
  if N or S then
    local y0 = N and 0 or 6
    local y1 = S and 15 or 9
    for y = y0, y1 do if y % 4 < 2 then px(tx, ty, 7, y, C.dash); px(tx, ty, 8, y, C.dash) end end
  end
  if mask == 0 then rect(tx, ty, 6, 6, 9, 9, C.dash) end
  -- curbs on closed sides
  if not N then rect(tx, ty, 0, 0, 15, 0, C.curbOut); rect(tx, ty, 0, 1, 15, 1, C.curb) end
  if not S then rect(tx, ty, 0, 15, 15, 15, C.curbOut); rect(tx, ty, 0, 14, 15, 14, C.curb) end
  if not Wd then rect(tx, ty, 0, 0, 0, 15, C.curbOut); rect(tx, ty, 1, 1, 1, 14, C.curb) end
  if not E then rect(tx, ty, 15, 0, 15, 15, C.curbOut); rect(tx, ty, 14, 1, 14, 14, C.curb) end
  -- curb highlights every 4px for a "lit rail" look
  for k = 2, 13, 4 do
    if not N then px(tx, ty, k, 1, C.curbHi) end
    if not S then px(tx, ty, k, 14, C.curbHi) end
    if not Wd then px(tx, ty, 1, k, C.curbHi) end
    if not E then px(tx, ty, 14, k, C.curbHi) end
  end
  -- inner corners where two open sides meet
  if N and E then px(tx, ty, 15, 0, C.curbOut); px(tx, ty, 14, 1, C.curb) end
  if N and Wd then px(tx, ty, 0, 0, C.curbOut); px(tx, ty, 1, 1, C.curb) end
  if S and E then px(tx, ty, 15, 15, C.curbOut); px(tx, ty, 14, 14, C.curb) end
  if S and Wd then px(tx, ty, 0, 15, C.curbOut); px(tx, ty, 1, 14, C.curb) end
end
for m = 0, 15 do lane(m) end

-- row 3
-- build pad
ground(0, 3, 300)
rect(0, 3, 2, 2, 13, 13, C.pad)
for y = 3, 12 do for x = 3, 12 do if (x + y) % 4 == 0 then px(0, 3, x, y, C.pad2) end end end
for _, p in ipairs({{2,2,1,1},{13,2,-1,1},{2,13,1,-1},{13,13,-1,-1}}) do
  local x, y, dx, dy = p[1], p[2], p[3], p[4]
  px(0,3,x,y,C.padEdge); px(0,3,x+dx,y,C.padEdge); px(0,3,x+2*dx,y,C.padDim)
  px(0,3,x,y+dy,C.padEdge); px(0,3,x,y+2*dy,C.padDim)
end
px(0, 3, 7, 7, C.padDim); px(0, 3, 8, 8, C.padDim); px(0, 3, 7, 8, C.padDim); px(0, 3, 8, 7, C.padDim)
-- spawn portal (on lane)
for y = 0, T-1 do for x = 0, T-1 do px(1, 3, x, y, ((x+y)%2==0) and C.lane or C.lane2) end end
for y = 0, T-1 do for x = 0, T-1 do
  local d = math.sqrt((x - 7.5)^2 + (y - 7.5)^2)
  if d < 7.5 and d >= 6.3 then px(1,3,x,y,C.red)
  elseif d < 6.3 and d >= 5.0 then px(1,3,x,y,C.redD)
  elseif d < 5.0 and d >= 3.6 then px(1,3,x,y,C.red)
  elseif d < 3.6 then px(1,3,x,y,C.redDD) end
end end
px(1, 3, 7, 7, C.red); px(1, 3, 8, 8, C.red)
-- base pad (on lane)
for y = 0, T-1 do for x = 0, T-1 do px(2, 3, x, y, ((x+y)%2==0) and C.lane or C.lane2) end end
for y = 0, T-1 do for x = 0, T-1 do
  local d = math.abs(x - 7.5) + math.abs(y - 7.5)
  if d < 8.5 and d >= 7.0 then px(2,3,x,y,C.green)
  elseif d < 7.0 and d >= 5.5 then px(2,3,x,y,C.greenD)
  elseif d < 5.5 then px(2,3,x,y,C.greenDD) end
end end
-- server rack (blocked)
ground(3, 3, 303)
rect(3, 3, 2, 1, 13, 14, C.metal)
rect(3, 3, 2, 1, 13, 1, C.metalHi); rect(3, 3, 2, 14, 13, 14, C.metalD)
for y = 3, 12, 3 do
  rect(3, 3, 3, y, 12, y + 1, C.metalD)
  px(3, 3, 4, y, C.ledG); px(3, 3, 6, y, (y % 2 == 0) and C.amber or C.ledG)
  rect(3, 3, 9, y, 11, y, C.metalHi)
end
-- cable
ground(4, 3, 304)
for x = 0, 15 do
  local y = 7 + math.floor(math.sin(x / 15 * math.pi) * 3 + 0.5)
  px(4, 3, x, y, C.redD); px(4, 3, x, y + 1, C.redDD)
  local y2 = 10 - math.floor(math.sin(x / 15 * math.pi) * 2 + 0.5)
  px(4, 3, x, y2, C.flow)
end
-- led panel
ground(5, 3, 305)
rect(5, 3, 3, 3, 12, 12, C.metalD)
for y = 4, 11, 2 do for x = 4, 11, 2 do
  local r = math.random()
  px(5, 3, x, y, r < 0.5 and C.ledG or (r < 0.7 and C.amber or C.speck))
end end
-- ground bright (variation)
ground(6, 3, 306)
for i = 1, 6 do px(6, 3, math.random(0, 15), math.random(0, 15), C.trace) end
px(6, 3, 8, 8, C.via)
-- warning plate (blocked)
ground(7, 3, 307)
for y = 2, 13 do for x = 2, 13 do
  px(7, 3, x, y, ((x + y) // 3) % 2 == 0 and C.warnY or C.warnK)
end end

local spr = Sprite(W, H, ColorMode.RGB)
spr.cels[1].image = img
spr.gridBounds = Rectangle(0, 0, T, T)
spr:saveAs(root .. "/assets/aseprite/tiles.aseprite")
spr:saveCopyAs(root .. "/assets/textures/tiles/tileset.png")
-- 4x preview for humans
local prev = Sprite(W, H, ColorMode.RGB)
prev.cels[1].image = img
prev:resize(W * 4, H * 4)
prev:saveCopyAs(root .. "/assets/aseprite/tiles_preview_4x.png")
print("tileset written")
