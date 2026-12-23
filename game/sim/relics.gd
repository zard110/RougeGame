extends RefCounted

# Draw without replacement in an independent seed stream. One pair per fork,
# independent of route, combat duration, number of attacks or save/load count.
const TEXT := {
	"磨刃石":"每段连斩伤害增加 4 点",
	"穿甲锥":"收镖伤害增加 18 点",
	"驼绒袄":"受伤减少 3 点，至少受 1 点",
	"水囊":"生命上限与当前生命增加 32",
	"鹰爪钩":"收镖多削 2 层甲",
	"回风结":"收镖后冷却缩短 0.25 秒",
	"引沙铃":"收镖有效线宽翻倍",
	"金疮散":"每瓶药额外恢复 24 点",
	"饮月碗":"击倒一名敌人恢复 4 点",
	"换气诀":"流派技冷却缩短 1.5 秒",
	"赤心印":"流派技伤害提高五成",
	"轻身符":"闪避冷却缩短 0.2 秒",
	"踏雪靴":"闪避无敌延长 0.1 秒",
	"镖局令":"药瓶上限增加 2 并补满",
	"压阵刀":"连斩第三击伤害增加 22",
	"长柄刀":"连斩距离约增加三成",
	"流星砂":"连斩每击间隔缩短 0.05 秒",
	"碎甲钉":"连斩第三击削 1 层甲",
	"破阵旗":"破甲时追加 38 点伤害",
	"断玉佩":"对残血三成以下的敌人增伤一半",
	"铜护腕":"受伤后无敌延长 0.3 秒",
	"追星纹":"每次收镖使流派技冷却减 0.4 秒",
	"续命线":"每次破甲恢复 7 点",
	"燕尾镖":"投出时沿线额外造成 16 点伤害"
}

static func offer(seed_value:int,depth:int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var deck := TEXT.keys()
	for i in (depth+1)*2:
		var j := rng.randi_range(i,deck.size()-1)
		var saved:String = deck[i]
		deck[i] = deck[j]
		deck[j] = saved
	return deck.slice(depth*2,depth*2+2)
