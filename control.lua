local floor = require("scripts.floor")

script.on_init(floor.rebuild)
script.on_configuration_changed(floor.rebuild)
script.on_nth_tick(floor.update_interval, floor.update)

local function acting_force(event)
  if event.player_index then return game.get_player(event.player_index).force.name end
  if event.robot then return event.robot.force.name end
  if event.platform then return event.platform.force.name end
end

script.on_event({
  defines.events.on_player_built_tile,
  defines.events.on_robot_built_tile,
  defines.events.on_space_platform_built_tile,
  defines.events.on_player_mined_tile,
  defines.events.on_robot_mined_tile,
  defines.events.on_space_platform_mined_tile,
  defines.events.script_raised_set_tiles,
}, function(event)
  local force_name = acting_force(event)
  for _, tile in pairs(event.tiles) do
    floor.mark_tile(event.surface_index, tile.position, force_name)
  end
end)

local pole_filter = {{filter = "type", type = "electric-pole"}}
for _, event_id in pairs({
  defines.events.on_built_entity,
  defines.events.on_robot_built_entity,
  defines.events.on_space_platform_built_entity,
  defines.events.script_raised_built,
  defines.events.script_raised_revive,
}) do
  script.on_event(event_id, function(event) floor.on_pole_built(event.entity) end, pole_filter)
end

-- Clones of hidden entities are dropped. The cloned tiles get their own.
local clone_filter = {}
for _, name in pairs(floor.hidden_names) do
  clone_filter[#clone_filter + 1] = {filter = "name", name = name}
end
script.on_event(defines.events.on_entity_cloned, function(event)
  if event.destination.valid then event.destination.destroy() end
end, clone_filter)

script.on_event(defines.events.on_area_cloned, function(event)
  local force = event.destination_force
  local name = force and (type(force) == "string" and force or force.name) or nil
  floor.mark_area(event.destination_surface.index, event.destination_area, name)
end)

script.on_event(defines.events.on_brush_cloned, function(event)
  local dx = event.destination_offset.x - event.source_offset.x
  local dy = event.destination_offset.y - event.source_offset.y
  for _, position in pairs(event.source_positions) do
    floor.mark_tile(event.destination_surface.index, {x = position.x + dx, y = position.y + dy})
  end
end)

script.on_event(defines.events.on_chunk_deleted, function(event)
  for _, chunk in pairs(event.positions) do
    floor.mark_area(event.surface_index, {
      left_top = {x = chunk.x * 32, y = chunk.y * 32},
      right_bottom = {x = chunk.x * 32 + 32, y = chunk.y * 32 + 32},
    })
  end
end)

script.on_event({defines.events.on_surface_cleared, defines.events.on_surface_deleted}, function(event)
  floor.forget_surface(event.surface_index)
end)

commands.add_command("aconcrete-rebuild", {"command-help.aconcrete-rebuild"}, function(command)
  local player = command.player_index and game.get_player(command.player_index)
  if player and not player.admin then
    player.print({"message.aconcrete-admin-only"})
    return
  end
  floor.rebuild()
  game.print({"message.aconcrete-rebuilt"})
end)
