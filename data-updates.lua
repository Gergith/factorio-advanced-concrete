local shared = require("shared")

if not mods["space-age"] then return end

-- Aquilo: every tile needs a frozen version.
for _, tile in pairs(shared.tiles) do
  local frozen = table.deepcopy(data.raw.tile["frozen-refined-concrete"])
  frozen.name = tile.frozen_name
  frozen.localised_name = {"tile-name.aconcrete-frozen", {"item-name." .. tile.name}}
  frozen.order = "z[frozen-concrete]-" .. tile.frozen_name
  frozen.minable.result = tile.name
  frozen.placeable_by = {item = tile.name, count = 1}
  frozen.thawed_variant = tile.name
  frozen.transition_merges_with_tile = nil
  data:extend({frozen})
  data.raw.tile[tile.name].frozen_variant = tile.frozen_name
end

-- Fulgora: lightning ignores the parts under the floor.
for _, planet in pairs(data.raw.planet) do
  local lightning = planet.lightning_properties
  if lightning then
    lightning.exemption_rules = lightning.exemption_rules or {}
    for _, module in pairs(shared.modules) do
      for _, size in pairs(shared.block_sizes) do
        table.insert(lightning.exemption_rules, {type = "id", string = module.entity_prefix .. size})
      end
    end
  end
end
