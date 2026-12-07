extends Node3D
## Miller-only stocking, post office joinery and hanging trade goods.

const LABELS := preload("res://assets/textures/town_v2/print/print_tinned_labels.png")
const POST_PRINT := preload("res://assets/textures/town_v2/print/post.png")
const LANTERN := preload("res://assets/models/props/npc/prop_hank_lantern.glb")
const POST_CELLS := preload("res://assets/textures/town_v2/print/miller_post_cells.png")
const TIN_TURN_COUNT := 8

var room: Node3D
var cloth: Array[StandardMaterial3D] = []
var tin_meshes: Array[ArrayMesh] = []
var tin_batches: Array[Array] = []
var bottle_meshes: Array[ArrayMesh] = []
var bottle_batches: Array[Array] = [[], []]

func build(fittings: Node3D) -> void:
	room = fittings
	for tint in ["e3c592", "899181", "ad7467", "c1a274"]:
		cloth.append(room.textured_surface("burlap_cloth", tint, Vector3.ONE, .90))
	for i in TIN_TURN_COUNT:
		tin_meshes.append(_tin(i))
		tin_batches.append([])
	for hue in ["62784e", "8a5533"]:
		var bottle_mat: StandardMaterial3D = room.paint(hue, .27)
		bottle_mat.metallic_specular = .67
		bottle_mat.albedo_color.a = .74
		bottle_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bottle_meshes.append(_turned([
			Vector2(.050,0),Vector2(.060,.018),Vector2(.060,.159),Vector2(.028,.201),
			Vector2(.024,.238),Vector2(.031,.245)], bottle_mat, 8))
	_side_stock()
	_rear_stock()
	_post_office()
	_suspended_goods()
	for i in TIN_TURN_COUNT:
		room.instances("Lithographed Provisions", tin_meshes[i], tin_batches[i])
	for i in bottle_meshes.size():
		room.instances("Estate Glass Preserve Jars", bottle_meshes[i], bottle_batches[i])

func _side_stock() -> void:
	var first := 1.61
	var last := 4.60
	room.box("Beaded West Stock Back", Vector3(-3.762,1.72,(first+last)*.5), Vector3(.063,3.27,2.97), room.oiled)
	for z in [first, 2.61, 3.61, last]:
		room.box("Stock Case Tall Stile", Vector3(-3.49,1.69,z), Vector3(.53,3.35,.076), room.oiled)
		room.box("Facing Bead on Stock Case", Vector3(-3.209,1.72,z), Vector3(.046,3.25,.114), room.oak_field)
	for y in [.66,1.08,1.49,1.90,2.31,2.73,3.12]:
		room.box("West Case Stock Shelf", Vector3(-3.49,y,3.104), Vector3(.54,.059,3.03),room.oiled)
		room.box("Shelf Oak Nosing", Vector3(-3.202,y,3.104),Vector3(.067,.080,3.04),room.oak_field)
	for i in 3:
		var z := 2.11 + i * .995
		_drawer(Vector3(-3.207,.31,z), .92, -PI * .5, .43)
	for row in 6:
		for i in 17:
			var p := Vector3(-3.315,.693+row*.411,first+.145+i*.171)
			_shelf_good(p, i, row, true)
	room.box("Stock Crown", Vector3(-3.471,3.311,3.105),Vector3(.65,.17,3.1),room.oiled)
	room.block_collision(self, Vector3(-3.49,1.67,3.10), Vector3(.58,3.34,3.04))

func _rear_stock() -> void:
	room.box("Rear Millwork Back", Vector3(.20,1.70,4.94), Vector3(4.47,3.3,.066),room.oiled)
	for x in [-2.04,-.94,.16,1.26,2.44]:
		room.box("Rear Millwork Pilaster",Vector3(x,1.69,4.72),Vector3(.089,3.36,.49),room.oiled)
		room.box("Shelf Upright Trim",Vector3(x,1.69,4.45),Vector3(.131,3.28,.067),room.oak_field)
	for row in 7:
		var y := .63+row*.414
		room.box("Rear Stock Shelf",Vector3(.20,y,4.714),Vector3(4.44,.062,.46),room.oiled)
		room.box("Rear Stock Shelf Lip",Vector3(.20,y,4.451),Vector3(4.45,.078,.069),room.oak_field)
		if row == 6:
			continue
		for i in 22:
			_shelf_good(Vector3(-1.94+i*.190,y+.032,4.583),i,row,false)
	for i in 4:
		_drawer(Vector3(-1.49+i*1.115,.31,4.458),1.02,0,.44)
	room.box("Rear Crown with Frieze", Vector3(.20,3.309,4.69),Vector3(4.55,.17,.57),room.oiled)
	room.block_collision(self, Vector3(.20,1.67,4.705),Vector3(4.55,3.34,.53))
	room.bag(Vector3(-3.24,.33,3.52),false)
	room.bag(Vector3(-2.53,.33,3.39),false)
	room.block_collision(self, Vector3(-2.53,.25,3.39), Vector3(.56,.50,.48))

