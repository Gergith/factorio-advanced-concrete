local shared = require("shared")

-- Placeholder art: refined concrete, tinted by module.
local function mixed_tint(list)
  local tint = {0.75, 0.75, 0.8}
  if #list > 0 then
    tint = {0, 0, 0}
    for _, module in pairs(list) do
      for c = 1, 3 do tint[c] = tint[c] + module.tint[c] / #list end
    end
  end
  return tint
end

for index, definition in ipairs(shared.tiles) do
  local name = definition.name
  local tint = mixed_tint(definition.list)

  local tile = table.deepcopy(data.raw.tile["refined-concrete"])
  tile.name = name
  tile.localised_name = {"item-name." .. name}
  tile.order = "a[artificial]-z[aconcrete]-" .. index
  tile.minable.result = name
  tile.tint = tint
  tile.map_color = {tint[1] * 0.4, tint[2] * 0.4, tint[3] * 0.4}
  tile.frozen_variant = nil

  local icons = {{icon = "__base__/graphics/icons/refined-concrete.png", tint = tint}}
  for i, module in ipairs(definition.list) do
    icons[#icons + 1] = {icon = module.icon, scale = 0.25, shift = {i * 14 - 21, 8}}
  end

  local item = table.deepcopy(data.raw.item["refined-concrete"])
  item.name = name
  item.localised_description = {"item-description." .. name}
  item.icon = nil
  item.icons = icons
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
