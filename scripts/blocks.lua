-- Splits the floor in one cell into the fewest aligned square blocks that cover
-- exactly the tiles holding a module.
local shared = require("shared")

local CELL = shared.cell_size
local blocks = {}

-- filled: {[local_x + local_y * CELL] = true}, with count entries.
-- Returns {[key] = {size, x, y}} in local coordinates.
function blocks.split(filled, count)
  local result = {}

  local function visit(x, y, size, inside)
    if inside == 0 then return end
    if inside == size * size then
      result[size * 65536 + y * 256 + x] = {size = size, x = x, y = y}
      return
    end
    local half = size / 2
    for dy = 0, 1 do
      for dx = 0, 1 do
        local qx, qy = x + dx * half, y + dy * half
        local n = 0
        for ty = qy, qy + half - 1 do
          for tx = qx, qx + half - 1 do
            if filled[tx + ty * CELL] then n = n + 1 end
          end
        end
        visit(qx, qy, half, n)
      end
    end
  end

  visit(0, 0, CELL, count)
  return result
end

return blocks
