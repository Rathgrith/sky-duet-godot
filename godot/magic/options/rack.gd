extends RefCounted
## Shared equipment descriptions and unmodified aircraft recovery times.
const Extras=preload("res://magic/options/extras.gd")
const STOCK=["四重追星","破阵连环","长空一闪","疾风六连"]
const STOCK_NOTES=["至多四道星芒各追一机，末段直飞","在预定空域连续爆发两次，适合密集目标","蓄光后直线突贯，远距威力更高","近距扇形六连扫，可同时波及相邻敌机"]
const STOCK_TIMES=[8.3,9.2,7.6,4.8]
const CODES=["SP","BIT","PRM"]
const POOLS=[
	[0,1,3,5,7], # Su-35
	[0,3,5,6,8], # F/A-18F
	[0,1,2,4,9], # F-14
	[0,2,4,6,10] # Rafale
]
const COUNT=11
const INK=[Color("a2f2ee"),Color("67dfff"),Color("ffbc6e"),Color("abddff"),Color("7db8ff"),Color("c298ff"),Color("ff8bb6"),Color("a6ffd4"),Color("ffe596"),Color("86cbff"),Color("ebafff")]

var slots:Array[int]=[0,0,0,0]

static func compatible(plane:int,mode:int)->bool:
	return plane>=0 and plane<POOLS.size() and mode in POOLS[plane]

static func next(plane:int,mode:int,step:=1)->int:
	var items:Array=POOLS[plane]
	return items[posmod(items.find(mode)+step,items.size())]

func select(plane:int,mode:int):
	if plane>=0 and plane<slots.size():slots[plane]=mode if compatible(plane,mode) else 0

func current(plane:int)->int:
	if plane<0 or plane>=slots.size():return 0
	var mode:=slots[plane]
	return mode if compatible(plane,mode) else 0

func read(cfg:ConfigFile):
	# A legacy profile had one global option. Preserve that choice wherever
	# compatible, including on frames other than the one last flown.
	var old=cfg.get_value("player","sp_mode",0)
	var picks=cfg.get_value("player","sp_slots",[])
	for i in POOLS.size():
		var choice=picks[i] if picks is Array and i<picks.size() else old
		select(i,choice if choice is int else 0)

func write(cfg:ConfigFile,plane:int):
	var picks:=[]
	for i in POOLS.size():picks.append(current(i))
	cfg.set_value("player","sp_slots",picks)
	cfg.set_value("player","sp_mode",current(plane))

static func title(index:int,plane:int)->String:
	match index:
		0:return STOCK[plane]
		1:return "浮游炮"
		2:return "棱镜星瀑"
	return Extras.NAMES[index-3]

static func description(index:int,plane:int)->String:
	match index:
		0:return STOCK_NOTES[plane]
		1:return "点按一枚，按住连放。切换目标可分火"
		2:return "按住聚焦增伤，稳住机头，松开四连射"
	return Extras.NOTES[index-3]

static func code(index:int)->String:
	return CODES[index] if index<3 else Extras.CODES[index-3]

static func cooldown(index:int,plane:int)->float:
	match index:
		0:return STOCK_TIMES[plane]
		1:return 9.6
		2:return 8.4
	return Extras.COOLDOWNS[index-3]
