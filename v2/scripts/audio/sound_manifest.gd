class_name SoundManifest
extends RefCounted
## tools/make_audio.py가 만든 소리 목록. 손으로 고치지 말고 스크립트를 다시 돌린다.

const SFX := {
	"step_grass": [
		"res://audio/sfx/step_grass_1.wav",
		"res://audio/sfx/step_grass_2.wav",
		"res://audio/sfx/step_grass_3.wav",
		"res://audio/sfx/step_grass_4.wav"
	],
	"step_leaves": [
		"res://audio/sfx/step_leaves_1.wav",
		"res://audio/sfx/step_leaves_2.wav",
		"res://audio/sfx/step_leaves_3.wav",
		"res://audio/sfx/step_leaves_4.wav"
	],
	"step_sand": [
		"res://audio/sfx/step_sand_1.wav",
		"res://audio/sfx/step_sand_2.wav",
		"res://audio/sfx/step_sand_3.wav",
		"res://audio/sfx/step_sand_4.wav"
	],
	"step_stone": [
		"res://audio/sfx/step_stone_1.wav",
		"res://audio/sfx/step_stone_2.wav",
		"res://audio/sfx/step_stone_3.wav",
		"res://audio/sfx/step_stone_4.wav"
	],
	"step_water": [
		"res://audio/sfx/step_water_1.wav",
		"res://audio/sfx/step_water_2.wav",
		"res://audio/sfx/step_water_3.wav",
		"res://audio/sfx/step_water_4.wav"
	],
	"swim": [
		"res://audio/sfx/swim_1.wav",
		"res://audio/sfx/swim_2.wav",
		"res://audio/sfx/swim_3.wav"
	],
	"jump": [
		"res://audio/sfx/jump.wav"
	],
	"equip": [
		"res://audio/sfx/equip_1.wav",
		"res://audio/sfx/equip_2.wav"
	],
	"swish": [
		"res://audio/sfx/swish_1.wav",
		"res://audio/sfx/swish_2.wav",
		"res://audio/sfx/swish_3.wav"
	],
	"punch": [
		"res://audio/sfx/punch_1.wav",
		"res://audio/sfx/punch_2.wav",
		"res://audio/sfx/punch_3.wav"
	],
	"thump": [
		"res://audio/sfx/thump_1.wav",
		"res://audio/sfx/thump_2.wav"
	],
	"hit": [
		"res://audio/sfx/hit_1.wav",
		"res://audio/sfx/hit_2.wav",
		"res://audio/sfx/hit_3.wav"
	],
	"chop_wood": [
		"res://audio/sfx/chop_wood_1.wav",
		"res://audio/sfx/chop_wood_2.wav",
		"res://audio/sfx/chop_wood_3.wav",
		"res://audio/sfx/chop_wood_4.wav"
	],
	"chop_log": [
		"res://audio/sfx/chop_log_1.wav",
		"res://audio/sfx/chop_log_2.wav",
		"res://audio/sfx/chop_log_3.wav"
	],
	"creak": [
		"res://audio/sfx/creak.wav"
	],
	"tree_fall": [
		"res://audio/sfx/tree_fall.wav"
	],
	"tree_crash": [
		"res://audio/sfx/tree_crash.wav"
	],
	"log_split": [
		"res://audio/sfx/log_split.wav"
	],
	"snap_branch": [
		"res://audio/sfx/snap_branch_1.wav",
		"res://audio/sfx/snap_branch_2.wav",
		"res://audio/sfx/snap_branch_3.wav"
	],
	"rustle": [
		"res://audio/sfx/rustle_1.wav",
		"res://audio/sfx/rustle_2.wav",
		"res://audio/sfx/rustle_3.wav"
	],
	"pickup": [
		"res://audio/sfx/pickup_1.wav",
		"res://audio/sfx/pickup_2.wav",
		"res://audio/sfx/pickup_3.wav"
	],
	"pickup_stick": [
		"res://audio/sfx/pickup_stick_1.wav",
		"res://audio/sfx/pickup_stick_2.wav",
		"res://audio/sfx/pickup_stick_3.wav"
	],
	"pickup_stone": [
		"res://audio/sfx/pickup_stone_1.wav",
		"res://audio/sfx/pickup_stone_2.wav",
		"res://audio/sfx/pickup_stone_3.wav"
	],
	"pickup_grass": [
		"res://audio/sfx/pickup_grass_1.wav",
		"res://audio/sfx/pickup_grass_2.wav",
		"res://audio/sfx/pickup_grass_3.wav"
	],
	"pick_berry": [
		"res://audio/sfx/pick_berry_1.wav",
		"res://audio/sfx/pick_berry_2.wav",
		"res://audio/sfx/pick_berry_3.wav"
	],
	"pickup_scrap": [
		"res://audio/sfx/pickup_scrap_1.wav",
		"res://audio/sfx/pickup_scrap_2.wav",
		"res://audio/sfx/pickup_scrap_3.wav"
	],
	"pickup_log": [
		"res://audio/sfx/pickup_log_1.wav",
		"res://audio/sfx/pickup_log_2.wav"
	],
	"pick_stone": [
		"res://audio/sfx/pick_stone_1.wav",
		"res://audio/sfx/pick_stone_2.wav",
		"res://audio/sfx/pick_stone_3.wav",
		"res://audio/sfx/pick_stone_4.wav"
	],
	"rock_break": [
		"res://audio/sfx/rock_break.wav"
	],
	"ouch": [
		"res://audio/sfx/ouch_1.wav",
		"res://audio/sfx/ouch_2.wav"
	],
	"feed": [
		"res://audio/sfx/feed_1.wav",
		"res://audio/sfx/feed_2.wav"
	],
	"feed_fire": [
		"res://audio/sfx/feed_fire_1.wav",
		"res://audio/sfx/feed_fire_2.wav"
	],
	"log_drop": [
		"res://audio/sfx/log_drop.wav"
	],
	"ignite": [
		"res://audio/sfx/ignite.wav"
	],
	"sizzle": [
		"res://audio/sfx/sizzle.wav"
	],
	"fire_out": [
		"res://audio/sfx/fire_out.wav"
	],
	"eat": [
		"res://audio/sfx/eat_1.wav",
		"res://audio/sfx/eat_2.wav",
		"res://audio/sfx/eat_3.wav"
	],
	"craft": [
		"res://audio/sfx/craft.wav"
	],
	"repair": [
		"res://audio/sfx/repair.wav"
	],
	"objective": [
		"res://audio/sfx/objective.wav"
	],
	"ui": [
		"res://audio/sfx/ui_1.wav",
		"res://audio/sfx/ui_2.wav"
	],
	"coin": [
		"res://audio/sfx/coin.wav"
	],
	"success": [
		"res://audio/sfx/success.wav"
	],
	"fail": [
		"res://audio/sfx/fail.wav"
	],
	"death": [
		"res://audio/sfx/death.wav"
	],
	"beacon": [
		"res://audio/sfx/beacon.wav"
	],
	"ending_chime": [
		"res://audio/sfx/ending_chime.wav"
	],
	"hurt": [
		"res://audio/sfx/hurt_1.wav",
		"res://audio/sfx/hurt_2.wav",
		"res://audio/sfx/hurt_3.wav"
	],
	"frost": [
		"res://audio/sfx/frost.wav"
	],
	"wraith_banish": [
		"res://audio/sfx/wraith_banish.wav"
	],
	"wraith_lunge": [
		"res://audio/sfx/wraith_lunge.wav"
	],
	"hurt_rabbit": [
		"res://audio/sfx/hurt_rabbit_1.wav",
		"res://audio/sfx/hurt_rabbit_2.wav"
	],
	"hurt_deer": [
		"res://audio/sfx/hurt_deer_1.wav",
		"res://audio/sfx/hurt_deer_2.wav"
	],
	"hurt_boar": [
		"res://audio/sfx/hurt_boar_1.wav",
		"res://audio/sfx/hurt_boar_2.wav"
	],
	"flee_rabbit": [
		"res://audio/sfx/flee_rabbit_1.wav",
		"res://audio/sfx/flee_rabbit_2.wav"
	],
	"flee_deer": [
		"res://audio/sfx/flee_deer_1.wav",
		"res://audio/sfx/flee_deer_2.wav"
	],
	"flee_boar": [
		"res://audio/sfx/flee_boar.wav"
	],
	"boar_snort": [
		"res://audio/sfx/boar_snort_1.wav",
		"res://audio/sfx/boar_snort_2.wav"
	],
	"boar_charge": [
		"res://audio/sfx/boar_charge.wav"
	],
	"wings_crow": [
		"res://audio/sfx/wings_crow.wav"
	],
	"wings_duck": [
		"res://audio/sfx/wings_duck.wav"
	],
	"bird_hit": [
		"res://audio/sfx/bird_hit.wav"
	],
	"spear_hit": [
		"res://audio/sfx/spear_hit_1.wav",
		"res://audio/sfx/spear_hit_2.wav"
	],
	"spear_thunk": [
		"res://audio/sfx/spear_thunk_1.wav",
		"res://audio/sfx/spear_thunk_2.wav"
	],
	"spear_stick": [
		"res://audio/sfx/spear_stick_1.wav",
		"res://audio/sfx/spear_stick_2.wav"
	],
	"throw": [
		"res://audio/sfx/throw_1.wav",
		"res://audio/sfx/throw_2.wav"
	],
	"plop": [
		"res://audio/sfx/plop_1.wav",
		"res://audio/sfx/plop_2.wav"
	],
	"splash": [
		"res://audio/sfx/splash_1.wav",
		"res://audio/sfx/splash_2.wav"
	],
	"gunshot": [
		"res://audio/sfx/gunshot_1.wav",
		"res://audio/sfx/gunshot_2.wav"
	],
	"reload": [
		"res://audio/sfx/reload.wav"
	],
	"gun_ready": [
		"res://audio/sfx/gun_ready.wav"
	],
	"ricochet": [
		"res://audio/sfx/ricochet_1.wav",
		"res://audio/sfx/ricochet_2.wav"
	],
	"torch_whoosh": [
		"res://audio/sfx/torch_whoosh_1.wav",
		"res://audio/sfx/torch_whoosh_2.wav"
	],
	"engine_start": [
		"res://audio/sfx/engine_start_1.wav",
		"res://audio/sfx/engine_start_2.wav"
	],
	"thud": [
		"res://audio/sfx/thud_1.wav",
		"res://audio/sfx/thud_2.wav"
	],
	"door": [
		"res://audio/sfx/door.wav"
	],
	"whoosh": [
		"res://audio/sfx/whoosh.wav"
	],
	"thunder": [
		"res://audio/sfx/thunder_1.wav",
		"res://audio/sfx/thunder_2.wav",
		"res://audio/sfx/thunder_3.wav"
	],
	"bellows": [
		"res://audio/sfx/bellows_1.wav",
		"res://audio/sfx/bellows_2.wav"
	],
	"tap": [
		"res://audio/sfx/tap_1.wav",
		"res://audio/sfx/tap_2.wav",
		"res://audio/sfx/tap_3.wav"
	],
	"chop": [
		"res://audio/sfx/chop_1.wav",
		"res://audio/sfx/chop_2.wav"
	],
	"step": [
		"res://audio/sfx/step_1.wav",
		"res://audio/sfx/step_2.wav",
		"res://audio/sfx/step_3.wav"
	],
	"hurt_badger": [
		"res://audio/sfx/hurt_badger_1.wav",
		"res://audio/sfx/hurt_badger_2.wav"
	],
	"flee_badger": [
		"res://audio/sfx/flee_badger.wav"
	],
	"badger_growl": [
		"res://audio/sfx/badger_growl_1.wav",
		"res://audio/sfx/badger_growl_2.wav"
	],
	"badger_bite": [
		"res://audio/sfx/badger_bite_1.wav",
		"res://audio/sfx/badger_bite_2.wav"
	],
	"hurt_turtle": [
		"res://audio/sfx/hurt_turtle.wav"
	],
	"flee_turtle": [
		"res://audio/sfx/flee_turtle.wav"
	],
	"curl_turtle": [
		"res://audio/sfx/curl_turtle.wav"
	],
	"curl_armadillo": [
		"res://audio/sfx/curl_armadillo.wav"
	],
	"hurt_horse": [
		"res://audio/sfx/hurt_horse_1.wav",
		"res://audio/sfx/hurt_horse_2.wav"
	],
	"flee_horse": [
		"res://audio/sfx/flee_horse_1.wav",
		"res://audio/sfx/flee_horse_2.wav"
	],
	"hurt_elephant": [
		"res://audio/sfx/hurt_elephant_1.wav",
		"res://audio/sfx/hurt_elephant_2.wav"
	],
	"flee_elephant": [
		"res://audio/sfx/flee_elephant.wav"
	],
	"hurt_armadillo": [
		"res://audio/sfx/hurt_armadillo.wav"
	],
	"flee_armadillo": [
		"res://audio/sfx/flee_armadillo.wav"
	],
	"wings_magpie": [
		"res://audio/sfx/wings_magpie.wav"
	],
	"magpie_swoop": [
		"res://audio/sfx/magpie_swoop_1.wav",
		"res://audio/sfx/magpie_swoop_2.wav"
	],
	"wings_eagle": [
		"res://audio/sfx/wings_eagle.wav"
	],
	"eagle_cry": [
		"res://audio/sfx/eagle_cry_1.wav",
		"res://audio/sfx/eagle_cry_2.wav"
	],
	"door_open": [
		"res://audio/sfx/door_open.wav"
	],
	"door_close": [
		"res://audio/sfx/door_close.wav"
	],
	"build": [
		"res://audio/sfx/build_1.wav",
		"res://audio/sfx/build_2.wav"
	],
	"till": [
		"res://audio/sfx/till_1.wav",
		"res://audio/sfx/till_2.wav"
	],
	"plant": [
		"res://audio/sfx/plant_1.wav",
		"res://audio/sfx/plant_2.wav"
	],
	"harvest": [
		"res://audio/sfx/harvest_1.wav",
		"res://audio/sfx/harvest_2.wav"
	],
	"chat": [
		"res://audio/sfx/chat.wav"
	],
	"big_splash": [
		"res://audio/sfx/big_splash.wav"
	]
}

const LOOPS := {
	"wind": "res://audio/sfx/loop_wind.wav",
	"gust": "res://audio/sfx/loop_gust.wav",
	"rain": "res://audio/sfx/loop_rain.wav",
	"night": "res://audio/sfx/loop_night.wav",
	"crackle": "res://audio/sfx/loop_crackle.wav",
	"whisper": "res://audio/sfx/loop_whisper.wav",
	"ash_hiss": "res://audio/sfx/loop_ash_hiss.wav",
	"heartbeat": "res://audio/sfx/loop_heartbeat.wav",
	"engine_car": "res://audio/sfx/loop_engine_car.wav",
	"engine_boat": "res://audio/sfx/loop_engine_boat.wav",
	"engine_plane": "res://audio/sfx/loop_engine_plane.wav"
}

const MUSIC := {
	"title": "res://audio/music/title.ogg",
	"forest": "res://audio/music/forest.ogg",
	"night": "res://audio/music/night.ogg",
	"campfire": "res://audio/music/campfire.ogg",
	"desert": "res://audio/music/desert.ogg",
	"ending": "res://audio/music/ending.ogg"
}