func _drawer(at: Vector3, width: float, yaw: float, opening: float) -> void:
	var frame: Basis = Basis(Vector3.UP,yaw)
	room.batch(at,Vector3(width,opening,.083), room.oiled,frame)
	room.batch(at+frame*Vector3(0,0,-.049),Vector3(width-.09,opening-.075,.039),room.oak_field,frame)
	room.batch(at+frame*Vector3(0,.075,-.078),Vector3(.138,.05,.022),room.brass,frame)
	room.batch(at+frame*Vector3(0,.060,-.095),Vector3(.088,.018,.032),room.brass,frame)

func _shelf_good(p: Vector3, col: int, row: int, side_stock: bool) -> void:
	var choice := (col+row*3)%12
	var turn := PI * 1.5 if side_stock else 0.0
	var frame := Basis(Vector3.UP,turn)
	if choice < 7:
		var slot := (col*3+row*5)%TIN_TURN_COUNT
		var s := .82 + .09*((col+row)%4)
		tin_batches[slot].append(Transform3D(frame.scaled_local(Vector3(s,s,s)),p))
		if (col+row)%5 == 0 and s < 1.0:
			tin_batches[slot].append(Transform3D(frame.scaled_local(Vector3(.84,.75,.84)),p+Vector3.UP*.191*s))
	elif choice < 9:
		var index := (col+row)%2
		bottle_batches[index].append(Transform3D(frame, p))
		room.batch(p+Vector3.UP*.251,Vector3(.043,.024,.048),room.pale_board)
	else:
		var tint := cloth[(floori(col/3.0)+row)%cloth.size()]
		room.batch(p+Vector3.UP*.089,Vector3(.155,.178,.21),tint,frame)
		room.batch(p+Vector3(0,.091,0),Vector3(.023,.184,.214),room.pale_board,frame)

