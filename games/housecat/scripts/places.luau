-- world: none
-- Where everything in the house is. The numbers come from sources/housecat/house (places.json); metres, x east, z south.
local P = {}

P.food, P.water = { x = 46.4, y = 0.117, z = 19.75 }, { x = 51.4, y = 0, z = 20.95 }     -- the food bowl stands on its mat
P.post, P.crate, P.lanyard = { x = 23.9, y = 0, z = 22.2 }, { x = 44.1, y = 2.7, z = 10.8 }, { x = 55.3, y = 4.3, z = 6 }
P.start = { x = 22.6, y = 0.4, z = 28.1 }

P.rooms = {
    { name = "living", lo = { 1.5, 18.5 }, hi = { 24.5, 38.5 } },
    { name = "kitchen", lo = { 27.5, 18.8 }, hi = { 52.5, 38.8 } },
    { name = "bedroom", lo = { 1, 1 }, hi = { 19, 12 } },
    { name = "study", lo = { 33.5, 4 }, hi = { 44, 12 } },
    { name = "hall", lo = { 1.5, 14 }, hi = { 55, 17 } },
}

-- Mouse holes, and the way out of each
P.holes = {
    { x = 12, z = 18.9, dx = 0, dz = 1 }, { x = 0.9, z = 20, dx = 1, dz = 0 }, { x = 38.9, z = 18.9, dx = 0, dz = 1 },
    { x = 34, z = 16.6, dx = 0, dz = -1 }, { x = 42.8, z = 39.1, dx = 0, dz = -1 },
}

P.screens = { tv = { { 1.2, 2.65, 23.95 }, { 1.26, 6.35, 31.05 } }, monitor = { { 37.12, 3.72, 1.32 }, { 40.68, 5.68, 1.38 } } }

-- Favourite spots: where a cat may settle. The first box that holds the cat counts.
P.spots = {
    { "cat_bed", "your bed", { 20.6, 0, 26.1 }, { 24.6, 1, 30.1 } },
    { "box", "the box", { 18.2, 0, 34.2 }, { 22.4, 1.6, 38.2 } },
    { "tree", "the top of the cat tree", { 0, 5.8, 33.5 }, { 4.5, 8, 38.5 } },
    { "tv", "beside the television", { 0, 1.6, 18 }, { 2.6, 8, 32.5 } },
    { "sofa", "the sofa", { 13, 1.4, 22 }, { 17.6, 5, 33 } },
    { "armchair", "the armchair", { 7.6, 1.4, 35 }, { 12.4, 5, 39.4 } },
    { "coffee", "the coffee table", { 7, 1.5, 24.6 }, { 10.6, 2.6, 30.4 } },
    { "his_bed", "his bed", { 5.4, 1.8, 0 }, { 13.6, 5, 9.6 } },
    { "fridge", "the top of the fridge", { 52, 7, 17.8 }, { 56.2, 10, 22 } },
    { "desk", "his papers", { 34.2, 2.7, 0 }, { 43.4, 5, 4.1 } },
    { "crate", "the humming crate", { 42.4, 2.5, 8.8 }, { 46, 5, 12.8 } },
    { "bath", "the bathtub rim", { 20.5, 0.9, 0 }, { 31.2, 6, 13 } },
    { "table", "the kitchen table", { 32.2, 2.8, 26.7 }, { 40.8, 4.5, 31.9 } },
    { "counter", "the kitchen counter", { 53, 3.2, 22 }, { 56.2, 6.8, 40 } },
    { "sill", "a window sill", { 0, 2.4, 39 }, { 56, 5, 40.6 } },
    { "bookshelf", "the top of the bookshelf", { 2, 7, 17.5 }, { 13, 10.4, 20 } },
}

-- What stands near an edge, and may fall
P.props = {
    { "prop_mug", 7.75, 1.76, 26 }, { "prop_remote", 9.7, 1.76, 28.8, 20 }, { "prop_vase", 6.9, 3.4, 12.2 }, { "prop_glass", 39.9, 3.02, 30.9 },
    { "prop_pot", 33, 2.84, 39.6 }, { "prop_pot", 37.6, 2.84, 39.6 }, { "prop_book", 35.6, 2.84, 39.6, 80 }, { "prop_mug", 42.3, 3.02, 3.3 },
    { "prop_glass", 53.9, 3.64, 27.2 }, { "prop_book", 39.4, 3.02, 28.2, 60 }, { "prop_mug", 33.2, 3.02, 27.6 },
}
P.toys = { { "prop_yarn", 17.6, 0.4, 31.2 }, { "prop_ball", 30, 0.4, 25.5 } }

