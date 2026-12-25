local shared = require("shared")

local empty_sprite = {filename = "__core__/graphics/empty.png", width = 1, height = 1}
local empty_animation = {filename = "__core__/graphics/empty.png", width = 1, height = 1, frame_count = 1}

local flags = {
  "placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable",
  "not-upgradable", "not-selectable-in-game", "not-in-kill-statistics", "hide-alt-info",
}

local function base_properties(name, size, label)
  local half = size / 2 - 0.05
  return {
    name = name,
    localised_name = {"entity-name." .. label},
    icon = "__base__/graphics/icons/refined-concrete.png",
    hidden = true,
    flags = flags,
    max_health = 1,
    -- Covers the whole block so that area searches find it, but collides with nothing.
    collision_box = {{-half, -half}, {half, half}},
    collision_mask = {layers = {}},
    is_military_target = false,
    allow_copy_paste = false,
  }
end

local function extend(properties, extra)
  for key, value in pairs(extra) do properties[key] = value end
  data:extend({properties})
end

for _, size in pairs(shared.block_sizes) do
  extend(base_properties("aconcrete-powergrid-" .. size, size, "aconcrete-powergrid"), {
    type = "electric-pole",
    -- One tile past the block on every side, the same as a 3x3 area around each tile.
    supply_area_distance = size / 2 + 1,
    -- The control stage makes every connection, so that only touching floor joins up.
    maximum_wire_distance = 0,
    auto_connect_up_to_n_wires = 0,
    rewire_neighbours_when_destroying = false,
    draw_copper_wires = false,
    draw_circuit_wires = false,
    pictures = {filename = "__core__/graphics/empty.png", width = 1, height = 1, direction_count = 1},
    connection_points = {{wire = {copper = {0, 0}}, shadow = {copper = {0, 0}}}},
  })

  extend(base_properties("aconcrete-robonet-" .. size, size, "aconcrete-robonet"), {
    type = "roboport",
    energy_source = {type = "void"},
    energy_usage = "1W",
    recharge_minimum = "1J",
    charging_energy = "0W",
    -- Logistic area is exactly the floor. Construction reaches one tile further.
    logistics_radius = size / 2,
    logistics_connection_distance = size / 2,
    construction_radius = size / 2 + 1,
    robot_slots_count = 0,
    material_slots_count = 0,
    charging_station_count = 0,
    charging_offsets = {},
    charge_approach_distance = 0,
    request_to_open_door_timeout = 0,
    spawn_and_station_height = 0,
    base = empty_sprite,
    base_patch = empty_sprite,
    base_animation = empty_animation,
    door_animation_up = empty_animation,
    door_animation_down = empty_animation,
    recharging_animation = empty_animation,
  })
end
