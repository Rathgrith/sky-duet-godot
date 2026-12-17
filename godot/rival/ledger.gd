extends RefCounted
## Cosmetic rewards are independent of the mission result and checkpoint.
const IDS:=["KESTREL","VESPER","PETREL","HELIOS"]
const NAMES:=["苍隼","宵星","海燕","日曜"]
const CHAPTER:=[0,1,3,4]
const COLORS:=[Color("ffad8d"),Color("ffc688"),Color("7bffe5"),Color("ffe285")]
var collected:Array[String]=[]

func owns(slot:int)->bool:
	return slot>=0 and slot<IDS.size() and IDS[slot] in collected

func earn(a,slot:int)->bool:
	if slot<0 or slot>=IDS.size() or owns(slot):return false
	collected.append(IDS[slot])
	a.save()
	return true

func read(cfg:ConfigFile):
	collected.clear()
	var old=cfg.get_value("archive","rivals",[])
	if old is Array:
		for key in old:
			if key is String and key in IDS and key not in collected:collected.append(key)

func write(cfg:ConfigFile):
	cfg.set_value("archive","rivals",collected)
