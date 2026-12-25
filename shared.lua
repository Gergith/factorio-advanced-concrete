-- Definitions used by both the data stage and the control stage.
local shared = {}

-- The order here fixes the order of module names inside combined tile names.
shared.modules = {
  {
    id = "powergrid",
    entity_prefix = "aconcrete-powergrid-",
    icon = "__base__/graphics/icons/substation.png",
    tint = {1, 0.8, 0.5},
  },
  {
    id = "robonet",
    entity_prefix = "aconcrete-robonet-",
    icon = "__base__/graphics/icons/roboport.png",
    tint = {0.6, 0.9, 1},
  },
}

-- Solid squares of tiles share one hidden entity. Sizes are in tiles, and the
-- largest is also the size of the cells that the control stage works in.
shared.block_sizes = {16, 8, 4, 2, 1}
shared.cell_size = 16

-- Every combination of modules, including none: {name, modules = {id = true}}.
shared.tiles = {}
for mask = 0, 2 ^ #shared.modules - 1 do
  local tile = {name = "aconcrete", modules = {}, list = {}}
  for i, module in ipairs(shared.modules) do
    if math.floor(mask / 2 ^ (i - 1)) % 2 == 1 then
      tile.name = tile.name .. "-" .. module.id
      tile.modules[module.id] = true
      tile.list[#tile.list + 1] = module
    end
  end
  tile.frozen_name = "frozen-" .. tile.name
  shared.tiles[#shared.tiles + 1] = tile
end

return shared
