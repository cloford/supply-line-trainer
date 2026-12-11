class_name V2Ledger
extends RefCounted

static func _settled(data:Dictionary, id:String)->bool:
	if id in data.settled_training_ids:
		return true
	for entry in data.training_history:
		if str(entry.get("id","")) == id:
			return true
	return false

static func checkpoint(data:Dictionary, record:Dictionary)->void:
	if float(record.get("elapsed",0.0)) <= 0.0 or _settled(data,str(record.get("id",""))):
		return
	var previous:Dictionary = data.get("active_training",{})
	if not previous.is_empty() and str(previous.id) != str(record.id):
		finish(data,previous,"中断復元")
		previous = {}
	if not data.has("progression"):
		Progression.migrate(data)
	if not bool(record.get("progress_measurement",false)) and not record.has("measurement"):
		Progression.apply_record(data,record,previous)
		record = _apply_equipment_kills(data,record,previous)
	var before := str(data.credits)
	TrainingLedger.checkpoint(data,record)
	var delta := BigUInt.subtract(str(data.credits),before)
	data.lifetime_credits = BigUInt.add(str(data.lifetime_credits),delta)

static func _apply_equipment_kills(data:Dictionary, record:Dictionary, previous:Dictionary)->Dictionary:
	if int(record.get("weapon",-1)) != 0 or int(record.get("duration",0)) != 0:
		return record
	var counts:Variant = record.get("equipment_kills")
	var prior:Variant = previous.get("equipment_kills")
	if not EquipmentCatalog.valid_counts(counts):
		if not EquipmentCatalog.valid_counts(prior):
			return record
		counts = prior
	if not EquipmentCatalog.valid_counts(prior):
		prior = EquipmentCatalog.empty_counts()
	var total:Array = data.get("equipment_catalog",EquipmentCatalog.empty_counts())
	var cumulative:Array = counts.duplicate()
	for kind in cumulative.size():
		cumulative[kind] = maxi(int(counts[kind]),int(prior[kind]))
		total[kind] = int(total[kind]) + cumulative[kind] - int(prior[kind])
	data.equipment_catalog = total
	var updated := record.duplicate()
	updated.equipment_kills = cumulative
	return updated

static func finish(data:Dictionary, record:Dictionary, status:String, measurement:Dictionary = {})->void:
	if float(record.get("elapsed",0.0)) <= 0.0 or _settled(data,str(record.get("id",""))):
		return
	var final := record.duplicate(true)
	var measured:Dictionary = measurement.duplicate(true) if not measurement.is_empty() else record.get("measurement",{}).duplicate(true)
	if not measured.is_empty():
		if status == "中断復元":
			measured["restored"] = true
			measured["completed"] = false
		final["measurement"] = measured
	checkpoint(data,final)
	TrainingLedger.finish(data,final,status)
	data.settled_training_ids.append(str(record.id))
	if measured.is_empty():
		return
	var profile := V2Profiles.from_record(measured)
	if profile.is_empty() or str(measured.record_id) != str(record.id) or int(measured.weapon) != int(record.weapon):
		return
	var id := str(measured.record_id)
	if id in data.completed_measurement_ids:
		return
	Progression.apply_record(data,final)
	data.completed_measurement_ids.append(id)
	var weapon := int(measured.weapon)
	data.measurement_counts[weapon] = int(data.measurement_counts[weapon]) + 1
	data.armor[weapon] = int(data.measurement_counts[weapon]) >= 3

static func recover(data:Dictionary)->bool:
	var pending:Dictionary = data.get("active_training",{})
	if pending.is_empty():
		return false
	finish(data,pending,"中断復元")
	return true
