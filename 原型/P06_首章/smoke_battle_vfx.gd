extends RefCounted

const WARMUP_FRAMES := 90
const SAMPLE_FRAMES := 600
const BURST_STEPS := 4
const CUTIN := "技能特写演出"
const REDUCED := "低动态"
const SAVED_FILES := ["save.json", "save.json.bak", "ledger.json", "save.json.finale_retry.json"]


static func run(app, mode: String, baseline: bool, readback: bool) -> Dictionary:
	if DisplayServer.get_name() == "headless" or RenderingServer.get_video_adapter_name().is_empty():
		return {"failure": "A GPU window is required"}
	if not await _wait_idle(app) or app.view.get("phase") != "BATTLE":
		return {"failure": "A valid active battle save is required"}
	if mode == "performance":
		return await _performance(app, baseline, readback)
	if mode == "events":
		return await _events(app, readback)
	return await _settings(app, mode == "settings-cold")


static func _performance(app, baseline: bool, readback: bool) -> Dictionary:
	var board_view: SubViewport = app.board.stage.viewport_3d
	var report := {"adapter": RenderingServer.get_video_adapter_name(),
		"graphics_api": RenderingServer.get_video_adapter_api_version(),
		"adapter_type": RenderingServer.get_video_adapter_type(),
		"max_fps": Engine.max_fps,
		"vsync": DisplayServer.window_get_vsync_mode(),
		"region": app.view.region, "encounter": app.view.battle_view.encounter,
		"window_px": [app.get_window().size.x, app.get_window().size.y],
		"board_px": [board_view.size.x, board_view.size.y], "warmup_frames": WARMUP_FRAMES,
		"failure": ""}
	var before := _authority(app)
	var root_rid: RID = app.get_viewport().get_viewport_rid()
	var board_rid := board_view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(root_rid, true)
	RenderingServer.viewport_set_measure_render_time(board_rid, true)
	for _frame in WARMUP_FRAMES:
		await RenderingServer.frame_post_draw
	var regular := await _sample(app, board_view, false, baseline)
	var after_regular := _authority(app)
	var burst := await _sample(app, board_view, true, baseline)
	RenderingServer.viewport_set_measure_render_time(root_rid, false)
	RenderingServer.viewport_set_measure_render_time(board_rid, false)
	report.merge({"regular": regular, "burst": burst, "before": before, "after_regular": after_regular,
		"after_burst": _authority(app), "render_profile": null if baseline else app.board.stage.get("battle_render_profile_active")})
	if before != after_regular:
		report.failure = "Rendering changed the saved campaign or playback state"
	elif not regular.failure.is_empty() or not burst.failure.is_empty():
		report.failure = regular.failure + burst.failure
	elif burst.receipts.size() != BURST_STEPS:
		report.failure = "Live burst did not complete all %d real steps" % BURST_STEPS
	elif not baseline and burst.vfx_peak == 0:
		report.failure = "Live burst displayed no battle VFX"
	if readback and report.failure.is_empty():
		# A separate step provides an active-effect image without adding GPU
		# readback stalls to either performance sample.
		if not app.client.submit("step", []) or not await _wait_idle(app):
			report.failure = "GPU readback step failed"
			return report
		await app.get_tree().create_timer(0.12).timeout
		if not await _capture(app, "battle"):
			report.failure = "GPU viewport readback failed"
		else:
			report["capture_source"] = "private-desktop GPU viewport readback"
			report["capture_tick"] = app.view.get("battle_view", {}).get("tick", -1)
			if not baseline:
				report["capture_effects"] = app.board.battle_vfx.debug_state().active
	return report


