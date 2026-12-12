extends RefCounted

# World coordinates are metres, with north along negative z. Road triples
# give x, altitude and z. Entries shared by two roads are exact junctions.
const BOUNDS := Rect2(-3072, -4352, 6144, 5120)
const LAKE_CENTRE := Vector2(70, -1830)
const LAKE_RADII := Vector2(550, 630)
const LAKE_HEIGHT := 52.0
const REEDHARBOR_BAY := Vector2(638, -1462)
const BAY_RADII := Vector2(420, 185)
const PERIMETER_WIDTH := 235.0
const HEADWORKS_POINT := Vector2(460, -3260)
const HEADWORKS_TERRACE := Vector4(545, -3205, 245, 163)
const BIOMES := ["hearth", "ridge", "basin", "coast", "forest", "hills", "plains", "mire",
	"desert", "lake", "upland"]
const REGION_NAMES := ["Hearth Vale", "Ashspine Range", "Fane Basin", "Saltwind Coast", "Larchglass Forest",
	"Bracken Hills", "Windward Plains", "Saltfen Mire", "Saffron Desert", "Stillmere", "Highwater Uplands"]
const COLOURS := [
	Color("6d8259"), Color("91856e"), Color("7d8964"), Color("8c956d"), Color("405e49"),
	Color("998755"), Color("a4a76e"), Color("597465"), Color("cda674"), Color("71918b"), Color("777e83"),
]
const BIOME_PATCHES := [
	Vector4(-1880, -865, 1110, 670), Vector4(-1610, -1520, 1150, 660),
	Vector4(-1720, -2540, 1300, 1150), Vector4(-1020, 177, 795, 670),
	Vector4(2340, -1760, 1180, 1510), Vector4(280, -1740, 1230, 1070),
	Vector4(300, -3340, 2100, 1200),
]

const LANDMARKS := [
	{"id": "mirecross", "title": "Mirecross", "point": Vector2(-1024, 180), "kind": "settlement", "biome": "mire"},
	{"id": "briarstead", "title": "Briarstead", "point": Vector2(-1750, -900), "kind": "settlement", "biome": "forest"},
	{"id": "brackenfold", "title": "Brackenfold", "point": Vector2(-1600, -1540), "kind": "settlement", "biome": "hills"},
	{"id": "windmere", "title": "Windmere", "point": Vector2(-1300, -2520), "kind": "settlement", "biome": "plains"},
	{"id": "glasswell", "title": "Glasswell", "point": Vector2(2090, -1990), "kind": "settlement", "biome": "desert"},
	{"id": "dunewatch", "title": "Dunewatch", "point": Vector2(2550, -1050), "kind": "settlement", "biome": "desert"},
	{"id": "reedharbor", "title": "Reedharbor", "point": Vector2(920, -1300), "kind": "settlement", "biome": "lake"},
	{"id": "highwater", "title": "Highwater", "point": Vector2(610, -2970), "kind": "settlement", "biome": "upland"},
	{"id": "headworks", "title": "Highwater Headworks", "point": HEADWORKS_POINT, "kind": "quest", "biome": "upland"},
	{"id": "sea_gate", "title": "Tidewatch Sea Gate", "point": Vector2(697, 137), "kind": "quest", "biome": "coast"},
	{"id": "saltfen_causeway", "title": "Saltfen Causeway", "point": Vector2(-570, 288), "kind": "discovery", "biome": "mire"},
	{"id": "larchglass_grove", "title": "Larchglass Grove", "point": Vector2(-2110, -1200), "kind": "discovery", "biome": "forest"},
	{"id": "bellwether", "title": "Bellwether Tor", "point": Vector2(-2030, -2230), "kind": "discovery", "biome": "plains"},
	{"id": "broken_sundial", "title": "Broken Sundial", "point": Vector2(2310, -2370), "kind": "discovery", "biome": "desert"},
	{"id": "stillmere_outlook", "title": "Stillmere Outlook", "point": Vector2(-560, -1820), "kind": "discovery", "biome": "lake"},
	{"id": "thornapple", "title": "Thornapple Press", "point": Vector2(-193, 204), "kind": "discovery", "biome": "hearth", "clearing": 18.0},
	{"id": "orra", "title": "Orra’s Cloister", "point": Vector2(-352, 5), "kind": "discovery", "biome": "hearth", "clearing": 18.0},
	{"id": "mosslight", "title": "Mosslight Kilns", "point": Vector2(-1400, -389), "kind": "discovery", "biome": "forest", "clearing": 18.0},
	{"id": "hewn_pine", "title": "Hewn Pine Camp", "point": Vector2(-1300, -965), "kind": "settlement", "biome": "forest", "clearing": 18.0},
	{"id": "rainvault", "title": "Rainvault Aqueduct", "point": Vector2(-1180, -1210), "kind": "discovery", "biome": "hills", "clearing": 18.0},
	{"id": "gullfire", "title": "Gullfire Beacon", "point": Vector2(1530, 303), "kind": "discovery", "biome": "coast", "clearing": 18.0},
	{"id": "sunspoke", "title": "Sunspoke Court", "point": Vector2(1870, -395), "kind": "settlement", "biome": "desert", "clearing": 18.0},
	{"id": "prism_quarry", "title": "Prism Quarry", "point": Vector2(1910, -730), "kind": "discovery", "biome": "desert", "clearing": 18.0},
	{"id": "cloudfold", "title": "Cloudfold", "point": Vector2(-735, -2980), "kind": "discovery", "biome": "upland", "clearing": 18.0},
	{"id": "star_ring", "title": "The Star Ring", "point": Vector2(110, -2810), "kind": "discovery", "biome": "upland", "clearing": 18.0},
]

