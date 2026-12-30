extends RefCounted




const PRESETS: = [
	["constantinople", "Constantinople", "europe_province", -15973.5, 3820.8], 
	["forest_of_sorrow", "Forest of Sorrow", "europe_province", -18334.8, 4061.1], 
	["garden_of_gods", "Garden of Gods", "europe_province", -18033.75, 2267.1], 
	["pond_ruins", "Pond Ruins", "samarkand_province", -11932.35, 2886.9], 
	["cleopatras_gate", "Cleopatra's Gate", "samarkand_province", -9791.7, 2865.15], 
	["samarkand", "Samarkand", "samarkand_province", -7735.35, 4247.7], 
	["ong_habitat", "Ong Habitat", "samarkand_province", -7781.4, 3165], 
	["huns_garrison", "Huns Garrison", "samarkand_province", -6230.25, 3675.9], 
	["niya_ruins", "Niya Ruins", "hotan_province", -1823.25, 3482.4], 
	["downfall_desert", "Downfall Desert", "hotan_province", -1052.4, 2581.05], 
	["temple_of_abundance", "Temple of Abundance", "hotan_province", 147.6, 3292.65], 
	["hotan", "Hotan", "hotan_province", 188.25, 12.45], 
	["grassland_road", "Grassland Road", "hotan_province", 681.75, 1310.55], 
	["ishade_crossroads", "Ishade Crossroads", "hotan_province", -1214.4, -1032.9], 
	["ancient_ruins", "Ancient Ruins", "hotan_province", -2363.55, -509.25], 
	["spider_forest", "Spider Forest", "hotan_province", -3267.15, 301.95], 
	["kyatwee_den", "Kya-Twee Den", "donwhang_province", 4082.25, -136.35], 
	["tarim_basin", "Tarim Basin", "donwhang_province", 3485.25, 688.05], 
	["donwhang", "Donwhang", "donwhang_province", 5329.8, 3093.15], 
	["old_land_of_huns", "Old Land of the Huns", "donwhang_province", 6739.8, 3308.1], 
	["jangan", "Jangan", "jangan_province", 9653.25, 1609.8], 
	["southern_plains", "Southern Plains", "jangan_province", 10157.1, 877.5], 
	["bandit_stronghold", "Bandit Stronghold", "jangan_province", 7315.65, 144.9], 
]


static func nearest(zone: String, x: float, z: float) -> Array:
	var best: Array = []
	var bd: = INF
	for p in PRESETS:
		if str(p[2]) != zone:
			continue
		var d: = Vector2(float(p[3]) - x, float(p[4]) - z).length()
		if d < bd:
			bd = d
			best = p
	return best