static func _sample(app, board_view: SubViewport, burst: bool, baseline: bool) -> Dictionary:
	var root_rid: RID = app.get_viewport().get_viewport_rid()
	var board_rid := board_view.get_viewport_rid()
	var samples := []
	var receipts := []
	var event_types := {}
	var vfx_peak := 0
	var failure := ""
	var version: int = app.client.frame.state_version
	var pending_step := false
	var starting_tick: int = app.view.battle_view.tick
	var start := Time.get_ticks_usec()
	var prior := start
	var next_step := start
	for _frame in SAMPLE_FRAMES:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		var phase: String = app.view.get("phase", "")
		samples.append([now - prior,
			board_view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
			RenderingServer.viewport_get_measured_render_time_cpu(board_rid),
			RenderingServer.viewport_get_measured_render_time_gpu(board_rid),
			RenderingServer.viewport_get_measured_render_time_cpu(root_rid),
			RenderingServer.viewport_get_measured_render_time_gpu(root_rid),
			board_view.render_target_update_mode, phase])
		prior = now
		if not burst or not failure.is_empty():
			continue
		if app.client.blocked:
			failure = "Runtime stopped during the burst"
			continue
		if not baseline and (_frame % 4 == 0 or pending_step):
			var effects = app.board.get("battle_vfx")
			if effects != null:
				vfx_peak = maxi(vfx_peak, effects.debug_state().active.size())
		if pending_step and not app.client.busy:
			var row: Dictionary = app.client.frame
			if int(row.state_version) != version + 1:
				failure = "A burst step did not commit exactly one version"
				continue
			version += 1
			pending_step = false
			var battle: Dictionary = app.view.get("battle_view", {})
			var tick := int(battle.get("tick", -1))
			receipts.append({"version": version, "digest": row.state_digest, "tick": tick, "phase": phase})
			for event: Dictionary in battle.get("events", []):
				if int(event.get("tick", -1)) == tick:
					var event_type := str(event.type)
					event_types[event_type] = event_types.get(event_type, 0) + 1
			var delay: Vector2 = app.BATTLE_DELAYS[app._battle_pace]
			next_step = now + int((delay.y if app._new_warning else delay.x) * 1000000.0)
		if not pending_step and receipts.size() < BURST_STEPS and phase == "BATTLE" and now >= next_step \
				and not app.client.busy and app.view.get("battle_memory", {}).is_empty():
			pending_step = app.client.submit("step", [])
			if not pending_step:
				failure = "Battle action was rejected before sending"
	if not await _wait_idle(app):
		failure = "Incomplete authority request at end of sampling"
	if pending_step and failure.is_empty():
		var row: Dictionary = app.client.frame
		if int(row.state_version) != version + 1:
			failure = "Final burst step did not commit exactly one version"
		else:
			receipts.append({"version": row.state_version, "digest": row.state_digest,
				"tick": app.view.get("battle_view", {}).get("tick", -1), "phase": app.view.get("phase", "")})
	return {"columns": ["frame_usec", "board_draw_calls", "total_draw_calls", "board_cpu_ms",
		"board_gpu_ms", "root_cpu_ms", "root_gpu_ms", "board_update_mode", "phase"],
		"samples": samples, "starting_tick": starting_tick, "receipts": receipts,
		"events": event_types, "vfx_peak": vfx_peak, "failure": failure}


static func _authority(app) -> Dictionary:
	return {"version": app.client.frame.state_version, "digest": app.client.frame.state_digest,
		"receipt_views": app.client.views_in_receipts, "snapshot_requests": app.client.snapshot_requests,
		"saved_files": _saved_files(app), "pending": app.client.pending.duplicate(true),
		"pace": app._battle_pace, "timer_stopped": app._battle_timer.is_stopped(),
		"running": app._playback_running}


static func _saved_files(app) -> Dictionary:
	var slot: String = app.data_dir.path_join("runs").path_join(app.case_name)
	return _files_at(slot)


static func _files_at(slot: String) -> Dictionary:
	var hashes := {}
	for name: String in SAVED_FILES:
		var path := slot.path_join(name)
		hashes[name] = FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	return hashes


static func _wait_idle(app) -> bool:
	var deadline := Time.get_ticks_msec() + 15000
	while app.client.busy and Time.get_ticks_msec() < deadline:
		await app.get_tree().process_frame
	return not app.client.busy and not app.client.blocked and not app.client.frame.is_empty()


