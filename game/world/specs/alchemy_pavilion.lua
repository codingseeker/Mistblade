return {
  name = "Alchemy Pavilion",
  kind = "interior",
  width = 44,
  height = 24,
  interior = true,
  seed = "alchemy-pavilion",
  sky = { R = 44, G = 36, B = 28, A = 255 },
  ambient = { "qi" },
  spawn = { tx = 22, ty = 21 },

  paint = {
    { "fill", "stone" },
    { "rect", "dirt", 14, 10, 30, 15 },
    { "rect", "path", 21, 3, 22, 21 },
    { "fence", "rock", 1, 1, 44, 2 },
    { "fence", "rock", 1, 22, 44, 24, { { 21, 22, 23, 22 } } },
    { "fence", "rock", 1, 3, 2, 21 },
    { "fence", "rock", 42, 3, 44, 21 },
    { "ellipse", "water", 22, 14, 3, 2 },
    { "shore", "sand", 1, { "water", "deep" } },
    { "rim", "rock", "cliff_face", "cliff_top" },
  },

  props = {
    { "prop", "well", 18, 9 },
    { "prop", "well", 26, 9 },
    { "prop", "rock", 15, 9 },
    { "prop", "rock", 29, 9 },
    { "prop", "jade_crystal", 14, 12 },
    { "prop", "jade_crystal", 30, 12 },
    { "row", "lantern", 6, 6, 38, 6, 5 },
    { "row", "lantern", 6, 18, 38, 18, 5 },
    { "prop", "rock", 16, 17 },
    { "prop", "rock", 28, 17 },
    { "prop", "herb", 12, 18 },
    { "prop", "herb", 32, 18 },
    { "prop", "sign", 20, 16 },
    { "prop", "sign", 24, 16 },
    { "prop", "shrine", 22, 7 },
    { "prop", "lantern", 20, 21 },
    { "prop", "lantern", 23, 21 },
  },

  npcs = {
    { name = "Alchemist Gu", role = "cultivator", tx = 22, ty = 17, facing = "up",
      lines = { "Fire, patience, and jade dust. In that order.",
        "Refine a shard at the refining area; the ledgers stay balanced either way." } },
    { name = "Disciple Nuo", role = "cultivator", tx = 27, ty = 12, facing = "left",
      lines = { "The furnace eats spirit herbs faster than I can gather them.",
        "Press Space at the herb racks to restock." } },
  },

  interactables = {
    { name = "refining area", kind = "mine", tx = 18, ty = 11 },
    { name = "furnace room", kind = "train", tx = 26, ty = 11 },
    { name = "material storage", kind = "lore", tx = 30, ty = 15 },
    { name = "herb rack", kind = "gather", tx = 12, ty = 18 },
    { name = "cauldron spring", kind = "spring", tx = 18, ty = 10 },
    { name = "recipe scroll", kind = "lore", tx = 22, ty = 18 },
  },

  creatures = {},

  exits = {
    { name = "Pavilion Hall", tx = 22, ty = 22, target = "Skyreach Sect", side = "bottom" },
  },
}