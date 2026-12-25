-- Runs in a headless game through tests/run.sh. Every line it logs starts with "ACTEST".
local shared = require("__advanced-concrete__.shared")

local hidden = {powergrid = {}, robonet = {}}
for _, module in pairs(shared.modules) do
  for _, size in pairs(shared.block_sizes) do
    table.insert(hidden[module.id], module.entity_prefix .. size)
  end
end

local failures, checks = 0, 0
local function check(ok, text)
  checks = checks + 1
  if not ok then failures = failures + 1 end
  if not ok or text then log("ACTEST " .. (ok and "ok   " or "FAIL ") .. (text or "")) end
end

local COPPER = defines.wire_connector_id.pole_copper
local function network_id(pole) return pole.get_wire_connector(COPPER, true).network_id end

local function new_surface(name)
  local surface = game.create_surface(name)
  surface.generate_with_lab_tiles = true
  surface.request_to_generate_chunks({0, 0}, 6)
  surface.force_generate_chunk_requests()
  return surface
end

local function set(surface, name, positions)
  local tiles = {}
  for _, p in pairs(positions) do tiles[#tiles + 1] = {name = name, position = p} end
  surface.set_tiles(tiles, true, true, true, true)
end

local function rectangle(x1, y1, x2, y2)
  local result = {}
  for y = y1, y2 do for x = x1, x2 do result[#result + 1] = {x, y} end end
  return result
end

local modules_of = {}
for _, tile in pairs(shared.tiles) do modules_of[tile.name] = tile.modules end

-- Asks the game itself which tiles have power and robot coverage.
local function check_coverage(surface, x1, y1, x2, y2, label)
  local wrong = {power = 0, logistic = 0, construction = 0}
  local has = {}
  for y = y1 - 1, y2 + 1 do
    has[y] = {}
    for x = x1 - 1, x2 + 1 do has[y][x] = modules_of[surface.get_tile(x, y).name] or {} end
  end
  local lamps = {}
  for y = y1, y2 do
    for x = x1, x2 do
      local near = {}
      for dy = -1, 1 do for dx = -1, 1 do
        for id in pairs(has[y + dy][x + dx]) do near[id] = true end
      end end
      local centre = {x + 0.5, y + 0.5}
      local lamp = surface.create_entity({name = "small-lamp", position = centre, force = "player"})
      if (lamp.electric_network_id ~= nil) ~= (near.powergrid or false) then wrong.power = wrong.power + 1 end
      lamps[#lamps + 1] = lamp
      if (surface.find_logistic_network_by_position(centre, "player") ~= nil) ~= (has[y][x].robonet or false) then
        wrong.logistic = wrong.logistic + 1
      end
      if (#surface.find_logistic_networks_by_construction_area(centre, "player") > 0) ~= (near.robonet or false) then
        wrong.construction = wrong.construction + 1
      end
    end
  end
  for _, lamp in pairs(lamps) do lamp.destroy() end
  for kind, count in pairs(wrong) do
    check(count == 0, label .. ": " .. kind .. " coverage, " .. count .. " tiles wrong of " .. (x2 - x1 + 1) * (y2 - y1 + 1))
  end
end

local function poles(surface, area) return surface.find_entities_filtered({name = hidden.powergrid, area = area}) end
local function networks(list)
  local seen, n = {}, 0
  for _, pole in pairs(list) do
    local id = network_id(pole)
    if not seen[id] then seen[id] = true; n = n + 1 end
  end
  return n
end
local function robot_networks(surface)
  local seen, n = {}, 0
  for _, port in pairs(surface.find_entities_filtered({name = hidden.robonet})) do
    local id = port.logistic_network and port.logistic_network.network_id
    if id and not seen[id] then seen[id] = true; n = n + 1 end
  end
  return n
end

local BOTH = "aconcrete-powergrid-robonet"
local random
local function random_edit(surface, count)
  for _ = 1, count do
    local x, y = random(-24, 23), random(-24, 23)
    local w, h = random(0, 9), random(0, 9)
    local names = {"aconcrete", "aconcrete-powergrid", "aconcrete-robonet", BOTH, "lab-dark-1"}
    set(surface, names[random(1, #names)], rectangle(x, y, math.min(x + w, 23), math.min(y + h, 23)))
  end
end

local steps = {}
local function step(f) steps[#steps + 1] = f end

step(function()
  random = game.create_random_generator(12345)
  set(new_surface("solid"), BOTH, rectangle(-32, -32, 31, 31))
end)
step(function()
  local s = game.get_surface("solid")
  check(#poles(s) == 16, "solid 64x64 floor uses " .. #poles(s) .. " hidden poles for 4096 tiles")
  check(networks(poles(s)) == 1, "solid floor is one power network")
  check(robot_networks(s) == 1, "solid floor is one robot network")
  check_coverage(s, -35, -35, 34, 34, "solid floor")
  -- A one-tile trench across the middle.
  set(s, "lab-dark-1", rectangle(0, -32, 0, 31))
end)
step(function()
  local s = game.get_surface("solid")
  check(networks(poles(s)) == 2, "a trench splits the floor into " .. networks(poles(s)) .. " power networks")
  check(robot_networks(s) == 2, "a trench splits the floor into " .. robot_networks(s) .. " robot networks")
  check_coverage(s, -35, -35, 34, 34, "floor with a trench")
  set(s, "aconcrete-powergrid", {{0, 5}})
end)
step(function()
  local s = game.get_surface("solid")
  check(networks(poles(s)) == 1, "one power tile bridges the trench")
  check(robot_networks(s) == 2, "that tile has no robot module, so robot networks stay apart")
  set(s, "lab-dark-1", rectangle(-32, -32, 31, 31))
end)
step(function()
  local s = game.get_surface("solid")
  check(s.count_entities_filtered({name = hidden.powergrid}) + s.count_entities_filtered({name = hidden.robonet}) == 0,
    "removing the floor removes everything under it")

  s = new_surface("power")
  local source = s.create_entity({name = "electric-energy-interface", position = {-10, 0}, force = "player"})
  source.power_production = 1e6
  source.electric_buffer_size = 1e7
  s.create_entity({name = "medium-electric-pole", position = {-6.5, 0.5}, force = "player", raise_built = true})
  set(s, "aconcrete-powergrid", rectangle(-6, 0, 40, 0))
  s.create_entity({name = "medium-electric-pole", position = {-5.5, 20.5}, force = "player", raise_built = true})
  s.create_entity({name = "small-lamp", position = {41.5, 1.5}, force = "player"}).always_on = true
end)
step(function()
  local s = game.get_surface("power")
  local pole = s.find_entity("medium-electric-pole", {-6.5, 0.5})
  check(network_id(pole) == network_id(poles(s)[1]), "a pole that was there first joins the floor")
  local lamp = s.find_entity("small-lamp", {41.5, 1.5})
  check(lamp.energy > 0, "power reaches a lamp 47 tiles along the floor")
  local far = s.find_entity("medium-electric-pole", {-5.5, 20.5})
  check(network_id(far) ~= network_id(pole), "a pole 20 tiles away stays separate")
  local late = s.create_entity({name = "small-electric-pole", position = {20.5, 1.5}, force = "player", raise_built = true})
  check(network_id(late) == network_id(pole), "a pole built beside the floor afterwards joins it")
  local off = s.create_entity({name = "small-electric-pole", position = {30.5, 2.5}, force = "player", raise_built = true})
  check(network_id(off) ~= network_id(pole), "a pole one tile further out does not")

  s = new_surface("random")
  random_edit(s, 150)
end)
for round = 1, 6 do
  step(function()
    local s = game.get_surface("random")
    check_coverage(s, -26, -26, 25, 25, "random edits, round " .. round)
    random_edit(s, 40)
  end)
end
step(function()
  local s = game.get_surface("random")
  s.clone_area({source_area = {{-24, -24}, {24, 24}}, destination_area = {{40, 40}, {88, 88}}, clone_tiles = true, clone_entities = true})
end)
step(function()
  local s = game.get_surface("random")
  check_coverage(s, 38, 38, 89, 89, "cloned area")
  check_coverage(s, -26, -26, 25, 25, "area it was cloned from")
  if not script.active_mods["space-age"] then return end
  local f = game.planets.fulgora.create_surface()
  f.request_to_generate_chunks({0, 0}, 1)
  f.force_generate_chunk_requests()
  check(prototypes.tile["frozen-" .. BOTH] ~= nil, "frozen tiles exist")
  local a = new_surface("frozen")
  set(a, "frozen-" .. BOTH, rectangle(0, 0, 9, 9))
end)
step(function()
  if script.active_mods["space-age"] then
    local a = game.get_surface("frozen")
    check(networks(poles(a)) == 1 and robot_networks(a) == 1, "frozen floor keeps power and robot coverage")
  end
  if script.active_mods["Powered_Concrete"] then
    -- One side laid first, then the other, in both orders.
    local p = new_surface("powered-concrete")
    set(p, "aconcrete-powergrid", rectangle(0, 0, 9, 4))
    set(p, "powered-concrete", rectangle(0, 20, 9, 24))
  end
  if script.active_mods["concrete-roboport"] then
    local c = new_surface("concrete-roboport")
    set(c, "aconcrete", rectangle(0, 0, 9, 9))
    set(c, BOTH, rectangle(0, 30, 9, 39))
    for _, y in pairs({5, 35}) do
      c.create_entity({name = "concrete-roboport", position = {5, y}, force = "player", raise_built = true})
    end
  end
end)
step(function()
  if script.active_mods["Powered_Concrete"] then
    local p = game.get_surface("powered-concrete")
    set(p, "powered-concrete", rectangle(10, 0, 19, 4))
    set(p, "aconcrete-powergrid", rectangle(10, 20, 19, 24))
  end
end)
step(function()
  if script.active_mods["Powered_Concrete"] then
    local p = game.get_surface("powered-concrete")
    for y, order in pairs({[0] = "AConcrete first", [20] = "Powered Concrete first"}) do
      local all = p.find_entities_filtered({type = "electric-pole", area = {{0, y}, {20, y + 5}}})
      check(networks(all) == 1, "touching Powered Concrete makes one power network, " .. order .. " (" .. networks(all) .. ")")
    end
  end
  if script.active_mods["concrete-roboport"] then
    local c = game.get_surface("concrete-roboport")
    check(c.find_logistic_network_by_position({0.5, 0.5}, "player") ~= nil, "Concrete roboport spreads over plain AConcrete")
    check(c.find_logistic_network_by_position({11.5, 0.5}, "player") == nil, "and stops at its edge")
    local ours, theirs = c.find_logistic_network_by_position({0.5, 30.5}, "player"), c.find_entities_filtered({name = "concrete-roboport", position = {5, 35}, radius = 2})[1].logistic_network
    check(ours and theirs and ours.network_id == theirs.network_id, "on ARoboNet floor it joins the same robot network")
    log("ACTEST note  entities on 100 ARoboNet tiles: " .. c.count_entities_filtered({type = "roboport", area = {{0, 30}, {10, 40}}}))
  end
end)
step(function()
  log("ACTEST DONE " .. checks .. " checks, " .. failures .. " failed")
end)

script.on_nth_tick(120, function(event)
  local current = steps[event.tick / 120]
  if current then current() end
end)