static func _capture(app, name: String) -> bool:
	await RenderingServer.frame_post_draw
	var image: Image = app.get_viewport().get_texture().get_image()
	return image != null and not image.is_empty() and image.save_png(app.data_dir.path_join("gpu-viewport-%s.png" % name)) == OK


static func _events(app, readback: bool) -> Dictionary:
	var effects = app.board.get("battle_vfx")
	var cutin = app.board.get("cutin")
	if effects == null or cutin == null:
		return {"failure": "Battle VFX or skill cut-in is missing from the real board"}
	var before := _authority(app)
	var loaded: Dictionary = effects.debug_state()
	var loaded_presentation := _presentation_hashes(app)
	var snapshot: Dictionary = app.view.battle_view
	var report := {"encounter": snapshot.encounter, "loaded_tick": snapshot.tick,
		"loaded_events": snapshot.events.size(), "loaded_effects": loaded, "steps": [],
		"cue_types": {}, "cutins": [], "captures": [], "peak_batches": 0, "failure": ""}
	if not _quiet(loaded) or not cutin.current().is_empty():
		return _fail(report, "Opening a signed battle save replayed its events")
	app._refresh(app.client.frame)
	app._render()
	await app.get_tree().process_frame
	if _authority(app) != before or loaded_presentation != _presentation_hashes(app) \
			or not _quiet(effects.debug_state()) or not cutin.current().is_empty():
		return _fail(report, "Repeating a loaded snapshot changed playback, storage or effects")
	var cutoff_error := _cutin_policy(app)
	if not cutoff_error.is_empty():
		return _fail(report, cutoff_error)
	report["cutin_policy"] = {"excluded": ["soldier", "mercenary", "generic skillbook", "copied move", "non-release"],
		"independent_actor_cooldowns": true, "beats_14_and_15_checked": true, "battle_reset": true,
		"checked_lines": ["H01-A", "H01-B", "H03-A", "H03-B", "H06-A", "H06-B", "MG01-A", "MG01-B", "MG01-C"]}
	var reduced := "--reduced-vfx" in OS.get_cmdline_user_args()
	if reduced:
		if not _open_settings(app) or not _press(app, REDUCED):
			return _fail(report, "Missing reduced-motion settings control")
		_close_settings(app)
	if bool(effects.debug_state().reduced) != reduced or _authority(app) != before:
		return _fail(report, "Setting reduced motion changed campaign or failed to configure the board")
	report["reduced_motion"] = reduced
	var limit := 24
	for option in OS.get_cmdline_user_args():
		if option.begins_with("--vfx-steps="):
			limit = int(option.get_slice("=", 1))
	for _step in limit:
		if app.view.get("phase") != "BATTLE" or not app.view.get("battle_memory", {}).is_empty():
			break
		var old_version: int = app.client.frame.state_version
		var old_state: Dictionary = effects.debug_state()
		if not _press(app, "step") or not await _wait_idle(app) or int(app.client.frame.state_version) != old_version + 1:
			return _fail(report, "Single-step control did not commit exactly one battle beat")
		if app.view.get("phase") != "BATTLE":
			report["terminal_phase"] = app.view.get("phase", "")
			break
		var row: Dictionary = app.client.frame
		var committed := _authority(app)
		var presentation := _presentation_hashes(app)
		snapshot = app.view.battle_view
		var live: Dictionary = effects.debug_state()
		var popup: Dictionary = cutin.current()
		var cues := _added_counts(old_state.counts, live.counts)
		var sources := _effect_sources(snapshot)
		var current_events: Array = snapshot.events.filter(func(event): return int(event.tick) == int(snapshot.tick))
		report.steps.append({"tick": snapshot.tick, "version": row.state_version, "digest": row.state_digest,
			"event_ids": current_events.map(func(event): return event.event_id), "effect_counts": cues,
			"expected_sources": sources, "cutin": _popup_record(popup)})
		if int(live.tick) != int(snapshot.tick) or live.battle_id != snapshot.id:
			return _fail(report, "Board effects did not advance with the accepted battle receipt")
		for kind: String in sources:
			if int(cues.get(kind, 0)) <= 0:
				return _fail(report, "Authoritative %s event did not trigger a matching effect at tick %s" % [kind, snapshot.tick])
		for kind: String in cues:
			report.cue_types[kind] = report.cue_types.get(kind, 0) + cues[kind]
		if reduced and (not popup.is_empty() or live.has_hold):
			return _fail(report, "Reduced motion produced a skill close-up or hit hold")
		if not popup.is_empty() and int(popup.tick) == int(snapshot.tick):
			if not current_events.any(func(event): return event.type == "release" and event.actor == popup.actor and event.move == popup.move):
				return _fail(report, "Cut-in was not tied to a real release from this receipt")
			report.cutins.append(_popup_record(popup))
			if readback and "cutin" not in report.captures:
				await app.get_tree().create_timer(0.15).timeout
				if not await _capture(app, "cutin"):
					return _fail(report, "Failed to save cut-in GPU viewport readback")
				report.captures.append("cutin")
		if readback and not live.active.is_empty() and "effects" not in report.captures:
			await app.get_tree().create_timer(0.12).timeout
			if not await _capture(app, "effects"):
				return _fail(report, "Failed to save VFX GPU viewport readback")
			report.captures.append("effects")
		app._refresh(row)
		app._render()
		await app.get_tree().process_frame
		var refreshed: Dictionary = effects.debug_state()
		if live.counts != refreshed.counts or _authority(app) != committed or _presentation_hashes(app) != presentation:
			return _fail(report, "Repeating a committed receipt replayed cues or changed authority/playback")
		# Watch actual renderer frames before requesting the next game beat.
		var sample_until := Time.get_ticks_msec() + 320
		while Time.get_ticks_msec() < sample_until:
			await RenderingServer.frame_post_draw
			var visual: Dictionary = effects.debug_state()
			report.peak_batches = maxi(int(report.peak_batches), int(visual.batch_count))
			if reduced and (visual.has_hold or not cutin.current().is_empty()):
				return _fail(report, "Reduced-motion presentation drew a hit hold or close-up")
			if visual.batch_count > 1:
				return _fail(report, "Two or more transient geometry batches were drawn")
	if report.steps.is_empty() or report.cue_types.is_empty():
		return _fail(report, "Fixture did not produce an observable receipt and battle effects")
	if report.peak_batches != 1:
		return _fail(report, "Live cues never produced a visible effect batch after a receipt")
	if report.has("terminal_phase"):
		var settled_by := Time.get_ticks_msec() + 5000
		while not str(effects.debug_state().battle_id).is_empty() and Time.get_ticks_msec() < settled_by:
			await app.get_tree().process_frame
		if not str(effects.debug_state().battle_id).is_empty() or not cutin.current().is_empty():
			return _fail(report, "Leaving live combat retained cues or the skill cut-in")
	var slot: String = app.data_dir.path_join("runs").path_join(app.case_name)
	var files := _files_at(slot)
	app._return_to_menu()
	var deadline := Time.get_ticks_msec() + 5000
	while not app._main_menu and Time.get_ticks_msec() < deadline:
		await app.get_tree().process_frame
	var menu_vfx: Dictionary = effects.debug_state()
	var menu_cutin: Dictionary = cutin.current()
	report["menu"] = {"shown": app._main_menu, "slot_hashes_unchanged": _files_at(slot) == files,
		"effects": menu_vfx, "cutin": _popup_record(menu_cutin)}
	if not report.menu.shown:
		return _fail(report, "The actual return action did not display the main menu")
	if not report.menu.slot_hashes_unchanged:
		return _fail(report, "Returning to the main menu wrote campaign files")
	if not _quiet(menu_vfx) or not str(menu_vfx.battle_id).is_empty() or not menu_cutin.is_empty():
		return _fail(report, "The main menu retained a battle effect scope or cut-in")
	if not report.captures.is_empty():
		report["capture_source"] = "private-desktop GPU viewport readback"
	return report


