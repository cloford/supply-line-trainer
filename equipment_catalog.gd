class_name EquipmentCatalog
extends RefCounted

const NAMES := ["王家の剣","王家の盾","王家の胸当て"]
const DESCRIPTIONS := [
	"柄の内側に王家の紋章がある。飾り剣にしては、握りの革がひどくすり減っている。",
	"裏の革帯に、王の即位年が刻まれている。取っ手には、手袋で押し深めた跡が残る。",
	"胸当ての裏地に、古い戴冠衣と同じ金糸が縫い付けられている。左肩だけ、何度も繕われている。",
]
const OUTLINES := [
	[0,-96, 20,-65, 13,13, 37,16, 32,30, 10,27, 9,66, 16,72, 12,85, -12,85, -16,72, -9,66, -10,27, -32,30, -37,16, -13,13, -20,-65],
	[0,-81, 24,-71, 62,-66, 69,-26, 60,24, 41,53, 0,86, -41,53, -60,24, -69,-26, -62,-66, -24,-71],
	[-32,-58, -70,-67, -89,-31, -64,-14, -56,10, -63,63, -30,75, 30,75, 63,63, 56,10, 64,-14, 89,-31, 70,-67, 32,-58, 21,-40, -21,-40],
]

static func empty_counts()->Array:
	return [0,0,0]

static func valid_counts(value:Variant)->bool:
	if not value is Array or value.size() != NAMES.size():
		return false
	for count in value:
		if typeof(count) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(count)) or count < 0 or floorf(float(count)) != float(count) or count > 9007199254740991:
			return false
	return true

static func outline(kind:int)->PackedVector2Array:
	return _polygon(OUTLINES[kind])

static func _polygon(coordinates:Array)->PackedVector2Array:
	var points := PackedVector2Array()
	for index in range(0,coordinates.size(),2):
		points.append(Vector2(coordinates[index], coordinates[index+1]) / 100.0)
	return points

# The same silhouette and inlay are used in the range and in the catalog.
static func layers(kind:int)->Array:
	var detail:Array
	match kind:
		0: detail = [0,-86, 11,-62, 6,17, -4,19, -3,-63]
		1: detail = [0,-66, 49,-54, 54,-24, 45,20, 32,42, 0,69]
		2: detail = [-53,-46, -33,-42, -24,-26, 24,-26, 33,-42, 53,-46, 43,4, 47,42, 0,59, -47,42, -43,4]
	return [
		[outline(kind),Color("fff0bd"),0.0],
		[_scaled(outline(kind),0.90),[Color("547196"),Color("2d7778"),Color("6d537e")][kind],0.005],
		[_polygon(detail),[Color("c4eaff"),Color("8bdbd3"),Color("d0b7e8")][kind],0.010],
		[_polygon([0,-10,10,0,0,10,-10,0]),Color("fff0a3"),0.015],
	]

static func _scaled(points:PackedVector2Array, factor:float)->PackedVector2Array:
	var result := PackedVector2Array()
	for point in points:
		result.append(point * factor)
	return result

static func make_mesh(kind:int,radius:float)->MeshInstance3D:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for layer in layers(kind):
		var points:PackedVector2Array = layer[0]
		for index in Geometry2D.triangulate_polygon(points):
			surface.set_color(layer[1])
			surface.add_vertex(Vector3(points[index].x,-points[index].y,layer[2]) * radius)
	var model := MeshInstance3D.new()
	model.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	model.material_override = material
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return model
