extends RefCounted
## The index is also the stable save-game ID. Casting times are in seconds.
const SWORD = 0
const BRIDE = 1
const SEAL = 2
const BEAST = 3
const FORGE = 4
# Horizontal fingerboard, F gong (宫商角徵羽). Presentation only.
const QIN_TONES=[1.,1.12246205,1.25992105,1.49830708,1.68179283]
static func qin_degree(x:float)->int:
	return clampi(floori(x/160.),0,4)

const QIN = 5
const KEYS = ["jian", "bride", "seal", "beast", "forge", "qin"]
const NAMES = ["老剑修", "嫁衣女鬼", "符师", "御兽师", "炼器师", "老琴师"]
const TITLES = ["一苇渡江", "十里红妆", "落笔成雷", "百兽听铃", "百炼成锋", "弦外之音"]
# Full seconds on station. The initial rise does not spend this time.
const PARASOL_SECONDS=[.0,3.,4.,5.]
const RECALL_SPAN=.49
const FIRST_RECALL=1.30
const SKILLS = ["青莲剑歌", "引魂伞", "五雷正印", "灵狐逐月", "天工三炼", "寒江三叠"]
const EX = ["追风剑", "赤线劫", "落雷符", "狐火", "金刚琢", "断弦"]
# The instant, stock-based defensive spell is independent of the charge ladder.
const BOMBS = ["一剑当年", "百鬼送嫁", "九霄雷敕", "九尾护主", "天地为炉", "一弦沧海"]
const BOMBS_DESC = [
 "白发掐诀，当年一剑斩云开。",
 "朱伞引路，开棺放魂，百鬼抬轿。",
 "挥毫落印，金龙引雷，敕符护体。",
 "铜铃一响，九尾现身，狐火相随。",
 "举锤开炉，一击震荡，铁花满天。",
 "横拨七弦，鹤起潮生，余音绕身。"
]
const BOSSES = ["剑冢", "冥灯", "雷公", "吞月", "鉴光阵", "沧浪引"]
# Rank two spends four sends. Each signature replaces one returnable
# ember. Rank three keeps both escorts except for the mirror array.
const FORGE_ARTS = ["回山锤","打铁花","三昧炉"]
const SECOND_EX = [2,2,2,3,1,3]
# Each mark is earned through the hero's own combat action. These goals
# are independent of spirit, fireball rallies and the bomb stock.
const ASPECT_GOALS = [2,6,5,2,8,3]
const ASPECT_MARKS = ["剑意","归魂","雷印","合猎","淬火","合拍"]
const ASPECT_ACTIONS = [
 "同一把蓄力剑贯穿两敌",
 "亡魂飞入腰间木棺",
 "落雷命中敌人或火球，整招落空重计",
 "同一群里两只灵狐各杀一敌",
 "小炉火星命中或兵器穿过三昧炉",
 "连续合拍松手，失拍重计",
]
static func aspect_hint(hero:int)->String:
	return ASPECT_ACTIONS[hero]+"，积满%d次召来%s。"%[ASPECT_GOALS[hero],BOSSES[hero]]
# Intervals relative to the basic period, beginning AFTER the first volley.
# The forge winds up over time; the guqin leaves a rest after each phrase.
const BOSS_RHYTHM = [
	[1.0], [1.14,.86], [.61,1.39], [.82,.90,1.28],
	[1.96,1.77,1.70,1.58], [.64,.64,1.72],
]
const BEADS=[Color("62ffa3"),Color("ffd67c"),Color("b8fffc")]
const COLORS = [Color("58eadf"), Color("ff526b"), Color("ffcd52"), Color("95f47a"), Color("67b9ff"), Color("cb9bfc")]
const SPEED = [550.0,500.0,400.0,450.0,400.0,480.0]
const FIRE = [0.25,0.20,0.15,0.16,0.16,0.18]
const CHARGE = [1.30,1.20,1.38,1.15,1.40,1.30]
const RECOVERY = [0.50,0.80,0.62,0.65,0.56,0.66]
# The parasol is already raised during charge. Throw on the next fixed
# step and let the wrist and sleeves follow it, without a second wind-up.
const RELEASE = [0.135,0.016666666666666666,0.18,0.155,0.14,0.12]
const DESC = [
 "松手时向前聚剑，向后分剑，平飞三剑并行。",
 "伞停后横飞约四分之一场，拉红线截一颗火球。",
 "蓄力横移画符，五雷沿笔迹依次落下。",
 "四狐分猎，再按蓄力键，合扑身前目标。",
 "两錾一锤，第三击震开一片。",
 "横移换五音。蓄力留弦，普攻触弦震敌，穿两弦分三路。",
]
# The last line belongs to the person on the painting, including mirror matches.
const AFTER_WIN = [
 "收剑，还赶得上晚酒。", "吉时已到。随我过桥。", "一笔落，万里晴。",
 "听，满山都在应我。", "这一炉，火候正好。", "一曲未尽，鹤已归来。",
]
const AFTER_LOSS = [
 "剑停了。我没停。", "叫你收线，没叫你收我！", "雷是好雷，落款写反了。",
 "铃在我头上！别扑！", "回手里！手里啊！", "余音绕脸，三日不绝。",
]
# The bout ended with both players still standing.
const AFTER_TIME = [
 "慢了半剑。酒倒还热。", "错过吉时了。", "还差最后一笔。",
 "收队啦，明日再追。", "火候差了一息。", "弦未尽，时辰到了。",
]
const TIPS = [
 "聚剑穿敌，分剑清两翼。松手前看青色剑路。",
 "横移牵红线截火。收伞断线后，伞影仍能守住原地。",
 "原地纵落五雷。想拦住一整排火球，蓄力时横着飞。",
 "四狐分头猎敌。对准火球再按蓄力，可让群狐合扑。",
 "蓄力小炉助攻。二档让铁花正中，三档飞锤落下后从炉后开火。",
 "松手留弦，普攻穿弦化波。弦震伤近敌，回亮后可再拨。",
]
const ART_HINT = [
 "前推聚剑　后退分剑", "伞定后横移　红线截火", "横移画符　五雷循迹",
 "放狐后再按蓄力　合猎", "两錾一锤　炉后淬兵", "普攻拨弦震敌　双弦分三路"
]
const DODGE_HINT = [
 "看裂隙，侧身让开剑路", "花从上来侧移，横穿花上下躲", "大符停住就离开那一列",
 "先引开狐火，再横切", "让开金刚琢折返的路线", "两侧来弦，上下换位"
]
const STAGES = ["云海仙山", "月夜古宅", "古木秘境", "玄岩深谷"]
const MODES = ["单人论剑", "同屏双人", "连战试炼", "演武场"]
const DIFFICULTIES = ["入门", "进阶", "宗师"]