static func _effect_sources(snapshot: Dictionary) -> Dictionary:
	var expected := {}
	for event: Dictionary in snapshot.events:
		if int(event.tick) != int(snapshot.tick):
			continue
		if event.type == "hit":
			if int(event.get("actual_hp_damage", 0)) > 0:
				expected["hit"] = event.event_id
			if int(event.get("absorbed", 0)) > 0:
				expected["shield_absorb"] = event.event_id
		elif event.type == "heal" and int(event.get("effective", 0)) > 0:
			expected["heal"] = event.event_id
		elif event.type in ["shared_shield", "private_shield", "boss_private_shield"] \
				and int(event.get("amount", 0)) > 0:
			expected["shield_create"] = event.event_id
	return expected


static func _cutin_policy(app) -> String:
	# Isolated presenter input covers boundary cases that signed campaigns
	# do not necessarily generate. No synthetic event enters the live board.
	var probe: Control = app.board.cutin.get_script().new()
	app.add_child(probe)
	var cases := [
		["a", 30, "hero", "H01-A", "release", false, ""],
		["a", 31, "soldier", "S01-A", "release", true, ""],
		["a", 32, "mercenary", "M01-A", "release", true, ""],
		["a", 33, "hero", "SK-SB-X01", "release", true, ""],
		["a", 34, "hero", "H03-A", "release", true, ""],
		["a", 35, "hero", "H01-A", "windup", true, ""],
		["a", 36, "hero", "H01-A", "release", true, "H01-A"],
		["a", 36, "hero", "H01-A", "release", true, ""],
		["a", 35, "hero", "H01-A", "release", true, ""],
		["a", 37, "second-hero", "H01-A", "release", true, "H01-A"],
		["a", 50, "hero", "H01-B", "release", true, ""],
		["a", 51, "hero", "H01-B", "release", true, "H01-B"],
		["b", 0, "hero", "H01-A", "release", false, ""],
		["b", 1, "hero", "H01-A", "release", true, "H01-A"],
		["b", 2, "general", "DEMON-A", "release", true, "DEMON-A"],
		["b", 3, "healer", "H03-A", "release", true, "H03-A"],
		["b", 4, "mage", "H06-A", "release", true, "H06-A"],
		["b", 5, "ado", "MG01-A", "release", true, "MG01-A"],
		["b", 18, "healer", "H03-B", "release", true, "H03-B"],
		["b", 19, "mage", "H06-B", "release", true, "H06-B"],
		["b", 20, "ado", "MG01-B", "release", true, "MG01-B"],
		["b", 35, "ado", "MG01-C", "release", true, "MG01-C"],
	]
	var actors := [{"id": "hero", "kind": "H01", "side": "player"},
		{"id": "second-hero", "kind": "H01", "side": "player"},
		{"id": "soldier", "kind": "S01", "side": "player"},
		{"id": "mercenary", "kind": "M01", "side": "player"},
		{"id": "healer", "kind": "H03", "side": "player"},
		{"id": "mage", "kind": "H06", "side": "player"},
		{"id": "ado", "kind": "MG01", "side": "enemy"},
		{"id": "general", "kind": "DEMON", "side": "enemy"}]
	var lines := {"H01-A": "都往后靠！", "H01-B": "给我打住！", "H03-A": "忍一下。", "H03-B": "别闭眼。",
		"H06-A": "别动。", "H06-B": "落点到了。", "MG01-A": "先过我这面盾再说！",
		"MG01-B": "盾还在，墙还没塌。", "MG01-C": "号令已经吹完。"}
	var failure := ""
	for test: Array in cases:
		probe.observe({"id": test[0], "tick": test[1], "actors": actors,
			"events": [{"type": test[4], "actor": test[2], "move": test[3], "tick": test[1]}]}, test[5])
		var current: Dictionary = probe.current()
		if current.get("move", "") != test[6] or probe.visible != (not str(test[6]).is_empty()) \
				or not current.is_empty() and (current.actor != test[2] or current.tick != test[1]):
			failure = "Cut-in eligibility, cooldown, or battle reset failed for %s" % [test]
			break
		if lines.has(test[6]) and current.get("line") != lines[test[6]]:
			failure = "Cut-in line differs for %s" % test[6]
			break
		probe.clear()
	probe.queue_free()
	return failure


