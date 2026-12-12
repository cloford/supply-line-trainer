class_name CollectionRewards
extends RefCounted

const NAMES := ["古銭","封蝋印","飾り鍵","銀杯","王冠の欠片","星図"]
const MARKER := "中心マーカー"
const FIRST := 10
const INTERVAL := 30

static func initialize(data:Dictionary)->void:
	data.collection_version = 1
	data.collection_kills = 0
	data.collection_tracking = 0.0
	data.marker_equipped = false

static func total(data:Dictionary)->int:
	return int(data.get("collection_kills",0)) + floori(float(data.get("collection_tracking",0.0)) + 0.000000001)

static func reward_count(units:int)->int:
	return 0 if units < FIRST else 1 + floori(float(units-FIRST)/INTERVAL)

static func reward_name(index:int)->String:
	return MARKER if index == 0 else str(NAMES[(index-1) % NAMES.size()])

static func model(data:Dictionary)->Dictionary:
	var units := total(data)
	var rewards := reward_count(units)
	var marker := rewards > 0
	var extras := maxi(0,rewards-1)
	var items:Array[int] = []
	for index in NAMES.size():
		items.append(floori(float(extras)/NAMES.size()) + int(index < extras % NAMES.size()))
	var goal := INTERVAL if marker else FIRST
	var progress := (units-FIRST) % INTERVAL if marker else units
	return {"total":units,"progress":progress,"goal":goal,"remaining":goal-progress,"next_name":reward_name(rewards),"marker_owned":marker,"items":items}

static func valid(data:Dictionary)->bool:
	if not data.has("collection_version"):
		return not (data.has("collection_kills") or data.has("collection_tracking") or data.has("marker_equipped"))
	for key in ["collection_version","collection_kills","collection_tracking"]:
		if typeof(data.get(key)) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(data[key])) or float(data[key]) < 0.0:
			return false
	return float(data.collection_version) == 1.0 and float(data.collection_kills) == floor(float(data.collection_kills)) and typeof(data.get("marker_equipped")) == TYPE_BOOL and (not data.marker_equipped or total(data) >= FIRST)
