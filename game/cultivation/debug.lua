local M = {}

function M.new_state(rank, qi, qi_max, cap, path_set, time, progress, need, acting, act_gain, act_max, temporal_open)
  return {
    rank = rank,
    qi = qi,
    qi_max = qi_max,
    cap = cap,
    paths = path_set,
    time = time,
    progress = progress,
    need = need,
    acting = acting,
    act_gain = act_gain,
    act_max = act_max,
    temporal_open = temporal_open,
  }
end

return M