const PADS := [
	Vector4(-1024, 180, 12, 21), Vector4(-1750, -900, 60, 21), Vector4(-1600, -1540, 114, 21),
	Vector4(-1300, -2520, 69, 21), Vector4(2090, -1990, 64, 21), Vector4(2550, -1050, 53, 21),
	Vector4(920, -1300, 57, 21), Vector4(610, -2970, 126, 21), Vector4(460, -3260, 229, 18),
	Vector4(697, 137, 5.65, 7), Vector4(-570, 288, 17, 12), Vector4(-2110, -1200, 76, 12),
	Vector4(-2030, -2230, 82, 12), Vector4(2310, -2370, 93, 12), Vector4(-560, -1820, 95, 12),
	Vector4(-1400, -389, 45, 18), Vector4(-1300, -965, 62, 18), Vector4(-1180, -1210, 80, 18),
	Vector4(1530, 303, 5, 13), Vector4(1870, -395, 65, 18), Vector4(1910, -730, 72, 18),
	Vector4(-735, -2980, 96, 18), Vector4(110, -2810, 108, 18),
]

const ROADS := [
	# Western forest road, from the end of the Alder Hollow road.
	[Vector3(-501, 51, -425), Vector3(-605, 55, -480), Vector3(-720, 67, -540),
		Vector3(-844, 83, -610), Vector3(-985, 75, -623), Vector3(-1110, 68, -680),
		Vector3(-1280, 51, -720), Vector3(-1450, 51, -805), Vector3(-1610, 58, -820),
		Vector3(-1750, 60, -900)],
	# Lowland route, from the hearth road to Mirecross.
	[Vector3(-355, 30, 200), Vector3(-468, 29, 220), Vector3(-570, 17, 288),
		Vector3(-715, 11, 330), Vector3(-825, 10, 295), Vector3(-920, 11, 220),
		Vector3(-1024, 12, 180)],
	[Vector3(-1024, 12, 180), Vector3(-1080, 18, 55), Vector3(-1090, 24, -110),
		Vector3(-1210, 35, -250), Vector3(-1330, 41, -337),
		Vector3(-1400, 45, -389), Vector3(-1520, 54, -520),
		Vector3(-1690, 62, -688), Vector3(-1750, 60, -900)],
	# A lower and upper route through Larchglass.
	[Vector3(-1750, 60, -900), Vector3(-1870, 70, -986), Vector3(-1910, 75, -1125),
		Vector3(-1840, 92, -1270), Vector3(-1680, 104, -1370), Vector3(-1600, 114, -1540)],
	[Vector3(-1910, 75, -1125), Vector3(-2030, 70, -1135), Vector3(-2110, 76, -1200),
		Vector3(-2180, 83, -1330), Vector3(-2060, 115, -1460), Vector3(-1820, 123, -1520),
		Vector3(-1600, 114, -1540)],
	# The old sheep road across the Bracken Hills and Windward Plains.
	[Vector3(-1600, 114, -1540), Vector3(-1710, 129, -1670), Vector3(-1840, 116, -1830),
		Vector3(-1870, 100, -1940), Vector3(-1950, 90, -2065), Vector3(-2030, 82, -2230),
		Vector3(-1860, 74, -2375), Vector3(-1710, 64, -2370), Vector3(-1490, 62, -2455),
		Vector3(-1300, 69, -2520)],
	# Western shore of Stillmere.
	[Vector3(-1600, 114, -1540), Vector3(-1405, 112, -1490), Vector3(-1270, 100, -1430),
		Vector3(-1060, 82, -1450), Vector3(-874, 78, -1510), Vector3(-690, 75, -1480),
		Vector3(-560, 73, -1528), Vector3(-572, 85, -1695), Vector3(-560, 95, -1820),
		Vector3(-580, 74, -2000), Vector3(-480, 69, -2170), Vector3(-448, 68, -2300),
		Vector3(-352, 64, -2475), Vector3(-400, 64, -2600), Vector3(-620, 69, -2650),
		Vector3(-840, 78, -2620), Vector3(-1070, 72, -2560), Vector3(-1300, 69, -2520)],
	# Northern approach to the high waterworks.
	[Vector3(-1300, 69, -2520), Vector3(-1060, 76, -2770), Vector3(-940, 83, -2900),
		Vector3(-792, 96, -2980),
		Vector3(-735, 96, -2980), Vector3(-678, 96, -2980), Vector3(-540, 100, -2880), Vector3(-336, 96, -2790),
		Vector3(-148, 94, -2750),
		Vector3(57, 108, -2810), Vector3(110, 108, -2810), Vector3(163, 108, -2810),
		Vector3(302, 119, -2860),
		Vector3(610, 126, -2970)],
	[Vector3(610, 126, -2970), Vector3(635, 129, -2994), Vector3(694, 145, -3070),
		Vector3(681, 165, -3147), Vector3(622, 178, -3190), Vector3(550, 201, -3207),
		Vector3(504, 223, -3240), Vector3(460, 229, -3260)],
	# Reedharbor's lakeside turn and the road up to Highwater.
	[Vector3(610, 126, -2970), Vector3(774, 115, -2850), Vector3(845, 94, -2670),
		Vector3(815, 73, -2475), Vector3(795, 59, -2290), Vector3(873, 59, -2110),
		Vector3(905, 59, -1950), Vector3(1010, 63, -1765), Vector3(1035, 62, -1580),
		Vector3(945, 60, -1420), Vector3(920, 57, -1300)],
	[Vector3(899, 77, -331), Vector3(968, 83, -451), Vector3(1000, 86, -650),
		Vector3(935, 72, -768), Vector3(1015, 94, -911), Vector3(1055, 81, -1060),
		Vector3(979, 65, -1190), Vector3(920, 57, -1300)],
	# The stone dam road runs below Stillmere before joining the western circuit.
	[Vector3(-690, 75, -1480), Vector3(-520, 67, -1350), Vector3(-380, 60, -1240),
		Vector3(-180, 55, -1200), Vector3(40, 55, -1165), Vector3(288, 55, -1190),
		Vector3(466, 58, -1130), Vector3(690, 58, -1234), Vector3(920, 57, -1300)],
	# Main desert pass and the old salt route around the dunes.
	[Vector3(920, 57, -1300), Vector3(1098, 68, -1310), Vector3(1280, 105, -1205),
		Vector3(1435, 137, -1195), Vector3(1560, 120, -1320), Vector3(1717, 87, -1500),
		Vector3(1880, 74, -1690), Vector3(1957, 81, -1805), Vector3(2090, 64, -1990)],
	[Vector3(2090, 64, -1990), Vector3(2230, 71, -2100), Vector3(2310, 93, -2370),
		Vector3(2495, 88, -2240), Vector3(2592, 73, -1960), Vector3(2670, 68, -1695),
		Vector3(2630, 68, -1420), Vector3(2475, 57, -1265), Vector3(2550, 53, -1050)],
	[Vector3(2550, 53, -1050), Vector3(2390, 64, -995), Vector3(2190, 73, -975),
		Vector3(2010, 81, -1018), Vector3(1870, 93, -1083), Vector3(1668, 103, -1103),
		Vector3(1510, 130, -1115), Vector3(1435, 137, -1195)],
	# Coastal trade road around the headlands.
	[Vector3(880, 18, 116), Vector3(1000, 23, 131), Vector3(1095, 36, 145),
		Vector3(1258, 47, 146), Vector3(1435, 54, 112), Vector3(1580, 65, 41),
		Vector3(1750, 63, -41), Vector3(1944, 48, -102), Vector3(2100, 49, -240),
		Vector3(2260, 46, -370), Vector3(2440, 59, -470), Vector3(2500, 55, -600),
		Vector3(2465, 59, -813), Vector3(2550, 53, -1050)],
	[Vector3(680, 6.2, 128), Vector3(688, 6.15, 133), Vector3(697, 5.65, 137)],
	# Orchard lane climbs the low saddle between the Saltfen and Alder roads.
	[Vector3(-298, 26, 169), Vector3(-340, 16, 98), Vector3(-352, 10, 50),
		Vector3(-352, 10, 5), Vector3(-352, 10, -36), Vector3(-339, 24, -95),
		Vector3(-324, 32, -163), Vector3(-291, 35, -244)],
	# The tiled watercourse. Join the kiln road, forest crossing and dam.
	[Vector3(-1330, 41, -337), Vector3(-1308, 47, -465), Vector3(-1255, 49, -587),
		Vector3(-1280, 51, -720)],
	[Vector3(-1280, 51, -720), Vector3(-1320, 58, -817), Vector3(-1300, 62, -916),
		Vector3(-1300, 62, -965), Vector3(-1300, 62, -1010), Vector3(-1246, 71, -1098),
		Vector3(-1180, 80, -1160), Vector3(-1180, 80, -1210), Vector3(-1180, 80, -1260),
		Vector3(-1115, 83, -1346), Vector3(-1060, 82, -1450)],
	# A low branch reaches the lighthouse between the two coastal headlands.
	[Vector3(1435, 54, 112), Vector3(1422, 37, 195), Vector3(1444, 18, 270),
		Vector3(1486, 7, 303), Vector3(1530, 5, 303), Vector3(1570, 6, 303),
		Vector3(1610, 21, 238), Vector3(1639, 37, 138), Vector3(1684, 51, 51),
		Vector3(1750, 63, -41)],
	# Supply route on the east side of the Saffron ridge.
	[Vector3(1944, 48, -102), Vector3(1900, 54, -214), Vector3(1870, 65, -338),
		Vector3(1870, 65, -395), Vector3(1870, 65, -450), Vector3(1926, 69, -560),
		Vector3(1910, 72, -671), Vector3(1910, 72, -730), Vector3(1910, 72, -785),
		Vector3(1968, 77, -890), Vector3(2010, 81, -1018)],
]

