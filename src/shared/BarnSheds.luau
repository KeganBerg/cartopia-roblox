--!strict
-- The barn finds' hidden old sheds (shared/BarnFinds), worked out from the world by
-- tools/barnfinds/sheds.luau: don't edit by hand, run `luau tools/barnfinds/sheds.luau >
-- src/shared/BarnSheds.luau` again (before the sheds' clearings are in shared/Landscape, or remove
-- them first: the trees it counts must still be there). Ids are saved: never rename one.
-- { id, x, y (the floor's level: the ground's highest point under it), low (its lowest), z, yaw
-- (the doors face the nearest road: the shed's -Z), trees (round it, when it was worked out) }

return {
	{ id = "shed1", x = 400, y = 60.2, low = 56.4, z = 4180, yaw = -0.26, trees = 30 },
	{ id = "shed2", x = -2810, y = 32, low = 29, z = 3820, yaw = 2.881, trees = 7 },
	{ id = "shed3", x = -1130, y = 21.7, low = 18, z = 3730, yaw = 2.882, trees = 7 },
	{ id = "shed4", x = 4420, y = 36, low = 33.2, z = 2380, yaw = 0, trees = 7 },
	{ id = "shed5", x = -3800, y = 45.4, low = 43.8, z = 550, yaw = 1.815, trees = 6 },
	{ id = "shed6", x = -4160, y = 33.6, low = 30.8, z = -2360, yaw = -1.379, trees = 5 },
	{ id = "shed7", x = -3650, y = 40.2, low = 37.5, z = -4160, yaw = -2.657, trees = 5 },
	{ id = "shed8", x = -4190, y = 34.4, low = 30.8, z = 2950, yaw = -1.787, trees = 5 },
	{ id = "shed9", x = -3800, y = 37.4, low = 34.2, z = 1810, yaw = 1.426, trees = 5 },
	{ id = "shed10", x = -410, y = 50.1, low = 47, z = 4360, yaw = 0.613, trees = 5 },
	{ id = "shed11", x = 1450, y = 31.2, low = 29.7, z = -3800, yaw = 0.239, trees = 5 },
	{ id = "shed12", x = 1600, y = 24, low = 22.1, z = 4090, yaw = 0.094, trees = 5 },
}
