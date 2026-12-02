return {
  name = "Sect Library",
  kind = "interior",
  width = 44,
  height = 24,
  interior = true,
  seed = "sect-library",
  sky = { R = 40, G = 34, B = 30, A = 255 },
  ambient = { "mote" },
  spawn = { tx = 22, ty = 21 },

  paint = {
    { "fill", "stone" },
    { "rect", "dirt", 16, 10, 28, 15 },
    { "rect", "path", 21, 3, 22, 21 },
    { "rect", "path", 3, 11, 40, 12 },
    { "fence", "rock", 1, 1, 44, 2 },
    { "fence", "rock", 1, 22, 44, 24, { { 21, 22, 23, 22 } } },
    { "fence", "rock", 1, 3, 2, 21 },
    { "fence", "rock", 42, 3, 44, 21 },
    { "rim", "rock", "cliff_face", "cliff_top" },
  },

  props = {
    { "row", "rock", 4, 4, 17, 4, 3 },
    { "row", "rock", 26, 4, 39, 4, 3 },
    { "row", "rock", 4, 19, 17, 19, 3 },
    { "row", "rock", 26, 19, 39, 19, 3 },
    { "prop", "statue", 21, 9 },
    { "prop", "shrine", 24, 9 },
    { "row", "lantern", 6, 13, 38, 13, 4 },
    { "row", "lantern", 6, 17, 38, 17, 4 },
    { "prop", "rock", 18, 12 },
    { "prop", "rock", 26, 12 },
    { "prop", "bush", 6, 9 },
    { "prop", "bush", 38, 9 },
    { "prop", "sign", 19, 14 },
    { "prop", "sign", 25, 14 },
    { "prop", "lantern", 20, 21 },
    { "prop", "lantern", 23, 21 },
  },

  npcs = {
    { name = "Librarian Zhu", role = "cultivator", tx = 22, ty = 18, facing = "down",
      lines = { "The archive breathes dust and old qi.",
        "Read the technique stele before you read anything else." } },
    { name = "Disciple Bo", role = "cultivator", tx = 27, ty = 11, facing = "left",
      lines = { "I copied this page forty times. Forty.",
        "Meditate at the cushion when the words stop moving." } },
  },

  interactables = {
    { name = "technique archive", kind = "lore", tx = 22, ty = 8 },
    { name = "rare text", kind = "lore", tx = 8, ty = 12 },
    { name = "reading desk", kind = "train", tx = 36, ty = 12 },
    { name = "meditation cushion", kind = "shrine", tx = 22, ty = 6 },
    { name = "scroll rack", kind = "gather", tx = 32, ty = 12 },
  },

  creatures = {},

  exits = {
    { name = "Archive Hall", tx = 22, ty = 22, target = "Skyreach Sect", side = "bottom" },
  },
}