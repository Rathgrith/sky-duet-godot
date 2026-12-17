extends RefCounted
## One stable id per chapter. Never store translated names in a profile.
const ID=["CROWN","RAIJU","AURORA","CORONA"]
const OWNER=["黑冠","雷兽","极光","日冕"]
const LABEL=["追星金羽","鸣雷天鼓","极夜折扇","双镜交辉"]
const LATIN=["STARFALL","THUNDERHEAD","POLAR FAN","SOLAR CROSS"]
const INK=[Color("ffd289"),Color("ccabff"),Color("71f9df"),Color("ff906e")]
const KEY=["aceWing","aceBolt","aceFan","aceLens"]
const CHAPTER=[0,1,3,4]
const PRICE=45
const FILES=["crown","raiju","aurora","corona"]
const STEAL=[
	"打断金羽齐射，或用干扰消除一枚金羽",
	"把雷兽的落雷引到敌方地面单位上",
	"在分身展开时打破折光",
	"穿过青镜，把交叉光束反射给日冕"]
const METHOD=[
	"在齐射蓄力时击破黑冠一号或金线僚机的架势。\n错过后，等金羽靠近再干扰。",
	"把紫圈带到据点上方。干扰可提前定住落点。\n金圈锁定后飞离，等雷击中阵地。",
	"分身出现时，用搭档魔法命中金环真身，\n或在波刃发射前击破它的架势。",
	"看见橙色交叉线时，按任务目标键追踪青镜。\n赶在倒计时结束前穿过镜心。"]
const CAST=[
	"短按六羽集火。按住依次标记前方三敌。\n金冠亮起时松开强化。急转能甩开金羽。",
	"按住追踪，切换目标可改落点。电环合拢时松开。\n雷柱贯穿空中，落地电弧会波及周围。",
	"短按发出三道波刃。按住横移展开扇面。\n升降改变角度，松开让残像一起挥斩。",
	"两束光会在目标前方交汇。\n趁蓄力冲过身旁的青镜，让光束反射增强。"]
const TAG=["多重标记","范围落雷","残像扫击","穿镜增幅"]
const DIST=[2200,3200,2700,3600]
