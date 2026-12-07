extends SceneTree

const DIRECTOR := preload("res://scripts/audio/music_director.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var music := root.get_node("MusicDirector")
	_check(music.get_script() == DIRECTOR, "Production autoload is installed")
	var bus := AudioServer.get_bus_index(&"Ambience")
	var reverb := AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb
	var original := Vector3(reverb.room_size, reverb.damping, reverb.wet)
	var events := AudioServer.get_bus_effect(AudioServer.get_bus_index(&"Events"), 0) as AudioEffectReverb
	var event_room := events.room_size
	for zone in DIRECTOR.ZONES:
		music.set_zone(zone, 0.0)
		var family: StringName = DIRECTOR.ZONES[zone][0]
		var player := music._banks.get(family) as AudioStreamPlayer
		if family == &"":
			_check(music._banks.is_empty(), "Night 1 still belongs to OfficeAmbience")
			continue
		var streams := player.stream as AudioStreamSynchronized if player != null else null
		_check(streams != null and player.bus == &"Music", "%s selects a Music bank" % zone)
		if streams == null:
			continue
		var valid := true
		var length := streams.get_sync_stream(0).get_length()
		for i in streams.stream_count:
			var wav := streams.get_sync_stream(i) as AudioStreamWAV
			valid = valid and wav.loop_mode == AudioStreamWAV.LOOP_FORWARD
			if streams.stream_count > 1:
				valid = valid and wav.mix_rate == 44100 and wav.loop_end == roundi(length * 44100)
		_check(valid, "%s has the authored forward loops and sample-matched pairs" % zone)

	music.set_zone(&"TOWN_DAY_STREET", 0.0)
	music.advance(7.25)
	var street_player: AudioStreamPlayer = music._banks[&"town"]
	var position: float = music._position[&"town"]
	music.set_zone(&"TOWN_INTERIOR", 1.5)
	music.advance(0.75)
	_check(music._mix[&"town"].y < -3.5 and music._mix[&"town"].y > -48.0,
		"Indoor fade has an audible midpoint")
	music.advance(0.75)
	_check(music._banks[&"town"] == street_player and music._position[&"town"] > position + 1.49,
		"Indoors retains the same running bank and phase")
	_check(is_equal_approx(music._mix[&"town"].y, -48.0), "Full recedes indoors")
	music.set_zone(&"TOWN_DAY_STREET", 1.5)
	music.advance(1.5)
	_check(music._banks[&"town"] == street_player and absf(music._mix[&"town"].y - (-3.5)) < 0.01,
		"Full returns on the same clock")

	var campaign := root.get_node("CampaignState") as CampaignStateStore
	campaign.day_index = 2
	var office := load("res://scenes/office/m1_office.tscn").instantiate() as M1OfficeController
	root.add_child(office)
	await process_frame
	await process_frame
	office.get_node("IntroCard").skip_immediately()
	office.get_node("ShiftArrival").skip_immediately()
	office.shift_director.set_process(false)
	music.refresh_scene(office)
	music.advance(3.0)
	var night: AudioStreamPlayer = music._banks[&"wire"]
	var sync := night.stream as AudioStreamSynchronized
	_check(music.zone == &"OFFICE_NIGHT_2" and sync.get_sync_stream_volume(1) < -70.0,
		"Night 2 starts with a quiet wire and no pressure stem")
	var dread := (office.get_node("OfficeAmbience") as OfficeAmbience).dread_music_player
	_check(dread != null and not dread.playing, "Night 2 does not also play the Night 1 bed")
	var tension := office.get_node("TensionDirector") as TensionDirector
	tension.menace = 0.98
	music.refresh_scene(office)
	music.advance(0.2)
	_check(sync.get_sync_stream_volume(1) > -13.0, "High menace brings up the pressure stem")
	var gain := sync.get_sync_stream_volume(0)
	office.document_viewer.open_document("case_notebook", "Notebook", "Entry")
	music.refresh_scene(office)
	music.advance(0.225)
	_check(is_equal_approx(sync.get_sync_stream_volume(0), gain - 3.0), "Notebook ducks halfway in 225 ms")
	music.advance(0.225)
	_check(is_equal_approx(sync.get_sync_stream_volume(0), gain - 6.0), "Notebook ducks the score by 6 dB")
	office.document_viewer.close_document()
	office.document_viewer._finish_put_down()
	music.refresh_scene(office)
	music.advance(0.45)
	_check(is_equal_approx(sync.get_sync_stream_volume(0), gain), "Putting down the document restores focus gain")
	var session := office.session_controller
	var scheduler := session.scheduler
	scheduler.auto_process = false
	office.shift_director.enabled = false
	session.set_process(false)
	session.allow_key_start = true
	var critical := preload("res://data/scenarios/m1_scenario_3_core_hook.tres") as TelegraphScenarioData
	session.load_scenario(critical)
	_check(session.start_transmission(), "Critical fixture starts a real transmission")
	_check(is_equal_approx(sync.get_sync_stream_volume(0), gain - 10.0), "First MARK already has -10 dB score duck")
	var gate := office.get_node("FairnessGate") as FairnessGate
	gate.advance(0.12)
	_check(is_equal_approx(gate.get_duck_db(), -20.0), "FairnessGate adds its independent critical duck")
	campaign.day_index = 3
	music.refresh_scene(office)
	music.advance(2.1)
	_check(music._banks[&"wire"] == night and is_equal_approx(sync.get_sync_stream_volume(1), -18.0),
		"Night 3 shares the running wire bank and remains ducked")
	scheduler.advance_time(scheduler.get_total_duration_seconds() + 0.01)
	music.advance(0.7)
	_check(is_equal_approx(sync.get_sync_stream_volume(1), -8.0), "End of wire restores Night 3 level")
	_check(is_equal_approx(reverb.wet, 0.08), "Office profile applies only to room buses")
	_check(is_equal_approx(events.room_size, event_room), "Events keeps its separate reverb")
	_check_room_factory(music, reverb)
	var plain := Node.new()
	root.add_child(plain)
	music.refresh_scene(plain)
	music.advance(1.5)
	_check(Vector3(reverb.room_size, reverb.damping, reverb.wet).is_equal_approx(original),
		"Leaving profiled rooms restores the exact defaults")
	_check(music._banks.is_empty(), "Retired banks leave no playing children")
	plain.free()
	office.queue_free()
	await process_frame
	quit(int(failures != 0))

func _check_room_factory(music: Node, effect: AudioEffectReverb) -> void:
	music.set_zone(&"CHAPEL", 0.0)
	_check(Vector3(effect.room_size, effect.damping, effect.wet).is_equal_approx(Vector3(0.68, 0.44, 0.26)),
		"Chapel uses the wooden nave profile")
	music.set_zone(&"SALOON", 0.0)
	_check(Vector3(effect.room_size, effect.damping, effect.wet).is_equal_approx(Vector3(0.46, 0.56, 0.18)),
		"Saloon restores the shallower room profile")

func _check(ok: bool, message: String) -> void:
	print(("PASS: " if ok else "FAIL: ") + message)
	failures += int(not ok)
