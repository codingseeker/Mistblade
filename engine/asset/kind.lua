local M = {}

M.Region = "region"
M.Layer = "layer"
M.Terrain = "terrain"
M.Tile = "tile"
M.Prop = "prop"
M.Character = "character"
M.NPC = "npc"
M.Beast = "beast"
M.Item = "item"
M.Effect = "effect"
M.Animation = "animation"
M.UI = "ui"

M.All = {
  M.Region,
  M.Layer,
  M.Terrain,
  M.Tile,
  M.Prop,
  M.Character,
  M.NPC,
  M.Beast,
  M.Item,
  M.Effect,
  M.Animation,
  M.UI,
}

function M.valid(k)
  for i = 1, #M.All do
    if M.All[i] == k then
      return true
    end
  end
  return false
end

return M