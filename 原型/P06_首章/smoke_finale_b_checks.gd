extends RefCounted

const ADMIN_PLACEMENTS := {
	"perfect": ["INIT-S01-A 3 1", "N-0001 4 0", "HERO-H08 8 1", "HERO-H11 2 -3", "HERO-H10 6 -3", "HERO-H06 2 -1"],
	"imperfect": ["INIT-S01-A 6 1", "INIT-S03-A 2 -3", "N-0001 4 0", "HERO-H08 8 1", "HERO-H10 6 -3", "HERO-H06 2 -1"],
}
const SAVED_FILES := ["save.json", "save.json.bak", "save.json.finale_retry.json", "ledger.json"]


static func run(smoke) -> bool:
	var branch := ""
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--finale-b="):
			branch = arg.trim_prefix("--finale-b=")
	if not ADMIN_PLACEMENTS.has(branch):
		return _fail(smoke, "Use --finale-b=perfect or --finale-b=imperfect with its matching legal checkpoint")
	if not await smoke._wait_ready():
		return false
	var cold := "--finale-b-reopen" in args
	var app: Control = smoke.app
	var slot: String = app.data_dir.path_join("runs").path_join(app.case_name)
	var baseline_path: String = app.data_dir.path_join("%s.finale-b-%s.sealed.json" % [app.case_name, branch])
	if FileAccess.file_exists(baseline_path) != cold:
		return _fail(smoke, "Expected a fresh route or its own cold-open evidence: " + baseline_path)
	var initial := _state(app)
	var initial_ledger := _ledger(slot)
	if initial_ledger.is_empty() or int(initial_ledger.version) != int(initial.version):
		return _fail(smoke, "The initial B checkpoint and ledger disagree on the save version")
	if cold:
		if app.client.snapshot_requests != 1 or app.client.views_in_receipts != 0 \
				or app.client.battle_boards_reused != 0 or not app.client.pending.is_empty():
			return _fail(smoke, "Cold opening must load one snapshot without a command receipt or pending request")
	elif not await _play_route(smoke, branch):
		return false
	var sealed := _state(app)
	var snapshots: int = app.client.snapshot_requests
	var receipts: int = app.client.views_in_receipts
	if not await _read_ending(smoke, branch):
		return false
	if _state(app) != sealed or app.client.snapshot_requests != snapshots or app.client.views_in_receipts != receipts \
			or not app.client.pending.is_empty() or app.client.busy or app.client.blocked:
		return _fail(smoke, "Reading the B ending, archive or letters changed the sealed state or contacted the sidecar")
	var saved := _persistence(smoke, slot, sealed, branch)
	if saved.is_empty():
		return false
	var epoch: String = app.client.frame.get("connection_epoch", "")
	if epoch.is_empty():
		return _fail(smoke, "The game did not identify the live connection")
	var invariants := {"initial": initial, "sealed": sealed, "cold": cold, "snapshot_requests": snapshots,
		"inline_receipts": receipts, "commits": smoke.steps.size(), "epoch": epoch, "persistence": saved}
	if cold:
		var baseline: Variant = JSON.parse_string(FileAccess.get_file_as_string(baseline_path))
		if not baseline is Dictionary or baseline.get("epoch", "") in ["", epoch]:
			return _fail(smoke, "Cold opening did not provide a different sidecar connection from the original play")
		if smoke.steps.size() != 0 or initial != sealed or JSON.stringify(saved) != baseline.get("persistence") \
				or JSON.stringify(sealed) != baseline.get("state"):
			return _fail(smoke, "Cold opening changed a save, backup, retry checkpoint, ledger, ending or request count")
	else:
		var commands: int = smoke.steps.size()
		if commands == 0 or int(sealed.version) != int(initial.version) + commands \
				or int(saved.ledger.committed) != int(initial_ledger.committed) + commands \
				or saved.ledger.rejected != initial_ledger.rejected:
			return _fail(smoke, "The B route did not record exactly one committed write per player action")
		var baseline := FileAccess.open(baseline_path, FileAccess.WRITE)
		if baseline == null:
			return _fail(smoke, "Could not record B ending evidence for cold reopening: " + baseline_path)
		baseline.store_string(JSON.stringify({"epoch": epoch, "state": JSON.stringify(sealed),
			"persistence": JSON.stringify(saved)}))
		baseline.close()
	smoke.side_checks["finale_b"] = invariants
	await smoke._capture("ending-" + branch)
	return true


