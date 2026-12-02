local M = {}

function M.cultivation_progressed(rank, time, qi_avail, cap)
  return { kind = "CultivationProgressed", rank = rank, time = time, qi_avail = qi_avail, cap = cap }
end

function M.rank_changed(from, to, gated)
  return { kind = "RankChanged", from = from, to = to, gated = gated }
end

function M.path_developed(path, amount, value)
  return { kind = "PathDeveloped", path = path, amount = amount, value = value }
end

function M.breakthrough(rank)
  return { kind = "Breakthrough", rank = rank }
end

function M.action_blocked(reason)
  return { kind = "ActionBlocked", reason = reason }
end

function M.action_exhausted(gain)
  return { kind = "ActionExhausted", gain = gain }
end

return M