static func _settings(app, cold: bool) -> Dictionary:
	var before := _authority(app)
	var presentation := _presentation_hashes(app)
	var report := {"cold_start": cold, "failure": ""}
	var effects = app.board.get("battle_vfx")
	var cutin = app.board.get("cutin")
	if effects == null or cutin == null:
		return _fail(report, "Battle VFX or skill cut-in is missing from the real board")
	var file := ConfigFile.new()
	var path: String = app.data_dir.path_join("display.cfg")
	var status := file.load(path)
	if app.settings.get(CUTIN) != not cold or app.settings.get(REDUCED) != cold \
			or cutin.get("_enabled") != not cold or effects.debug_state().reduced != cold:
		return _fail(report, "Battle VFX preferences did not start with the expected values")
	if cold and (status != OK or file.get_value("presentation", CUTIN, null) != false \
			or file.get_value("presentation", REDUCED, null) != true):
		return _fail(report, "Second process did not read the VFX preferences from display.cfg")
	if not cold and status != ERR_FILE_NOT_FOUND:
		return _fail(report, "Default settings probe requires a fresh display.cfg")
	if not _open_settings(app) or not app.command_buttons.has(CUTIN) or not app.command_buttons.has(REDUCED):
		return _fail(report, "The in-battle settings menu lacks the VFX preferences")
	if cold:
		if not _press(app, "settings-reset") or not app.settings[CUTIN] or app.settings[REDUCED]:
			return _fail(report, "Restore Defaults did not restore the VFX preferences")
	else:
		if not _press(app, CUTIN) or app.settings[CUTIN]:
			return _fail(report, "Skill cut-in button failed to apply its preference")
		_close_settings(app)
		if cutin.get("_enabled") or effects.debug_state().reduced:
			return _fail(report, "Turning off skill cut-ins did not preserve regular board effects")
		if not _open_settings(app) or not _press(app, REDUCED) or not app.settings[REDUCED]:
			return _fail(report, "Settings buttons failed to apply the VFX preferences immediately")
	_close_settings(app)
	if cutin.get("_enabled") != cold or effects.debug_state().reduced != not cold:
		return _fail(report, "Settings did not immediately reach the live VFX presenters")
	if file.load(path) != OK or file.get_value("presentation", CUTIN, null) != cold \
			or file.get_value("presentation", REDUCED, null) != not cold:
		return _fail(report, "Preferences did not persist in display.cfg")
	if before != _authority(app) or presentation != _presentation_hashes(app):
		return _fail(report, "Settings changed campaign files, receipt state, or battle playback")
	report["display_cfg"] = {CUTIN: app.settings[CUTIN], REDUCED: app.settings[REDUCED]}
	report["authority_unchanged"] = true
	return report


