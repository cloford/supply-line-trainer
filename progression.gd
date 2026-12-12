class_name Progression
extends RefCounted

const THRESHOLDS := [0,10,100,500,1500]
const WEAPON_IDS := ["handgun","auto_rifle","burst_rifle","marksman_rifle","grenade_launcher"]
const WEAPON_NAMES := ["ハンドガン","アサルトライフル","バーストライフル","マークスマンライフル","グレネードランチャー"]
const MEASUREMENT_THRESHOLD := 100
const TRACKING_MILESTONES := [1,5,15,30]

static func measurement_unlocked(data:Dictionary)->bool:
	if total(data) >= MEASUREMENT_THRESHOLD:return true
	if not data.get("completed_measurement_ids",[]).is_empty():return true
	for key in ["profiles","previous_profiles"]:
		for bundle in data.get(key,[]):
			if bundle is Dictionary and not bundle.is_empty():return true
	for count in data.get("measurement_counts",[]):
		if int(count) > 0:return true
	for record in data.get("training_history",[]):
		# 旧版で測定を利用した人は、中断履歴だけの場合も利用権を保つ。
		if record is Dictionary and record.get("measurement") is Dictionary and not record.measurement.is_empty():return true
	return false

static func guidance_hit(data:Dictionary)->bool:
	if bool(data.get("guidance_credited",false)):return false
	data.guidance_credited = true
	apply_record(data,{"weapon":0,"progress_kills":1})
	return true

static func defaults()->Dictionary:
	return {"kills":0,"tracking_seconds":0.0,"total":0,"achievements":{},"seen":[],"preserved_weapons":[],"list_seen":false,"migrated":false}

static func definitions()->Array:
	var result:Array = [{"id":"first_kill","threshold":1,"name":"はじめの一発","description":"最初の標的を撃破した","kind":"kill"},{"id":"five_progress","threshold":5,"name":"次の一歩","description":"撃破・追従達成が累計5に到達した","kind":"total"}]
	for weapon in range(1,5):
		result.append({"id":"unlock_" + WEAPON_IDS[weapon],"threshold":THRESHOLDS[weapon],"name":WEAPON_NAMES[weapon] + "解放","description":"新しい武器で練習できる","kind":"weapon","weapon":weapon})
	for seconds in TRACKING_MILESTONES:
		result.append({"id":"tracking_%d" % seconds,"threshold":seconds,"name":"初めての追従" if seconds == 1 else "追従%d秒" % seconds,"description":"有効追従が累計%d秒に到達した" % seconds,"kind":"tracking"})
	return result

static func valid(value:Variant)->bool:
	if not value is Dictionary:
		return false
	for key in ["kills","total"]:
		if not _number(value.get(key)) or float(value[key]) != floor(float(value[key])):
			return false
	if not _number(value.get("tracking_seconds")) or int(value.total) != int(value.kills) + int(floor(float(value.tracking_seconds) + 0.000000001)):
		return false
	if not value.get("achievements") is Dictionary or not value.get("seen") is Array or not value.get("preserved_weapons") is Array or typeof(value.get("list_seen")) != TYPE_BOOL or typeof(value.get("migrated")) != TYPE_BOOL:
		return false
	var ids:Array = []
	for item in definitions():
		ids.append(item.id)
	for id in value.achievements:
		if id not in ids or not value.achievements[id] is String or str(value.achievements[id]).is_empty():
			return false
	for id in value.seen:
		if id not in ids or not value.achievements.has(id):
			return false
	for weapon in value.preserved_weapons:
		if not _number(weapon) or float(weapon) != floor(float(weapon)) or int(weapon) not in [0,1,2]:
			return false
	return true

static func _number(value:Variant)->bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(float(value)) and float(value) >= 0.0

static func total(data:Dictionary)->int:
	return int(data.get("progression",{}).get("total",0))

static func unlocked(data:Dictionary, weapon:int)->bool:
	if weapon < 0 or weapon >= 5:
		return false
	if total(data) >= THRESHOLDS[weapon]:
		return true
	# JSON復元では数値がfloatになる。Array.has/inの型一致に依存しない。
	for preserved in data.get("progression",{}).get("preserved_weapons",[]):
		if _number(preserved) and float(preserved) == float(weapon):
			return true
	return false

static func list_visible(data:Dictionary)->bool:
	return total(data) >= 5 or bool(data.get("progression",{}).get("list_seen",false))

static func weapon_rows(data:Dictionary)->Array:
	var rows:Array = []
	var next_added := false
	for weapon in 5:
		var available := unlocked(data,weapon)
		if not available and next_added:
			continue
		rows.append({"weapon":weapon,"id":weapon,"weapon_id":WEAPON_IDS[weapon],"name":WEAPON_NAMES[weapon] if available else "???","unlocked":available,"threshold":THRESHOLDS[weapon],"current":total(data),"remaining":maxi(0,THRESHOLDS[weapon]-total(data)),"icon":WEAPON_IDS[weapon] if available else "silhouette"})
		if not available:
			next_added = true
	return rows

static func pending_notifications(data:Dictionary)->Array:
	var result:Array = []
	var state:Dictionary = data.get("progression",{})
	for item in definitions():
		if state.get("achievements",{}).has(item.id) and item.id not in state.get("seen",[]):
			var entry:Dictionary = item.duplicate(true)
			entry["title"] = item.name
			entry["unlocked_at"] = state.achievements[item.id]
			result.append(entry)
	return result