static func _play_route(smoke, branch: String) -> bool:
	var app: Control = smoke.app
	var prepared: Dictionary = app.view.get("finale", {})
	var phase: String = app.view.get("phase", "")
	var legal_phase := phase == "TOWN" or (branch == "perfect" and phase == "FINAL_CHOICE")
	if not legal_phase or prepared.get("route") != "B" \
			or not prepared.get("agla_carried", false) or not prepared.get("ending", {}).is_empty() \
			or not prepared.get("reports", []).is_empty():
		return _fail(smoke, "B %s needs a matching unsealed Agla checkpoint" % branch)
	if phase == "TOWN":
		if not await smoke._ado_tab("finale") or not await smoke._press("finale-executor") \
				or not await smoke._command("finale executor N-0001"):
			return false
		var executor: Dictionary = app.view.finale.executor
		if executor.get("selected", {}).get("id") != "N-0001" or not executor.get("explicit", false):
			return _fail(smoke, "Preparation did not save the player-selected executor")
		if not await smoke._command("finale enter CONFIRM"):
			return false
	if app.view.phase != "FINAL_CHOICE" or app.view.finale.stage != "IDENTITY" \
			or app.command_buttons.has("step"):
		return _fail(smoke, "B route bypassed the identity choice")
	if not await smoke._command("finale choice KEEP_SELF") or not await _fight(smoke, "BATTLE-DEMON", "FINAL_REGROUP"):
		return false
	return await _admin_route(smoke, branch)


static func _admin_route(smoke, branch: String) -> bool:
	var app: Control = smoke.app
	var demon: Dictionary = app.view.finale.reports[0]
	for placement: String in ADMIN_PLACEMENTS[branch]:
		var parts := placement.split(" ")
		var command := "finale place " + placement
		if not await smoke._press("member-" + parts[0]) \
				or not await smoke._press_cell("cell-%s-%s" % [parts[1], parts[2]], command) \
				or not await smoke._command(command):
			return false
	if not await smoke._command("finale fight CONFIRM"):
		return false
	if int(app.view.get("battle_view", {}).get("tick", -1)) != int(demon.tick):
		return _fail(smoke, "Administrator battle reset the demon battle clock")
	return await _fight(smoke, "BATTLE-ADMIN", "FINISHED")


static func _fight(smoke, encounter: String, target_phase: String) -> bool:
	var app: Control = smoke.app
	var board: Dictionary = app.view.get("battle_view", {})
	var flee: Button = app.command_buttons.get("flee CONFIRM")
	if app.view.get("phase") != "BATTLE" or board.get("encounter") != encounter \
			or app.board.coordinate_map.is_empty() or (flee != null and flee.is_visible_in_tree()):
		return _fail(smoke, "B route did not open its no-retreat battle: " + encounter)
	var formatting := false
	var connected := false
	for _beat in range(320):
		if not await smoke._command("step"):
			return false
		var finale: Dictionary = app.view.finale
		if app.view.phase != "BATTLE":
			var reports: Array = finale.reports
			var expected_count := 1 if encounter == "BATTLE-DEMON" else 2
			if app.view.phase != target_phase or reports.size() != expected_count \
					or reports.back().encounter_id != encounter or reports.back().result != "VICTORY":
				return _fail(smoke, "B route did not win %s (phase %s, reports %s)" % [encounter, app.view.phase, reports])
			if encounter == "BATTLE-ADMIN" and (not formatting or not connected):
				return _fail(smoke, "Administrator victory did not show formatting and completed interface progress")
			var next_control := "finale fight CONFIRM" if target_phase == "FINAL_REGROUP" else "ending-archive"
			if not await smoke._wait_until(func():
				var button: Button = app.command_buttons.get(next_control)
				return not app._is_battle_finishing() and button != null and button.is_visible_in_tree(), 8000):
				return _fail(smoke, "The %s victory presentation never handed off to %s" % [encounter, target_phase])
			return true
		if encounter == "BATTLE-ADMIN":
			var remaining: Variant = finale.get("countdown")
			var progress := int(finale.get("interface_progress", -1))
			var required := int(finale.get("interface_required", -1))
			var hud: Label = app._battle_rescue
			if not hud.is_visible_in_tree() or required <= 0 or progress < 0 \
					or not hud.text.contains("接入 %d/%d" % [progress, required]):
				return _fail(smoke, "Administrator HUD did not show the authoritative interface progress")
			if remaining != null and int(remaining) > 0:
				if not hud.text.contains("格式化倒计时 · %d 拍" % int(remaining)):
					return _fail(smoke, "Administrator HUD did not show the authoritative formatting countdown")
				formatting = true
				if progress == required and not connected:
					connected = true
					smoke.side_checks["finale_b_interface"] = {"tick": app.view.battle_view.tick,
						"remaining": int(remaining), "progress": progress, "required": required}
	return _fail(smoke, "B route did not finish %s within 320 beats" % encounter)