func _post_office() -> void:
	room.fielded_counter("Postal Wicket",Vector3(2.63,.53,.44),Vector3(2.16,1.06,.67),3)
	for x in [1.52,2.04,3.70]:
		room.box("Floor-to-Crown Postal Stile",Vector3(x,1.69,.39),Vector3(.108,3.32,.149),room.oiled,true)
		room.box("Postal Stile Reed",Vector3(x,1.73,.301),Vector3(.047,3.19,.043),room.oak_field)
	room.box("Postal Fascia",Vector3(2.61,2.36,.38),Vector3(2.23,.394,.18),room.oiled)
	room.box("Postal Upper Frieze",Vector3(2.61,2.940,.39),Vector3(2.17,.737,.115),room.oiled)
	for x in [1.90,2.61,3.32]:
		room.box("Raised Panel Above Postal Wicket",Vector3(x,2.943,.311),Vector3(.59,.571,.052),room.oak_field)
	for y in [2.154,2.567,3.301,3.352]:
		room.box("Layered Post Office Cornice",Vector3(2.61,y,.355),Vector3(2.29,.088,.233),room.oak_field)
	room.print_at("U.S. Post Office Lettering",Vector3(2.62,2.347,.278),Vector2(1.76,.315),POST_PRINT,Vector3(0,180,0))
	for y in [1.10,1.375,1.99,2.094]:
		room.batch(Vector3(2.873,y,.408),Vector3(1.615,.026,.033),room.brass)
	for i in 17:
		var x := 2.08+i*.097
		room.batch(Vector3(x,1.736,.418),Vector3(.019,.714,.021),room.brass)
		if i < 4 or i > 11:
			room.batch(Vector3(x,1.24,.418),Vector3(.019,.27,.021),room.brass)
	room.box("Open Wicket Ledge",Vector3(2.50,1.096,.185),Vector3(.76,.067,.51),room.oiled)
	room.cylinder("Handstamp Grip",Vector3(3.06,1.175,.178),.027,.122,room.oiled)
	room.cylinder("Handstamp Face",Vector3(3.06,1.122,.178),.055,.03,room.iron)
	room.box("Postal Sorting Cabinet Back",Vector3(2.94,1.60,1.885),Vector3(1.56,2.83,.05),room.oiled)
	room.box("Postal Cabinet Crown",Vector3(2.94,3.05,1.70),Vector3(1.56,.13,.42),room.oiled)
	for col in 7:
		room.batch(Vector3(2.191+col*.2496,1.69,1.70),Vector3(.030,2.60,.40),room.oak_field)
	for row in 6:
		var y := .665+row*.431
		room.batch(Vector3(2.94,y,1.70),Vector3(1.509,.043,.41),room.oak_field)
		if row == 5:
			continue
		for col in 6:
			var x := 2.316+col*.2496
			if (row*6+col)%4 in [1,2]:
				room.batch(Vector3(x,y+.084,1.71),Vector3(.177,.092,.240),room.paper)
			else:
				room.batch(Vector3(x,y+.217,1.55),Vector3(.219,.353,.035),room.oiled)
			room.batch(Vector3(x,y+.331,1.520),Vector3(.059,.023,.019),room.brass)
	# One transparent print atlas labels all 26 cells; no 3D text or extra target props.
	var labels := preload("res://scripts/town/period_print_surface.gd").place(self, "Postal Cells A–Z",
		Vector3(2.94,1.736,1.505), Vector2(1.50,2.155), POST_CELLS, Vector3(0,180,0))
	(labels.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	labels.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	room.bag(Vector3(3.28,.36,1.10),true)
	room.block_collision(self,Vector3(2.94,1.48,1.70),Vector3(1.56,2.96,.42))

func _suspended_goods() -> void:
	for pos in [Vector3(-2.80,2.52,-1.62),Vector3(-3.03,2.61,.96),Vector3(2.76,2.64,3.73)]:
		var length: float = 3.18-pos.y
		room.cylinder("Goods Hook Drop",pos+Vector3.UP*length*.5,.011,length,room.iron)
	var pail := Vector3(-2.80,2.52,-1.62)
	room.cylinder("Hanging Galvanized Pail",pail-Vector3.UP*.151,.131,.285,room.iron,.105)
	_ring(pail+Vector3.UP*.003,.132,.012,room.brass,Vector3.RIGHT)
	_arc(pail+Vector3.DOWN*.003,.129,.012,room.iron,Vector3.ZERO,PI)
	var spool := Vector3(-3.03,2.60,.96)
	for i in 3:
		_ring(spool+Vector3(0,-.119+i*.035,.025*i),.128+.013*i,.024,cloth[0],Vector3.BACK)
	var lantern: Node3D = room.hero(LANTERN,"Hanging Stock Lantern", Vector3(2.76,2.33,3.73))
	lantern.scale = Vector3.ONE*1.07
	for i in 3:
		var z := .78 + i*.16
		var pan := Vector3(-3.49+i*.21,2.56+i*.10,z)
		room.cylinder("Cast Skillet Basin",pan,.12-i*.014,.04,room.iron,.101).rotation.x = PI*.5
		room.box("Long Skillet Handle",pan+Vector3.UP*.186,Vector3(.039,.173,.037),room.iron)
		room.cylinder("Skillet Hook",pan+Vector3.UP*.36,.009,.25,room.iron)

func _ring(at: Vector3, radius: float, girth: float, mat: Material, axis: Vector3) -> void:
	_arc(at,radius,girth,mat,axis,TAU)

func _arc(at: Vector3, radius: float, girth: float, mat: Material, axis: Vector3, span: float) -> void:
	for i in 12:
		var phase := span*(i+.5)/12.0
		var ring := Vector3(cos(phase),sin(phase),0)
		var rotation := Basis(Vector3.BACK,phase)
		if axis == Vector3.RIGHT:
			var tilt := Basis(Vector3.RIGHT,PI*.5)
			ring = tilt*ring
			rotation = tilt*rotation
		room.batch(at+ring*radius,Vector3(girth,span*radius/12.0*1.18,girth),mat,rotation)

func _tin(tile: int) -> ArrayMesh:
	var atlas := StandardMaterial3D.new()
	atlas.albedo_texture = LABELS
	atlas.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	atlas.roughness = .68
	var mesh := _turned([Vector2(.070,.010),Vector2(.070,.192)],atlas,12,tile)
	_turned([Vector2(.067,.182),Vector2(.075,.188),Vector2(.075,.199),Vector2(.063,.204),Vector2(.001,.204)],
		room.iron,12,-1,mesh)
	_turned([Vector2(.001,.003),Vector2(.074,.003),Vector2(.074,.013)],room.iron,12,-1,mesh)
	return mesh

func _turned(rings: Array, mat: Material, sides: int, tile := -1, mesh: ArrayMesh = null) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(mat)
	for r in rings.size() - 1:
		for i in sides:
			for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(1,1), Vector2i(0,0),Vector2i(1,1),Vector2i(0,1)]:
				var ring: Vector2 = rings[r+corner.y]
				var u := (i+corner.x)/float(sides)
				var a := TAU*(u+.25)
				var v := 1.0-(r+corner.y)/float(rings.size()-1)
				var uv := Vector2(u,v)
				if tile >= 0:
					uv = (Vector2(tile%4,floori(tile/4.0))+Vector2(.02,.02)+uv*.96)/Vector2(4,2)
				st.set_uv(uv)
				st.add_vertex(Vector3(cos(a)*ring.x,ring.y,sin(a)*ring.x))
	st.generate_normals()
	return st.commit(mesh)
