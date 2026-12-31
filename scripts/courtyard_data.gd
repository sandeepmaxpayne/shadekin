# res://scripts/courtyard_data.gd
# Exact 3-chamber definitions matching the Shadow Soul 3D Courtyard prototype.
extends RefCounted
class_name CourtyardData

const LAMP_Y := 2.25
const LAMP_Z := 2.0
const WALL_Z := -4.0
const FLOOR_W := 9.6
const FLOOR_D := 7.6

static func get_rooms() -> Array[Dictionary]:
	return [
		{
			"id": 1,
			"kicker": "Chamber 01 of 03",
			"title": "The Warm Seam",
			"goal": "Tap the floor plate for Kira, then drag the Amber Lantern left so Umbra climbs onto the wall seal.",
			"kira_start": Vector3(-2.6, 0.0, 0.6),
			"lamp_start": -0.9,
			"sw_body": Vector3(-1.2, 0.0, -0.5),
			"sw_shadow": Vector3(1.9, 1.32, WALL_Z),
			"has_lure": false,
			"has_pillar": false,
			"has_glare": false,
			"has_echo": false,
			"enter_speaker": "UMBRA",
			"enter_text": "...Warm light. Pull me across the stone, not away from it.",
			"clear_speaker": "UMBRA",
			"clear_text": "The door heard us both.",
			"clear_body": "Umbra climbed straight up the 3D stone seam to unlock the Dawn Door."
		},
		{
			"id": 2,
			"kicker": "Chamber 02 of 03",
			"title": "The Two Switches",
			"goal": "Umbra stops to admire the teal Chime Lure! Drag the lure into the shaded alcove, then align both switches.",
			"kira_start": Vector3(-2.5, 0.0, 0.4),
			"lamp_start": -1.4,
			"sw_body": Vector3(-1.2, 0.0, -0.5),
			"sw_shadow": Vector3(2.15, 1.32, WALL_Z),
			"has_lure": true,
			"lure_start": Vector3(0.6, 0.36, -2.55),
			"safe_alcove": Vector3(-2.95, 0.0, -2.45),
			"has_pillar": false,
			"has_glare": false,
			"has_echo": false,
			"enter_speaker": "KIRA",
			"enter_text": "Hold the wall seal, Umbra—not the bell.",
			"clear_speaker": "UMBRA",
			"clear_text": "Thank you for letting me keep it close.",
			"clear_body": "By shelving the Chime Lure gently instead of yanking, Trust rose and Umbra cooperated willingly."
		},
		{
			"id": 3,
			"kicker": "Chamber 03 of 03",
			"title": "Moonwell Glare",
			"goal": "Cold moonlight sweeps the wall! Grab the Echo Chime if you dare, then hold both seals between sweeps.",
			"kira_start": Vector3(2.5, 0.0, 0.4),
			"lamp_start": 1.5,
			"sw_body": Vector3(1.2, 0.0, -0.65),
			"sw_shadow": Vector3(-1.95, 1.32, WALL_Z),
			"has_lure": false,
			"has_pillar": true,
			"pillar_pos": Vector3(-0.25, 1.55, -1.65),
			"pillar_size": Vector3(0.92, 3.1, 0.92),
			"has_glare": true,
			"glare_min_x": -3.2,
			"glare_max_x": 2.5,
			"glare_speed": 0.72,
			"glare_radius": 1.15,
			"has_echo": true,
			"echo_pos": Vector3(-2.9, 0.55, -0.5),
			"enter_speaker": "UMBRA",
			"enter_text": "Moon-blue burns... time the lamp with the stone pillar!",
			"clear_speaker": "UMBRA",
			"clear_text": "You waited for me. Look—dawn is coming back.",
			"clear_body": "The courtyard softens into golden morning. Your bond with Umbra shapes how the story ends."
		}
	]
