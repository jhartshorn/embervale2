extends RefCounted

const PROFILES := {
	"skirmisher": {
		"health": 55, "notice_range": 16.0, "night_notice_range": 21.0,
		"patrol_speed": 1.3, "pursuit_speed": 4.2, "local_speed": 2.8, "runs": true,
		"attack": "melee", "trigger": 1.85, "reach": 2.25, "damage": 2,
		"windup": 22, "recovery": 40, "warning": Color("ff8c38"),
	},
	"charger": {
		"health": 85, "notice_range": 11.0, "night_notice_range": 16.0,
		"patrol_speed": 1.0, "pursuit_speed": 3.0, "local_speed": 2.0, "runs": false,
		"attack": "melee", "trigger": 1.85, "reach": 2.25, "damage": 3,
		"windup": 32, "recovery": 40, "warning": Color("ff5042"),
	},
	"goblin": {
		"health": 39, "notice_range": 14.0, "night_notice_range": 19.0,
		"patrol_speed": 1.65, "pursuit_speed": 5.15, "local_speed": 4.6, "runs": true,
		"attack": "lunge", "trigger": 1.65, "reach": 2.05, "damage": 2,
		"windup": 19, "recovery": 34, "warning": Color("f9cf74"),
	},
	"ogre": {
		"health": 112, "notice_range": 11.0, "night_notice_range": 14.0,
		"patrol_speed": 0.85, "pursuit_speed": 2.15, "local_speed": 1.95, "runs": false,
		"attack": "slam", "trigger": 2.55, "reach": 3.0, "damage": 5,
		"windup": 54, "recovery": 74, "warning": Color("ff985d"),
	},
	"troll": {
		"health": 90, "notice_range": 12.0, "night_notice_range": 16.0,
		"patrol_speed": 1.05, "pursuit_speed": 2.75, "local_speed": 2.45, "runs": false,
		"attack": "melee", "trigger": 1.95, "reach": 2.4, "damage": 3,
		"windup": 33, "recovery": 44, "warning": Color("ffc577"),
	},
	"wraith": {
		"health": 52, "notice_range": 13.0, "night_notice_range": 17.0,
		"patrol_speed": 1.0, "pursuit_speed": 2.65, "local_speed": 2.5, "runs": false,
		"attack": "bolt", "trigger": 8.75, "reach": 9.3, "damage": 3,
		"windup": 48, "recovery": 76, "warning": Color("acd9ff"),
	},
}


static func for_kind(kind: String) -> Dictionary:
	return PROFILES.get(kind, PROFILES.skirmisher)