static func _read_ending(smoke, branch: String) -> bool:
	var app: Control = smoke.app
	var finale: Dictionary = app.view.get("finale", {})
	var ending: Dictionary = finale.get("ending", {})
	var reports: Array = finale.get("reports", [])
	var perfect := branch == "perfect"
	var ending_id := "FIN-B-" + branch.to_upper()
	var title := "破壁回归·完美结局" if perfect else "破壁回归·不完美结局"
	if app.view.get("phase") != "FINISHED" or finale.get("stage") != "FINISHED" or finale.get("route") != "B" \
			or not finale.get("agla_carried", false) or ending.get("id") != ending_id or ending.get("title") != title \
			or ending.get("cause") != null or not smoke._panel_has(title) \
			or not smoke._panel_has("生命支持继续") or app.command_buttons.has("step") \
			or app.command_buttons.has("finale enter CONFIRM") or app.command_buttons.has("finale retry CONFIRM"):
		return _fail(smoke, "The sealed %s ending did not render as a result without combat or retry" % ending_id)
	var line := "这一次，我们都在" if perfect else "本次未能完整回接的原因"
	if not smoke._panel_has(line):
		return _fail(smoke, "The ending omitted its branch-specific epilogue: " + line)
	if reports.size() != 2 or reports[0].encounter_id != "BATTLE-DEMON" or reports[1].encounter_id != "BATTLE-ADMIN" \
			or int(reports[0].tick) <= 0 or int(reports[0].tick) >= int(reports[1].tick) \
			or not reports.all(func(row: Dictionary) -> bool: return row.result == "VICTORY"):
		return _fail(smoke, "B ending lacks the two ordered battle victories")
	if not await smoke._press("ending-archive"):
		return false
	if not smoke._panel_has("终战记录") or not smoke._panel_has("初生魔王 · 胜利 · 第 %d 拍" % int(reports[0].tick)) \
			or not smoke._panel_has("管理员 · 胜利 · 第 %d 拍" % int(reports[1].tick)):
		return _fail(smoke, "The B ending archive omitted a saved battle report")
	if not await smoke._press("ending-archive"):
		return false
	var letters: Dictionary = app.view.get("letter_thread", {})
	if letters.get("complete", false) != perfect or app.command_buttons.has("letter-history") != perfect:
		return _fail(smoke, "The B ending did not distinguish completed final letters from unfinished ones")
	if perfect:
		var history: Array = letters.get("history", [])
		if history.is_empty() or not await smoke._press("letter-history") \
				or not smoke._panel_has(history.back().text) or not await smoke._press("letter-history"):
			return _fail(smoke, "The perfect ending could not reread its earned last letter")
	return true


static func _state(app: Control) -> Dictionary:
	var frame: Dictionary = app.client.frame
	return {"version": frame.get("state_version"), "digest": frame.get("state_digest"),
		"domain_sequence": frame.get("domain_sequence"), "game_id": frame.get("game_id"),
		"files": frame.get("files", {}).duplicate(true), "phase": app.view.get("phase"),
		"finale": app.view.get("finale", {}).duplicate(true),
		"letters": app.view.get("letter_thread", {}).duplicate(true), "day": app.view.get("day")}