static func _open_settings(app) -> bool:
	app._open_battle_menu()
	return _press(app, "field-settings") and app.settings_open


static func _close_settings(app) -> void:
	app._close_settings()
	app._close_battle_menu()


static func _press(app, key: String) -> bool:
	var button: Button = app.command_buttons.get(key)
	if button == null or not button.is_visible_in_tree() or button.disabled:
		return false
	button.pressed.emit()
	return true


static func _quiet(state: Dictionary) -> bool:
	return state.active.is_empty() and not state.has_hold and not state.counts.values().any(func(count): return int(count) > 0)


static func _added_counts(before: Dictionary, after: Dictionary) -> Dictionary:
	var added := {}
	for kind: String in after:
		var count := int(after[kind]) - int(before.get(kind, 0))
		if count > 0:
			added[kind] = count
	return added


static func _popup_record(popup: Dictionary) -> Dictionary:
	if popup.is_empty():
		return {}
	return {"actor": popup.actor, "kind": popup.kind, "move": popup.move, "tick": popup.tick,
		"character": popup.character, "skill": popup.skill, "line": popup.line}


static func _presentation_hashes(app) -> Array[String]:
	return [JSON.stringify(app.client.frame).sha256_text(), JSON.stringify(app.view).sha256_text()]


static func _fail(report: Dictionary, message: String) -> Dictionary:
	report.failure = message
	return report