static func achievements(data:Dictionary)->Array:
	var result := definitions()
	var unlocked_items:Dictionary = data.get("progression",{}).get("achievements",{})
	for item in result:
		item["title"] = item.name
		item["unlocked"] = unlocked_items.has(item.id)
		item["unlocked_at"] = str(unlocked_items.get(item.id,""))
		if item.kind == "weapon" and not bool(item.unlocked):
			item["title"] = "??? 解放"
			item["name"] = "??? 解放"
			item["description"] = "累計%d達成で解放" % int(item.threshold)
	return result

static func mark_seen(data:Dictionary, id:String)->void:
	var state:Dictionary = data.get("progression",{})
	if state.get("achievements",{}).has(id) and id not in state.seen:
		state.seen.append(id)

static func mark_list_seen(data:Dictionary)->void:
	data.progression.list_seen = true

static func _evaluate(data:Dictionary, silent:bool = false)->void:
	var state:Dictionary = data.progression
	state.total = int(state.kills) + int(floor(float(state.tracking_seconds) + 0.000000001))
	for item in definitions():
		var achieved:bool = int(state.kills) >= int(item.threshold) if item.kind == "kill" else (unlocked(data,int(item.weapon)) if item.kind == "weapon" else total(data) >= int(item.threshold))
		if item.kind == "tracking":
			achieved = float(state.tracking_seconds) + 0.000000001 >= float(item.threshold)
		if achieved:
			_award(data, item.id, silent)

static func _award(data:Dictionary, id:String, silent:bool)->bool:
	if data.progression.achievements.has(id):
		return false
	data.progression.achievements[id] = Time.get_datetime_string_from_system(true)
	if silent:
		mark_seen(data, id)
	return true

static func restore_tracking_achievements(data:Dictionary)->bool:
	var changed := false
	for seconds in TRACKING_MILESTONES:
		if float(data.progression.tracking_seconds) + 0.000000001 >= float(seconds):
			changed = _award(data, "tracking_%d" % seconds, true) or changed
	return changed

# 累計入力のみ。ARの撃破と追従を重ねない。測定は有効確定時にprevious={}で呼ぶ。
static func apply_record(data:Dictionary, record:Dictionary, previous:Dictionary = {})->void:
	if bool(record.get("progress_excluded",false)) or str(record.get("mode","")) in ["replay","preview","demo","battle","test_fire"]:
		return
	var weapon := int(record.get("weapon",-1))
	if weapon < 0 or weapon > 4:
		return
	if not data.has("progression"):
		migrate(data)
	if weapon == 1:
		var value:Variant = record.get("progress_tracking_seconds",0.0)
		if _number(value):
			var delta := maxf(0.0,float(value)-float(previous.get("progress_tracking_seconds",0.0)))
			data.progression.tracking_seconds += delta
			if data.has("collection_version") and not record.has("measurement"):
				data.collection_tracking += delta
	else:
		var value:Variant = record.get("progress_kills",0)
		if _number(value) and float(value) == floor(float(value)):
			var delta := maxi(0,int(value)-int(previous.get("progress_kills",0)))
			data.progression.kills += delta
			if data.has("collection_version") and not record.has("measurement"):
				data.collection_kills += delta
	_evaluate(data)

# 過去の各記録IDは一度だけ。利用事実と生の撃破/有効追従だけを引き継ぐ。
static func migrate(data:Dictionary)->bool:
	if data.has("progression"):
		return false
	data.progression = defaults()
	data.progression.migrated = true
	var unique := {}
	var entries:Array = data.get("training_history",[]).duplicate(true)
	var active:Dictionary = data.get("active_training",{})
	if not active.is_empty():
		entries.append(active)
	for entry in entries:
		if not entry is Dictionary or str(entry.get("id","")).is_empty() or unique.has(str(entry.id)):
			continue
		unique[str(entry.id)] = true
		if bool(entry.get("progress_excluded",false)) or str(entry.get("mode","")) in ["replay","preview","demo","battle","test_fire"] or float(entry.get("elapsed",0.0)) <= 0.0:
			continue
		var weapon := int(entry.get("weapon",-1))
		if weapon < 0 or weapon > 2:
			continue
		if weapon not in data.progression.preserved_weapons:
			data.progression.preserved_weapons.append(weapon)
		if entry.has("measurement") or bool(entry.get("progress_measurement",false)):
			var measured:Dictionary = entry.get("measurement",{})
			if V2Profiles.from_record(measured).is_empty() or str(measured.get("record_id","")) != str(entry.id) or int(measured.get("weapon",-1)) != weapon:
				continue
		var raw:Dictionary = entry.get("stats",entry.get("metrics",{}))
		var key := "track_time" if weapon == 1 else "kills"
		var value:Variant = raw.get(key)
		if _number(value):
			if weapon == 1:
				data.progression.tracking_seconds += float(value)
			elif float(value) == floor(float(value)):
				data.progression.kills += int(value)
		# 復旧checkpointが移行済みactiveを再計上しない累計基準。
		if not active.is_empty() and str(active.get("id","")) == str(entry.id):
			active["progress_kills"] = int(raw.get("kills",0)) if _number(raw.get("kills")) else 0
			active["progress_tracking_seconds"] = float(raw.get("track_time",0.0)) if _number(raw.get("track_time")) else 0.0
	for key in ["profiles","previous_profiles"]:
		var bundles:Array = data.get(key,[])
		for weapon in mini(3,bundles.size()):
			if bundles[weapon] is Dictionary and not bundles[weapon].is_empty() and weapon not in data.progression.preserved_weapons:
				data.progression.preserved_weapons.append(weapon)
	for weapon in mini(3,data.get("measurement_counts",[]).size()):
		if int(data.measurement_counts[weapon]) > 0 and weapon not in data.progression.preserved_weapons:
			data.progression.preserved_weapons.append(weapon)
	_evaluate(data,true)
	data.progression.list_seen = not data.progression.preserved_weapons.is_empty() or total(data) >= 5
	return true
