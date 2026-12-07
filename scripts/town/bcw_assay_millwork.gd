extends Node3D
## Assay pay cage and filled cabinets, independent from the other three rooms.

const CABINET := preload("res://assets/models/props/town_interiors/kit_glazed_cabinet.glb")
const SIGN := preload("res://assets/textures/town_v2/print/paymaster.png")
const LABEL := preload("res://assets/textures/town_v2/print/foundation_samples.png")
var room: Node3D
var bottle_glass: Array[StandardMaterial3D] = []
var leather: Array[StandardMaterial3D] = []

func build(fittings: Node3D) -> void:
	room = fittings
	for hue in ["647145","977238","8f5337","758078"]:
		var mat: StandardMaterial3D = room.paint(hue,.24)
		mat.albedo_color.a = .80
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bottle_glass.append(mat)
	for hue in ["9a6348","6b7760","97785c","755c50"]:
		leather.append(room.textured_surface("aged_paper",hue,Vector3.ONE,.83))
	_pay_cage()
	_stock_cabinet(Vector3(2.82,0,4.34), false)
	_stock_cabinet(Vector3(-.25,0,4.34), true)

func _pay_cage() -> void:
	# Front grille lies beyond the ledger; the side return physically defines the staff bay.
	# Its rear is open from the main aisle, so the safe and Sterling remain accessible.
	room.worktop("Cashier's Wages Counter", Vector3(2.08,.53,.88), Vector3(2.49,1.06,.76), 4)
	var z := 1.02
	room.block_collision(self, Vector3(2.065,1.80,z), Vector3(2.58,3.60,.116))
	for x in [.819,1.366,2.730,3.306]:
		_post(Vector3(x,0,z))
	room.box("Paymaster Entablature",Vector3(2.061,2.805,z),Vector3(2.57,.342,.284),room.molding)
	room.box("Paymaster Raised Letter Board",Vector3(2.052,2.805,z-.160),Vector3(2.25,.236,.047),room.walnut)
	room.print_at("Paymaster Wages Sign",Vector3(2.052,2.805,z-.189),Vector2(1.70,.261),SIGN,Vector3(0,180,0))
	for y in [2.619,2.998,3.505]:
		room.box("Raked Cashier Cornice",Vector3(2.066,y,z),Vector3(2.63,.089,.344),room.walnut)
	for x in [1.138,1.594,2.052,2.510,2.968]:
		room.box("Frieze Field",Vector3(x,3.257,z), Vector3(.435,.431,.207),room.molding)
		room.box("Frieze Raised Panel",Vector3(x,3.255,z-.116),Vector3(.342,.315,.045),room.walnut)
	var center := Vector3(2.049,2.008,z-.042)
	var rx := .621
	var ry := .452
	for i in 14:
		var a := PI*i/14.0
		var b := PI*(i+1)/14.0
		var start := center+Vector3(cos(a)*rx,sin(a)*ry,0)
		var end := center+Vector3(cos(b)*rx,sin(b)*ry,0)
		_arch_trim(start,end,.112,room.molding)
		_arch_trim(start-Vector3.FORWARD*.054,end-Vector3.FORWARD*.054,.035,room.brass)
	for i in 13:
		var off := -.569+i*.0948
		var top := center.y + ry*sqrt(1.0-pow(off/rx,2))-.053
		var bottom := 1.176 if absi(i-6) > 2 else 1.410
		room.cylinder("Brass Cashier Grille Bar",Vector3(center.x+off,(top+bottom)*.5,z),.013,top-bottom,room.brass)
		room.cylinder("Brass Collar",Vector3(center.x+off,1.563,z),.023,.043,room.brass)
	for y in [1.395,1.792,1.998]:
		room.batch(Vector3(center.x,y,z),Vector3(1.23,.029,.041),room.brass)
	for x in [1.087,3.032]:
		room.box("Screen Lower Field",Vector3(x,1.342,z),Vector3(.455,.462,.115),room.walnut)
		for i in 4:
			var x_bar: float = x-.168+i*.112
			room.cylinder("Outer Screen Bar",Vector3(x_bar,2.078,z),.014,.982,room.brass)
	room.box("Side Return Sill",Vector3(.819,1.057,1.386),Vector3(.16,.105,.733),room.molding)
	room.box("Side Return Lower Field",Vector3(.819,.571,1.399),Vector3(.105,1.01,.72),room.walnut)
	room.box("Side Return Crown",Vector3(.819,2.627,1.400),Vector3(.190,.147,.75),room.molding)
	room.box("Side Return Upper Field",Vector3(.819,3.110,1.400),Vector3(.125,.855,.75),room.walnut)
	_post(Vector3(.819,0,1.768))
	for i in 6:
		room.cylinder("Side Return Brass Bar",Vector3(.819,1.843,1.12+i*.105),.014,1.43,room.brass)
	room.block_collision(self,Vector3(.819,1.80,1.405),Vector3(.149,3.60,.78))
	room.box("Staff Sorting Ledge",Vector3(2.89,.935,1.71),Vector3(.834,.121,.43),room.walnut)
	for i in 4:
		room.batch(Vector3(2.54+.218*i,1.08,1.77),Vector3(.052,.25,.365),room.molding)
	for i in 3:
		room.batch(Vector3(2.65+.21*i,1.012,1.76),Vector3(.173,.047,.281),room.paper)

