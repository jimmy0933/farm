class_name Data
## 數值表（dmg = 0 代表不會近身攻擊：殭屍只會圍過來，不咬人）。hit = [頭高, 頭半徑, 頭前移, 身半徑, 身高]
const FOE := {
	walker = {n = "殭屍", hp = 55.0, sp = 1.5, dmg = 0, hit = [1.69, .2, .09, .3, 1.5], pt = 10, gore = "9cc04f"},
	walker2 = {n = "殭屍", hp = 55.0, sp = 1.35, dmg = 0, hit = [1.69, .2, .09, .3, 1.5], pt = 10, gore = "9cc04f"},
	runner = {n = "狂奔殭屍", hp = 42.0, sp = 3.3, dmg = 0, hit = [1.69, .21, .09, .28, 1.5], pt = 15, gore = "9cc04f"},
	brute = {n = "胖殭屍", hp = 210.0, sp = 1.15, dmg = 0, hit = [1.98, .23, .1, .5, 1.8], pt = 40, gore = "7fae4c"},
	spitter = {n = "毒液怪", hp = 75.0, sp = 1.4, dmg = 6, hit = [1.25, .27, .25, .5, 1.65], pt = 25, gore = "d8698c"},
	bat = {n = "蝙蝠怪", hp = 26.0, sp = 3.3, dmg = 4, hit = [.05, .36, 0.0, .3, 0.0], pt = 12, fly = true, gore = "8d79a6"},
	slime = {n = "史萊姆", hp = 80.0, sp = 2.1, dmg = 5, hit = [0.0, 0.0, 0.0, .6, .85], pt = 20, gore = "4cc9b0"},
	mini = {n = "小史萊姆", hp = 24.0, sp = 2.8, dmg = 3, hit = [0.0, 0.0, 0.0, .4, .5], pt = 6, k = .55, model = "slime", gore = "4cc9b0"},
	troll = {n = "獨眼巨魔", boss = true, hp = 2000.0, sp = 1.7, dmg = 13, hit = [3.3, .42, .18, .95, 2.9], pt = 600, gore = "86b3b5"},
	king = {n = "殭屍王", boss = true, hp = 3400.0, sp = 1.9, dmg = 0, hit = [3.14, .38, .17, .62, 2.8], pt = 1200, gore = "b9d873"},
}
const GN := ["pistol", "shotgun", "smg", "rocket"]
const GUN := {
	pistol = {n = "手槍", cd = .2, dmg = 36.0, num = 1, mag = 12, load = 1.1, spread = .006, kick = .035, give = 0, max = 0, at = 1, pos = Vector3(.13, -.15, -.42), mz = -.27},
	shotgun = {n = "霰彈槍", cd = .8, dmg = 17.0, num = 8, mag = 6, load = 1.9, spread = .05, kick = .11, give = 18, max = 60, at = 2, pos = Vector3(.15, -.16, -.3), mz = -.73},
	smg = {n = "衝鋒槍", cd = .085, dmg = 21.0, num = 1, mag = 32, load = 1.5, spread = .02, kick = .022, give = 90, max = 320, at = 3, pos = Vector3(.14, -.17, -.36), mz = -.46},
	rocket = {n = "火箭筒", cd = .9, dmg = 330.0, num = 1, mag = 2, load = 2.2, spread = 0.0, kick = .14, give = 5, max = 18, at = 5, pos = Vector3(.2, -.15, -.26), mz = -.66},
}
const UP := {
	dmg = {n = "重裝彈頭", d = "槍枝傷害 +20%", max = 99}, rate = {n = "快速扳機", d = "射速 +15%", max = 99},
	load = {n = "俐落換彈", d = "換彈時間 −20%", max = 4}, mag = {n = "擴充彈匣", d = "彈匣容量 +30%", max = 4},
	hp = {n = "急救訓練", d = "最大生命 +25，並回復 40", max = 99}, speed = {n = "輕便跑鞋", d = "移動速度 +10%", max = 4},
	head = {n = "神射手", d = "爆頭傷害 +35%", max = 5}, pierce = {n = "穿甲彈", d = "子彈多穿透 1 個敵人", max = 3},
	leech = {n = "以戰養戰", d = "每擊殺一隻回復 2 點生命", max = 3}, nade = {n = "炸彈狂人", d = "手榴彈 +3，爆炸傷害 +25%", max = 99},
}
const LAST := 10
