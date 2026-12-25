local shared = require("shared")

-- Average color of each floor, for the map.
local map_colors = {
  ["aconcrete"] = {112, 109, 103},
  ["aconcrete-powergrid"] = {109, 97, 86},
  ["aconcrete-robonet"] = {113, 111, 104},
  ["aconcrete-powergrid-robonet"] = {110, 99, 88},
}

for index, definition in ipairs(shared.tiles) do
  local name = definition.name

  local tile = table.deepcopy(data.raw.tile["refined-concrete"])
  tile.name = name
  tile.localised_name = {"item-name." .. name}
  tile.order = "a[artificial]-z[aconcrete]-" .. index
  tile.minable.result = name
  tile.map_color = map_colors[name]
  tile.variants.material_background = {
    picture = "__advanced-concrete__/graphics/terrain/" .. name .. ".png",
    count = 1,
    scale = 0.5,
  }
  tile.frozen_variant = nil

  local item = table.deepcopy(data.raw.item["refined-concrete"])
  item.name = name
  item.localised_description = {"item-description." .. name}
  item.icon = "__advanced-concrete__/graphics/icons/" .. name .. ".png"
  item.order = "b[concrete]-z[aconcrete]-" .. index
  item.place_as_tile.result = name

  data:extend({
    tile,
    item,
    -- Temporary: free from the start and nearly free to make, so the floor can
    -- be tried before the Facility and the real recipes exist.
    {
      type = "recipe",
      name = name,
      enabled = true,
      energy_required = 0.5,
      ingredients = {{type = "item", name = "concrete", amount = 1}},
      results = {{type = "item", name = name, amount = 1}},
      allow_quality = false,
    },
  })
end
