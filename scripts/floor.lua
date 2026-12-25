-- Keeps the hidden entities under the floor matched to the tiles on top.
--
-- Tile changes only mark a cell as dirty, and dirty cells are worked through a
-- few at a time once they have been left alone for a moment. Changing a network
-- gets slower with every pole or roboport in it, and a half-laid floor would
-- need many small ones that are replaced again right away.
local shared = require("shared")
local blocks = require("scripts.blocks")

local CELL = shared.cell_size
local CELLS_PER_UPDATE = 8
local QUIET_TICKS = {powergrid = 30, robonet = 60}
local LONGEST_WAIT = 1800
local COPPER = defines.wire_connector_id.pole_copper
local SCRIPT_WIRE = defines.wire_origin.script

local floor = {update_interval = 5}

local tile_names = {}        -- every AConcrete tile that exists in this game
local tiles_with = {}        -- module id -> names of the tiles that hold it
local entity_prefix = {}     -- module id -> start of its hidden entity names
local hidden_names = {}      -- every hidden entity name
local is_hidden = {}         -- the same as a lookup
local power_names = {}

for _, module in pairs(shared.modules) do
  tiles_with[module.id] = {}
  entity_prefix[module.id] = module.entity_prefix
  for _, size in pairs(shared.block_sizes) do
    local name = module.entity_prefix .. size
    hidden_names[#hidden_names + 1] = name
    is_hidden[name] = true
    if module.id == "powergrid" then power_names[#power_names + 1] = name end
  end
end
for _, tile in pairs(shared.tiles) do
  for _, name in pairs({tile.name, tile.frozen_name}) do
    if prototypes.tile[name] then
      tile_names[#tile_names + 1] = name
      for id in pairs(tile.modules) do table.insert(tiles_with[id], name) end
    end
  end
end
floor.hidden_names = hidden_names

function floor.init()
  storage.cells = storage.cells or {}   -- [surface index][cell key] = cell
  -- Cells waiting for an update: [module id][surface index .. ":" .. cell key] = request
  storage.dirty = storage.dirty or {powergrid = {}, robonet = {}}
end

local function cell_key(cx, cy) return cx .. ":" .. cy end

local function mark_cell(surface_index, cx, cy, force_name)
  local key = surface_index .. ":" .. cell_key(cx, cy)
  for _, queue in pairs(storage.dirty) do
    local request = queue[key]
    if request then
      request.changed = game.tick
    else
      queue[key] = {
        surface_index = surface_index, cx = cx, cy = cy, force_name = force_name,
        added = game.tick, changed = game.tick,
      }
    end
  end
end

local function mark_existing_cell(surface_index, cx, cy)
  local cells = storage.cells[surface_index]
  if cells and cells[cell_key(cx, cy)] then mark_cell(surface_index, cx, cy) end
end

function floor.mark_tile(surface_index, position, force_name)
  local x, y = math.floor(position.x or position[1]), math.floor(position.y or position[2])
  local cx, cy = math.floor(x / CELL), math.floor(y / CELL)
  mark_cell(surface_index, cx, cy, force_name)
  -- Other mods' powered floor may have appeared just across the cell border.
  local lx, ly = x % CELL, y % CELL
  local nx = lx == 0 and -1 or lx == CELL - 1 and 1 or 0
  local ny = ly == 0 and -1 or ly == CELL - 1 and 1 or 0
  if nx ~= 0 then mark_existing_cell(surface_index, cx + nx, cy) end
  if ny ~= 0 then mark_existing_cell(surface_index, cx, cy + ny) end
  if nx ~= 0 and ny ~= 0 then mark_existing_cell(surface_index, cx + nx, cy + ny) end
end

function floor.mark_area(surface_index, area, force_name)
  local left, top = area.left_top.x, area.left_top.y
  local right, bottom = area.right_bottom.x, area.right_bottom.y
  for cy = math.floor(top / CELL), math.ceil(bottom / CELL) - 1 do
    for cx = math.floor(left / CELL), math.ceil(right / CELL) - 1 do
      mark_cell(surface_index, cx, cy, force_name)
    end
  end
end

local function connect(a, b)
  a.get_wire_connector(COPPER, true).connect_to(b.get_wire_connector(COPPER, true), false, SCRIPT_WIRE)
end

local function expanded(x, y, size, by)
  return {{x - by, y - by}, {x + size + by, y + size + by}}
end

-- Joins a new power block to the power blocks it touches, corners included.
local function connect_to_floor(surface, pole, x, y, size)
  for _, other in pairs(surface.find_entities_filtered({
    name = power_names, force = pole.force, area = expanded(x, y, size, 0.5),
  })) do
    if other ~= pole then connect(pole, other) end
  end
end

-- Joins ordinary poles, and other mods' powered floors, to the floor they stand on or beside.
local function connect_outside_pole(surface, outside)
  local box = outside.bounding_box
  for _, pole in pairs(surface.find_entities_filtered({
    name = power_names, force = outside.force,
    area = {{box.left_top.x - 0.99, box.left_top.y - 0.99}, {box.right_bottom.x + 0.99, box.right_bottom.y + 0.99}},
  })) do
    connect(outside, pole)
  end
end

function floor.on_pole_built(entity)
  if entity.valid and not is_hidden[entity.name] then connect_outside_pole(entity.surface, entity) end
end

local function update_cell(request, id)
  local surface = game.get_surface(request.surface_index)
  if not surface then return end

  local cells = storage.cells[request.surface_index]
  if not cells then
    cells = {}
    storage.cells[request.surface_index] = cells
  end
  local key = cell_key(request.cx, request.cy)
  local cell = cells[key] or {force_name = request.force_name or "player", blocks = {}}
  local force = game.forces[cell.force_name] or game.forces.player
  local left, top = request.cx * CELL, request.cy * CELL

  local filled, count = {}, 0
  for _, tile in pairs(surface.find_tiles_filtered({
    name = tiles_with[id], area = {{left, top}, {left + CELL, top + CELL}},
  })) do
    local position = tile.position
    filled[(position.x - left) + (position.y - top) * CELL] = true
    count = count + 1
  end

  local wanted = blocks.split(filled, count)
  local kept, obsolete = {}, {}
  for block_key, entity in pairs(cell.blocks[id] or {}) do
    if entity.valid then
      if wanted[block_key] then kept[block_key] = entity else obsolete[#obsolete + 1] = entity end
    end
  end
  for block_key, block in pairs(wanted) do
    if not kept[block_key] then
      local x, y, size = left + block.x, top + block.y, block.size
      local entity = surface.create_entity({
        name = entity_prefix[id] .. size,
        position = {x + size / 2, y + size / 2},
        force = force,
        create_build_effect_smoke = false,
        auto_connect = false,
      })
      entity.destructible = false
      kept[block_key] = entity
      if id == "powergrid" then connect_to_floor(surface, entity, x, y, size) end
    end
  end
  -- Old blocks go last, so that a network never disappears while it is rearranged.
  for _, entity in pairs(obsolete) do entity.destroy() end

  cell.blocks[id] = count > 0 and kept or nil
  cells[key] = next(cell.blocks) and cell or nil

  if id == "powergrid" and count > 0 then
    for _, outside in pairs(surface.find_entities_filtered({
      type = "electric-pole", force = force, area = {{left - 1, top - 1}, {left + CELL + 1, top + CELL + 1}},
    })) do
      if not is_hidden[outside.name] then connect_outside_pole(surface, outside) end
    end
  end
end

function floor.update()
  local tick = game.tick
  for id, queue in pairs(storage.dirty) do
    local done = {}
    for key, request in pairs(queue) do
      if tick - request.changed >= QUIET_TICKS[id] or tick - request.added >= LONGEST_WAIT then
        update_cell(request, id)
        done[#done + 1] = key
        if #done == CELLS_PER_UPDATE then break end
      end
    end
    for _, key in pairs(done) do queue[key] = nil end
  end
end

function floor.forget_surface(surface_index)
  storage.cells[surface_index] = nil
end

-- Checks every tile and removes hidden entities that belong to nothing.
function floor.rebuild()
  floor.init()
  for _, surface in pairs(game.surfaces) do
    local known = {}
    for key, cell in pairs(storage.cells[surface.index] or {}) do
      local cx, cy = key:match("^(-?%d+):(-?%d+)$")
      mark_cell(surface.index, tonumber(cx), tonumber(cy))
      for _, list in pairs(cell.blocks) do
        for _, entity in pairs(list) do
          if entity.valid then known[entity.unit_number] = true end
        end
      end
    end
    for _, entity in pairs(surface.find_entities_filtered({name = hidden_names})) do
      if not known[entity.unit_number] then entity.destroy() end
    end
    for _, tile in pairs(surface.find_tiles_filtered({name = tile_names})) do
      floor.mark_tile(surface.index, tile.position)
    end
  end
end

return floor
