extends RefCounted
## The index is also the stable save-game ID. Casting times are in seconds.
const SWORD = 0
const BRIDE = 1
const SEAL = 2
const BEAST = 3
const FORGE = 4
const QIN = 5
const KEYS = ["jian", "bride", "seal", "beast", "forge", "qin"]
const NAMES = ["老剑修", "嫁衣女鬼", "符师", "御兽师", "炼器师", "老琴师"]
const TITLES = ["一苇渡江", "十里红妆", "落笔成雷", "百兽听铃", "机括千重", "弦外之音"]
# Full seconds on station. The initial rise does not spend this time.
const PARASOL_SECONDS=[.0,3.,4.,5.]
const RECALL_SPAN=.49
const FIRST_RECALL=1.30
const SKILLS = ["青莲剑歌", "引魂伞", "五雷正印", "灵狐逐月", "天工列阵", "寒江三叠"]
const EX = ["追风剑", "赤线劫", "落雷符", "狐火", "齿轮刃", "断弦"]
# The instant, stock-based defensive spell is independent of the charge ladder.
const BOMBS = ["一剑当年", "百鬼送嫁", "九霄雷敕", "九尾护主", "天地为炉", "一弦沧海"]
const BOMBS_DESC = [
 "白发掐诀，当年一剑斩云开。",
 "朱伞引路，开棺放魂，百鬼抬轿。",
 "挥毫落印，金龙引雷，敕符护体。",
 "铜铃一响，九尾现身，狐火相随。",
 "双轮合炉，熔金迸散，飞刃回护。",
 "横拨七弦，鹤起潮生，余音绕身。"
]
const BOSSES = ["剑冢", "冥灯", "雷公印", "吞月", "天枢", "洪钟"]
const BEADS=[Color("62ffa3"),Color("ffd67c"),Color("b8fffc")]
const COLORS = [Color("58eadf"), Color("ff526b"), Color("ffcd52"), Color("95f47a"), Color("67b9ff"), Color("cb9bfc")]
const SPEED = [550.0,500.0,400.0,450.0,400.0,480.0]
const FIRE = [0.25,0.20,0.15,0.16,0.13,0.18]
const CHARGE = [1.30,1.20,1.38,1.15,1.40,1.30]
const RECOVERY = [0.50,0.80,0.62,0.65,0.56,0.66]
const RELEASE = [0.135,0.175,0.18,0.155,0.14,0.12]
const DESC = [
 "拂袖引出三道剑气，沿平行剑路向前贯穿。",
 "拦截三、四、五秒，开伞时甩出两、三、五道红绫。",
 "飞符点中引雷，蓄力连降五道落雷符。",
 "催响铜铃，唤出四只灵狐，追猎分散的敌人。",
 "架起双轮机关，左右交替扫射十二枚火矢。",
 "轻拨琴弦，送出三重渐宽的弧形音浪。",
]
const TIPS = [
 "横移对准敌群中线，三剑能同时击穿多列。",
 "魂灯熄灭前，伞影仍能拦截。可以提前蓄下一击。",
 "提前半拍瞄准，雷印会从近向远依次引爆。",
 "在敌人散开时放出灵狐，便能腾出手来闪避。",
 "机关会留在施放的位置，可以和它们交叉射击。",
 "在敌人逼近时释放，连续音浪可卷入火球。",
]
const STAGES = ["云海仙山", "月夜古宅", "古木秘境", "玄岩深谷"]
const MODES = ["单人论剑", "同屏双人", "连战试炼", "演武场"]
const DIFFICULTIES = ["入门", "进阶", "宗师"]
