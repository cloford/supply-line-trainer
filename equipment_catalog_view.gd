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

func _ready()->void:
	color = Color("09151e")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := V2Interface.margin(self,32)
	var page := V2Interface.column(margin,20)
	var header := HBoxContainer.new()
	page.add_child(header)
	var title_label := V2Interface.label(header,"図鑑",30)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	collection_summary = V2Interface.label(header,"",18)
	collection_summary.autowrap_mode = TextServer.AUTOWRAP_OFF
	collection_summary.add_theme_color_override("font_color",Color("92d6d1"))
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

func open(counts:Array)->void:
	var discovered_count := 0
	for kind in cards.size():
		var card := cards[kind]
		var discovered := int(counts[kind]) > 0
		if discovered:
			discovered_count += 1
		card.icon.discovered = discovered
		card.icon.queue_redraw()
		card.title.text = EquipmentCatalog.NAMES[kind] if discovered else "???"
		card.count.text = "累計撃破 %d" % int(counts[kind])
		card.lore.text = EquipmentCatalog.DESCRIPTIONS[kind] if discovered else ""
	collection_summary.text = "発見 %d / %d" % [discovered_count,cards.size()]
	if discovered_count == 0:
		collection_summary.text += "　ハンドガンの自由練習で装備標的を撃破"
	show()
	close_button.grab_focus()