-- Where something to eat may lie in the morning (the first floor or furniture below each point)
P.treats = {
    { 8.6, 3, 27.4 }, { 36.4, 4, 29.4 }, { 54.4, 5, 30.5 }, { 42.2, 1, 6.4 }, { 3, 1, 10.4 }, { 53.6, 1, 12.6 }, { 3.2, 1, 15.6 }, { 24.4, 1, 9 },
    { 16.6, 1, 36.4 }, { 30, 1, 36.6 }, { 5.5, 1, 37 }, { 14.6, 4, 24.4 },
}

-- Where he walks: points, and which are joined
P.nodes = {
    BW = { 16.2, 8 }, BD = { 15.9, 11.5 }, H1 = { 15.9, 15.3 }, H2 = { 20.6, 15.3 }, L1 = { 21.6, 19.6 }, L2 = { 19.4, 22.2 }, L3 = { 12, 21.4 }, L4 = { 11.9, 27.5 },
    L5 = { 19.4, 31.3 }, M = { 29.3, 31.2 }, K0 = { 29.6, 22.6 }, K1 = { 42.8, 21.6 }, H3 = { 34.9, 15.7 }, S1 = { 34.9, 11 }, S2 = { 35.6, 8.2 }, H4 = { 42.6, 15.7 },
    H5 = { 50.6, 15.2 }, E1 = { 50.8, 3.4 }, K2 = { 44, 27 }, K3 = { 43.8, 34 }, K4 = { 51.4, 35.8 }, K5 = { 51.4, 29.6 }, K6 = { 48, 21.9 }, KT = { 42, 34 }, W = { 36, 37.3 },
}
P.links = "BW BD,BD H1,H1 H2,H2 L1,L1 L2,L2 L3,L3 L4,L2 L5,L5 M,M K0,K0 K1,H2 H3,H3 S1,S1 S2,H3 H4,H4 K1,H4 H5,H5 E1,K1 K2,K2 K3,K3 K4,K2 K5,K1 K6,K3 KT,KT W,K4 K5,K2 K6"

-- His day: from this hour he is at a point doing this. `seat` is where he sits or lies, after the walk.
P.day = {
    { 0, "bed", "BW", "sleep", seat = { 9.5, 5.6, y = 2.3, yaw = 90 } },
    { 6.9, "breakfast", "K6", "feed", seat = { 49.4, 19.4, yaw = 180 }, once = true },
    { 7.7, "coffee", "K5", "cook", yaw = 0 },
    { 8.4, "table", "KT", "sit", seat = { 38.4, 31.4, yaw = -90 }, mug = true },
    { 9.3, "work", "S2", "type", seat = { 38.9, 4.4, yaw = -90 } },
    { 11.2, "call", "S1", "phone", yaw = 90 },
    { 11.9, "work", "S2", "type", seat = { 38.9, 4.4, yaw = -90 } },
    { 13, "lunch", "K4", "cook", yaw = 0 },
    { 13.8, "table", "KT", "sit", seat = { 38.4, 31.4, yaw = -90 }, mug = true },
    { 14.7, "work", "S2", "type", seat = { 38.9, 4.4, yaw = -90 } },
    { 16.6, "door", "E1", "idle", yaw = -90 },
    { 17.3, "dinner_bowl", "K6", "feed", seat = { 49.4, 19.4, yaw = 180 }, once = true },
    { 18, "dinner", "K4", "cook", yaw = 0 },
    { 18.8, "table", "KT", "sit", seat = { 38.4, 31.4, yaw = -90 }, mug = true },
    { 19.7, "sofa", "L4", "sit", seat = { 13, 27.75, yaw = 180 }, lap = true },
    { 22.6, "bed", "BW", "sleep", seat = { 9.5, 5.6, y = 2.3, yaw = 90 } },
}

return P
