local paths = require("game.cultivation.paths")

local M = {}

M.Capability = {
  PhysicalForce = "physical_force",
  Offense = "offense",
  Resistance = "resistance",
  Survivability = "survivability",
  Defence = "defence",
  Deduction = "deduction",
  TechniqueUnderstand = "technique_understanding",
  Strategy = "strategic_analysis",
  MaterialRefine = "material_refinement",
  Treatment = "treatment",
  Recovery = "recovery",
  Discovery = "information_discovery",
  Sensing = "sensing",
  Analysis = "information_analysis",
  InfoHandling = "information_handling",
}

M.Level = {
  Blocked = 0,
  Basic = 1,
  Practiced = 2,
  Advanced = 3,
  Expert = 4,
  Master = 5,
}

local LEVEL_NAMES = { "blocked", "basic", "practiced", "advanced", "expert", "master" }

function M.level_name(level)
  return LEVEL_NAMES[level + 1] or "unknown"
end

local P = paths.Path

local specs = {
  { path = P.Strength, description = "physical force and offensive capability", thresholds = { 20, 60, 130, 240, 400 } },
  { path = P.Defence, description = "resistance, survivability and defensive capability", thresholds = { 20, 60, 130, 240, 400 } },
  { path = P.Wisdom, description = "deduction, technique interpretation and strategic reasoning", thresholds = { 20, 60, 130, 240, 400 } },
  { path = P.Refinement, description = "creation and transformation of materials and artifacts", thresholds = { 20, 60, 130, 240, 400 } },
  { path = P.Healing, description = "treatment and restoration capability", thresholds = { 20, 60, 130, 240, 400 } },
  { path = P.Information, description = "discovery, sensing, analysis and information handling", thresholds = { 20, 60, 130, 240, 400 } },
}

local CAP_PATH = {
  [M.Capability.PhysicalForce] = P.Strength,
  [M.Capability.Offense] = P.Strength,
  [M.Capability.Resistance] = P.Defence,
  [M.Capability.Survivability] = P.Defence,
  [M.Capability.Defence] = P.Defence,
  [M.Capability.Deduction] = P.Wisdom,
  [M.Capability.TechniqueUnderstand] = P.Wisdom,
  [M.Capability.Strategy] = P.Wisdom,
  [M.Capability.MaterialRefine] = P.Refinement,
  [M.Capability.Treatment] = P.Healing,
  [M.Capability.Recovery] = P.Healing,
  [M.Capability.Discovery] = P.Information,
  [M.Capability.Sensing] = P.Information,
  [M.Capability.Analysis] = P.Information,
  [M.Capability.InfoHandling] = P.Information,
}

M.AllCapabilities = {
  M.Capability.PhysicalForce,
  M.Capability.Offense,
  M.Capability.Resistance,
  M.Capability.Survivability,
  M.Capability.Defence,
  M.Capability.Deduction,
  M.Capability.TechniqueUnderstand,
  M.Capability.Strategy,
  M.Capability.MaterialRefine,
  M.Capability.Treatment,
  M.Capability.Recovery,
  M.Capability.Discovery,
  M.Capability.Sensing,
  M.Capability.Analysis,
  M.Capability.InfoHandling,
}

function M.capabilities()
  local out = {}
  for i, spec in ipairs(specs) do
    out[i] = spec
  end
  return out
end

function M.spec_for(path)
  for _, spec in ipairs(specs) do
    if spec.path == path then
      return spec
    end
  end
  return nil
end

function M.level_for(value, path)
  local spec = M.spec_for(path)
  if not spec then
    return M.Level.Blocked
  end
  if value < spec.thresholds[1] then
    return M.Level.Blocked
  end
  local max = 0
  for i = 1, #spec.thresholds do
    if value >= spec.thresholds[i] then
      max = i
    end
  end
  return max
end

function M.for_cultivation(cultivation, capability)
  local path = CAP_PATH[capability]
  if path == nil then
    return M.Level.Blocked
  end
  return M.level_for(cultivation.paths:get(path), path)
end

return M