# The Saffron ridge divides the eastern dunes, with a single carved saddle
# on the Reedharbor road. Other ridges provide broken sightlines.
const RANGES := [
	[Vector4(1430, -3550, 162, 140), Vector4(1360, -2780, 172, 156),
		Vector4(1470, -2170, 184, 141), Vector4(1430, -1750, 131, 109),
		Vector4(1490, -1410, 146, 115), Vector4(1435, -1195, 55, 80),
		Vector4(1450, -1010, 115, 116), Vector4(1470, -740, 152, 123),
		Vector4(1610, -430, 125, 108), Vector4(1645, -225, 96, 93)],
	[Vector4(-2430, -1760, 69, 139), Vector4(-2230, -1660, 85, 154),
		Vector4(-1995, -1620, 92, 130), Vector4(-1770, -1580, 73, 94),
		Vector4(-1510, -1594, 82, 82), Vector4(-1340, -1500, 61, 99)],
	[Vector4(55, -3890, 187, 190), Vector4(365, -3660, 181, 157),
		Vector4(635, -3515, 153, 135), Vector4(868, -3345, 138, 96),
		Vector4(1010, -3100, 100, 91), Vector4(1070, -2840, 88, 85)],
	[Vector4(1960, -1370, 48, 101), Vector4(2110, -1550, 76, 110),
		Vector4(2290, -1645, 104, 119), Vector4(2430, -1770, 84, 101)],
]

# These are low salt pans and flooded peat hollows, separated by the
# Mirecross road rather than all forming one open body of water.
const MIRE_POOLS := [
	Vector4(-560, 355, 155, 74), Vector4(-695, 249, 118, 49), Vector4(-842, 198, 104, 62),
	Vector4(-1072, 278, 156, 80), Vector4(-1240, 146, 108, 91), Vector4(-981, 45, 122, 74),
	Vector4(-873, 395, 135, 57),
]
const MIRE_WATER_HEIGHT := 4.0
