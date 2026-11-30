extends "res://tests/test_case.gd"

const Sounds := preload("res://scripts/autoload/sounds.gd")


func test_every_sound_loads() -> void:
	for sound: StringName in Sounds.SOUNDS:
		var stream := load(Sounds.SOUNDS[sound]) as AudioStream
		assert_true(stream != null, "%s loads" % sound)
		if stream != null:
			var length := stream.get_length()
			assert_true(length > 0.0 and length < 2.0, "%s lasts %.2fs" % [sound, length])
