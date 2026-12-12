class_name EquipmentCatalogView
extends ColorRect

signal closed

class Icon extends Control:
	var kind:int
	var discovered:bool

	func _draw()->void:
		var radius := minf(size.x,size.y) * 0.43
		var center := size * 0.5
		draw_circle(center,radius,Color("162839") if discovered else Color("13212c"))
		draw_arc(center,radius,0,TAU,96,Color("446372") if discovered else Color("2c3c49"),1.25,true)
		if not discovered:
			var outline := _place(EquipmentCatalog.outline(kind),radius)
			draw_colored_polygon(outline,Color("090f17"))
			outline.append(outline[0])
			draw_polyline(outline,Color("637487"),2.0,true)
			return
		for layer in EquipmentCatalog.layers(kind):
			draw_colored_polygon(_place(layer[0],radius),layer[1])

	func _place(points:PackedVector2Array,radius:float)->PackedVector2Array:
		var placed := PackedVector2Array()
		for point in points:
			placed.append(size * 0.5 + point * radius)
		return placed

var cards:Array[Dictionary] = []
var close_button:Button
var collection_summary:Label
var reward_bar:ProgressBar
var reward_summary:Label
var reward_cards:Array[Label] = []
var marker_status:Label
var route_summary:Label

func _ready()->void:
	color = Color("09151e")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := V2Interface.margin(self,32)
	var page := V2Interface.column(margin,20)
	var header := HBoxContainer.new()
	page.add_child(header)
	var title_label := V2Interface.label(header,"コレクション",30)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	collection_summary = V2Interface.label(header,"",18)
	collection_summary.autowrap_mode = TextServer.AUTOWRAP_OFF
	collection_summary.add_theme_color_override("font_color",Color("92d6d1"))
	var reward_section := V2Interface.column(page,6)
	reward_summary = V2Interface.label(reward_section,"",17)
	reward_bar = ProgressBar.new()
	reward_bar.custom_minimum_size.y = 20
	reward_bar.show_percentage = false
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("203947")
	bar_bg.set_corner_radius_all(6)
	reward_bar.add_theme_stylebox_override("background",bar_bg)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color("69c7a9")
	bar_fill.set_corner_radius_all(6)
	reward_bar.add_theme_stylebox_override("fill",bar_fill)
	reward_section.add_child(reward_bar)
	var reward_row := HBoxContainer.new()
	reward_row.add_theme_constant_override("separation",8)
	reward_section.add_child(reward_row)
	for index in 6:
		var reward := V2Interface.label(reward_row,"",15)
		reward.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reward.custom_minimum_size.y = 28
		reward_cards.append(reward)
	marker_status = V2Interface.label(page,"",16)
	marker_status.add_theme_color_override("font_color",Color("f4d990"))
	route_summary = V2Interface.label(page,"",14)
	route_summary.add_theme_color_override("font_color",Color("9eb5bf"))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",16)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(row)
	for kind in EquipmentCatalog.NAMES.size():
		var card := PanelContainer.new()
		var style := StyleBoxFlat.new()
		style.bg_color = Color("101e2b")
		style.border_color = Color("294052")
		style.set_border_width_all(1)
		style.set_corner_radius_all(10)
		for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]:
			style.set_content_margin(side,18)
		card.add_theme_stylebox_override("panel",style)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.size_flags_stretch_ratio = 1.0
		card.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(card)
		var content := V2Interface.column(card,12)
		var icon := Icon.new()
		icon.kind = kind
		icon.custom_minimum_size.y = 156
		content.add_child(icon)
		var title := V2Interface.label(content,"",22)
		var count := V2Interface.label(content,"",16)
		var lore := V2Interface.label(content,"",16)
		lore.custom_minimum_size.y = 100
		cards.append({"icon":icon,"title":title,"count":count,"lore":lore})
	close_button = V2Interface.button(page,"メイン画面へ",func():closed.emit(),true)
	close_button.custom_minimum_size.x = 180
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	hide()

func open(data:Dictionary)->void:
	var counts:Array = data.get("equipment_catalog",EquipmentCatalog.empty_counts())
	var reward_model:Dictionary = CollectionRewards.model(data)
	var discovered_count := 0
	for kind in cards.size():
		var card := cards[kind]
		var discovered := int(counts[kind]) > 0
		if discovered:
			discovered_count += 1
		card.icon.discovered = discovered
		card.icon.queue_redraw()
		card.title.text = EquipmentCatalog.NAMES[kind] if discovered else "???　未発見"
		card.count.text = "発見済み・累計撃破 %d" % int(counts[kind]) if discovered else "累計撃破 0"
		card.lore.text = EquipmentCatalog.DESCRIPTIONS[kind] if discovered else ""
	collection_summary.text = "発見 %d / %d" % [discovered_count,cards.size()]
	reward_summary.text = "収集ゲージ　あと%d達成で %s" % [int(reward_model.remaining),str(reward_model.next_name)]
	reward_bar.max_value = float(reward_model.goal)
	reward_bar.value = float(reward_model.progress)
	var collected:Array = reward_model.get("items",[])
	var inventory_marks := ["◉","◆","⚿","◇","♛","✦"]
	for index in reward_cards.size():
		var amount:int = int(collected[index]) if index < collected.size() else 0
		reward_cards[index].text = "%s %s  所持%d" % [inventory_marks[index],CollectionRewards.NAMES[index],amount]
		if amount > 0:
			reward_cards[index].add_theme_color_override("font_color",Color("fff0bd"))
		else:
			reward_cards[index].add_theme_color_override("font_color",Color("82939e"))
	var marker_state := "未発見"
	if bool(reward_model.marker_owned):
		marker_state = "所持・装着中" if bool(data.get("marker_equipped",false)) else "所持・未装着"
	marker_status.text = "標的装備：中心マーカー　%s" % marker_state
	route_summary.text = "剣・盾・防具：射撃場で撃破して発見　／　収集品・中心マーカー：練習達成報酬"
	show()
	close_button.grab_focus()