static func _ledger(slot: String) -> Dictionary:
	var path := slot.path_join("ledger.json")
	var counts := {"version": 0, "committed": 0, "rejected": 0, "prepared": 0, "head": {}}
	if not FileAccess.file_exists(path):
		return counts
	var ledger: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not ledger is Dictionary or not ledger.get("entries") is Dictionary:
		return {}
	for row: Dictionary in ledger.entries.values():
		var status: String = str(row.get("status", "")).to_lower()
		if status not in ["committed", "rejected", "prepared"]:
			return {}
		counts[status] += 1
	counts.version = int(ledger.get("version", -1))
	counts.head = ledger.get("head", {})
	return counts


static func _persistence(smoke, slot: String, state: Dictionary, branch: String) -> Dictionary:
	var files := {}
	for name: String in SAVED_FILES:
		var path := slot.path_join(name)
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			_fail(smoke, "The sealed B slot is missing " + name)
			return {}
		var size := file.get_length()
		file.close()
		var hash := FileAccess.get_sha256(path)
		if hash.is_empty() or (name != "ledger.json" and hash != state.files.get(name)):
			_fail(smoke, "The B sidecar fingerprint differs from disk: " + name)
			return {}
		files[name] = {"sha256": hash, "bytes": size, "modified": FileAccess.get_modified_time(path)}
	var ledger := _ledger(slot)
	var expected_head := {"domain_sequence": state.domain_sequence, "game_id": state.game_id,
		"state_digest": state.digest, "files": state.files}
	var pending: String = smoke.app.data_dir.path_join(smoke.app.case_name + ".pending.json")
	if ledger.is_empty() or ledger.prepared != 0 or int(ledger.version) != int(state.version) \
			or ledger.head != expected_head or FileAccess.file_exists(pending) or FileAccess.file_exists(pending + ".tmp"):
		_fail(smoke, "The B ledger has an unresolved request or does not match the sealed state")
		return {}
	var proof := _saved_ending(smoke, slot.path_join("save.json"), state, branch)
	if proof.is_empty():
		return {}
	return {"files": files, "ledger": ledger, "ending": proof}


static func _saved_ending(smoke, path: String, state: Dictionary, branch: String) -> Dictionary:
	var save: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not save is Dictionary or save.get("debug_tainted", true) or save.get("phase") != "FINISHED":
		_fail(smoke, "The sealed B ending was missing from the authoritative primary save")
		return {}
	var ending: Dictionary = save.get("finale", {}).get("ending", {})
	var id := "FIN-B-" + branch.to_upper()
	var reports: Array = state.finale.reports
	if ending.get("ending_id") != id or save.get("ending") != id or ending.get("route_id") != "FIN-B" \
			or ending.get("cause") != null or not ending.get("safe_disconnect", false) \
			or not ending.get("life_support_preserved", false) or str(ending.get("sha256", "")).is_empty() \
			or ending.get("battle_ids") != reports.map(func(report: Dictionary): return report.battle_id):
		_fail(smoke, "The persisted B result lost its seal, safe disconnect, life support or battle links")
		return {}
	var perfect := branch == "perfect"
	var grade: Dictionary = ending.get("grade", {})
	if grade.get("perfect") != perfect or grade.get("hidden_thread_ready") != perfect \
			or int(grade.get("factor", -1)) != (100 if perfect else 0) \
			or grade.get("protected", []).size() != (10 if perfect else 0) \
			or grade.get("unfinished", []).size() != (0 if perfect else 10):
		_fail(smoke, "The persisted B grade does not match the protection and final-letter evidence")
		return {}
	var issued: Array = save.get("journal", []).filter(func(row: Dictionary): return row.get("type") == "finale_ended")
	if issued.size() != 1 or issued[0].get("ending_id") != id:
		_fail(smoke, "The authoritative save did not issue this B ending exactly once")
		return {}
	return {"id": id, "grade": grade, "seal": ending.sha256, "issued": issued[0]}


static func _fail(smoke, message: String) -> bool:
	if smoke.failure.is_empty():
		smoke.failure = message
	return false
