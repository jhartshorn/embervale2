extends RefCounted
## The valley runs on gameplay time. A moving front has the same position
## everywhere on a given date, including after a checkpoint reload.
const TICKS_PER_MINUTE := 60
const DAY := 1440
const START := 480 * TICKS_PER_MINUTE
const NAMES := {
	"clear": "Clear", "cloud": "Overcast", "mist": "Mist", "rain": "Rain",
	"storm": "Storm", "snow": "Snow", "dust": "Blowing sand",
}
# Westerlies cross the valley from the woods to the salt road. Weather
# patterns last several hours and meet different terrain as they travel.
const FRONTS := [
	"cloud", "rain", "cloud", "mist", "clear", "clear", "cloud", "rain",
	"storm", "rain", "clear", "cloud", "clear", "clear", "mist", "cloud",
	"clear", "mist", "rain", "cloud", "clear", "rain", "cloud", "clear",
	"clear", "mist", "cloud", "rain", "cloud", "storm", "rain", "cloud",
	"mist", "clear", "cloud", "storm", "rain", "clear", "cloud", "clear",
	"rain", "cloud", "mist", "clear", "cloud", "clear", "clear",
]


static func weather(minutes: float, point: Vector2, biome: String) -> String:
	var delay := point.x * 0.049 + point.y * 0.017 + sin(point.y * 0.003) * 12.0
	var front: String = FRONTS[posmod(floori((minutes - delay) / 90.0), FRONTS.size())]
	var hour := fposmod(minutes, DAY) / 60.0
	if biome == "desert":
		if front in ["rain", "storm"]: return "dust"
		if front == "mist": return "clear"
	if biome in ["ridge", "upland"] and front in ["rain", "storm"]: return "snow"
	if biome in ["mire", "lake", "basin"] and hour >= 4 and hour < 9 and front in ["clear", "cloud"]:
		return "mist"
	return front


static func daylight(minutes: float) -> float:
	var hour := fposmod(minutes, DAY) / 60.0
	return smoothstep(4.8, 7.25, hour) * (1.0 - smoothstep(17.7, 20.55, hour))


static func time_label(minutes: float) -> String:
	var clock := floori(minutes) % DAY
	return "%02d:%02d" % [clock / 60, clock % 60]


static func until(ticks: int, hour: int) -> int:
	if hour < 0: return ticks + 60 * TICKS_PER_MINUTE
	var length := DAY * TICKS_PER_MINUTE
	var morning := ticks - ticks % length
	var next := morning + hour * 60 * TICKS_PER_MINUTE
	return next if next > ticks else next + length