func _post(p: Vector3) -> void:
	room.box("Cashier Newel Plinth",p+Vector3.UP*.13,Vector3(.164,.26,.167),room.molding)
	room.box("Cashier Newel Base",p+Vector3.UP*.683,Vector3(.116,.88,.125),room.walnut)
	room.box("Cashier Neck Block",p+Vector3.UP*1.168,Vector3(.141,.165,.142),room.molding)
	for item in [[1.269,.051,.086,.067],[1.419,.077,.219,.049],[1.830,.047,.663,.054],
			[2.237,.057,.152,.046],[2.398,.076,.170,.056],[2.524,.059,.086,.073]]:
		room.cylinder("Turned Walnut Cashier Spindle",p+Vector3.UP*float(item[0]),item[1],item[2],room.walnut,item[3])
	room.box("Cashier Upper Pier",p+Vector3.UP*3.051,Vector3(.125,1.02,.137),room.walnut)
	room.box("Cashier Post Capital",p+Vector3.UP*3.507,Vector3(.177,.123,.186),room.molding)
	room.block_collision(self,p+Vector3.UP*1.36,Vector3(.133,2.72,.133))

func _arch_trim(a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var span := b-a
	var yaw := atan2(span.y,span.x)
	room.batch((a+b)*.5,Vector3(span.length()+.011,width,.072),mat,Basis(Vector3.BACK,yaw))

func _stock_cabinet(p: Vector3, books: bool) -> void:
	var cabinet: Node3D = room.hero(CABINET,"Walnut Reagent Cabinet" if not books else "Walnut Ledger Cabinet",p)
	cabinet.rotation.y = PI
	cabinet.scale = Vector3(1.0,1.23,1.0)
	room._tone(cabinet,{"Oak":Color("ad8a69"),"Mahogany":Color("ae8266")})
	room.block_collision(cabinet,Vector3(0,.872,0),Vector3(1.04,1.745,.516))
	for row in 3:
		var y := p.y + (.558+row*.352)*cabinet.scale.y
		for i in 7:
			var at := Vector3(p.x-.364+i*.121,y,p.z-.071)
			if (i+row)%5 >= 3 and not books:
				_book(at,i+row)
			elif books and (i+row)%5 < 4:
				_book(at,i+row)
			else:
				_reagent(at,i+row)
	# Distinguish the full-height rear cabinets from portable bookcases.
	room.box("Cabinet Wall Niche Crown",p+Vector3(0,2.195,.018),Vector3(1.10,.10,.54),room.molding)
	room.box("Cabinet Brass File Rail",p+Vector3(0,.63,-.274),Vector3(.89,.036,.025),room.brass)

func _book(at: Vector3, seed: int) -> void:
	var height := .185 + .017*(seed%5)
	var size := Vector3(.092,height,.134)
	room.batch(at+Vector3.UP*height*.5,size,leather[seed%leather.size()])
	for t in [.22,.69,.79]:
		room.batch(at+Vector3(0,height*t,-.073),Vector3(.086,.006,.007),room.brass)

func _reagent(at: Vector3, seed: int) -> void:
	var reach := .121+.031*(seed%3)
	var radius := .039+.004*(seed%2)
	var glass_mat := bottle_glass[seed%bottle_glass.size()]
	room.cylinder("Colored Reagent Flask",at+Vector3.UP*reach*.5,radius,reach,glass_mat).cast_shadow = 0
	room.cylinder("Drawn Glass Shoulder",at+Vector3.UP*(reach+.020),radius*.49,.045,glass_mat,radius).cast_shadow = 0
	room.cylinder("Cork Stopper",at+Vector3.UP*(reach+.054),radius*.52,.029,room.paper)
	if seed%2 == 0:
		room.print_at("Reagent Batch Label",at+Vector3(0,reach*.63,-radius-.003),
			Vector2(.057,.045),LABEL,Vector3(0,180,0))
