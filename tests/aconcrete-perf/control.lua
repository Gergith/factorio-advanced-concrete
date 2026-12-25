-- Run with: TEST_MOD=aconcrete-perf TICKS=20000 tests/run.sh <factorio folder>
-- Compares floors of 10 by 10 chunks (102,400 tiles). The game runs flat out in
-- a benchmark, so elapsed time is update time.
local shared = require("__advanced-concrete__.shared")
local BOTH = "aconcrete-powergrid-robonet"
local SIZE, MEASURE = 320, 600

local hidden = {}
for _, module in pairs(shared.modules) do
  for _, size in pairs(shared.block_sizes) do hidden[#hidden + 1] = module.entity_prefix .. size end
end

local function tiles(surface, name_at)
  local list = {}
  for y = 0, SIZE - 1 do for x = 0, SIZE - 1 do
    list[#list + 1] = {name = name_at(x, y), position = {x, y}}
  end end
  surface.set_tiles(list, true, true, true, true)
end

-- One building-sized load: lamps on the floor and robots flying across it.
local function add_activity(surface)
  local source = surface.create_entity({name = "electric-energy-interface", position = {-3, 5}, force = "player"})
  source.power_production, source.electric_buffer_size = 1e8, 1e9
  surface.create_entity({name = "medium-electric-pole", position = {-0.5, 5.5}, force = "player", raise_built = true})
  for i = 0, 1999 do
    surface.create_entity({name = "small-lamp", position = {(i % 50) * 6 + 0.5, math.floor(i / 50) * 7 + 0.5}, force = "player"})
  end
end

local cases = {
  {"empty ground", function() end},
  {"plain AConcrete", function(s) tiles(s, function() return "aconcrete" end) end},
  {"solid floor, power only", function(s) tiles(s, function() return "aconcrete-powergrid" end) end},
  {"solid floor, both modules", function(s) tiles(s, function() return BOTH end) end},
  {"solid floor laid in random order, 100 tiles a tick", nil, true},
  {"power module on every other tile", function(s)
    tiles(s, function(x, y) return (x + y) % 2 == 0 and "aconcrete-powergrid" or "aconcrete" end)
  end},
  {"both modules, a hole every 10 tiles", function(s)
    tiles(s, function(x, y) return (x % 10 == 0 and y % 10 == 0) and "aconcrete" or BOTH end)
  end},
}

script.on_init(function() storage.index, storage.wait = 0, 0 end)

-- Lays one tile at a time, in the order robots might, over 1,024 ticks.
local PER_TICK = 100
local function lay_some(surface)
  local list = {}
  for n = storage.laid, math.min(storage.laid + PER_TICK, SIZE * SIZE) - 1 do
    local i = (n * 7919) % (SIZE * SIZE)
    list[#list + 1] = {name = BOTH, position = {i % SIZE, math.floor(i / SIZE)}}
  end
  storage.laid = storage.laid + PER_TICK
  surface.set_tiles(list, true, true, true, true)
  return storage.laid < SIZE * SIZE
end

local build, run
script.on_event(defines.events.on_tick, function(event)
  if storage.finished then return end
  if storage.laid then
    if not lay_some(game.get_surface("perf")) then storage.laid = nil end
    return
  end
  if storage.wait > 0 then
    storage.wait = storage.wait - 1
    if storage.wait == MEASURE then
      build.stop()
      run = helpers.create_profiler()
    elseif storage.wait == 0 then
      run.stop()
      run.divide(MEASURE)
      local s = game.get_surface("perf")
      log({"", "ACTEST ", cases[storage.index][1], " | hidden entities ", s.count_entities_filtered({name = hidden}),
        " | setup ", build, " | per tick ", run})
      game.delete_surface(s)
      storage.gap = 30
    end
    return
  end
  if storage.gap and storage.gap > 0 then storage.gap = storage.gap - 1 return end
  storage.index = storage.index + 1
  local case = cases[storage.index]
  if not case then
    log("ACTEST DONE 0 failed")
    storage.finished = true
    return
  end
  local s = game.create_surface("perf")
  s.generate_with_lab_tiles = true
  s.request_to_generate_chunks({160, 160}, 7)
  s.force_generate_chunk_requests()
  add_activity(s)
  build = helpers.create_profiler()
  if case[3] then storage.laid = 0 else case[2](s) end
  storage.wait = MEASURE + 600
end)
