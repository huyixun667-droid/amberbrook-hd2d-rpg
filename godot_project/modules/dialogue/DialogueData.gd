class_name DialogueData
extends RefCounted
## 100% Original Chinese RPG dialogue trees & metadata for all 7 NPCs
## (3 Tavern interior NPCs + 4 Town outdoor NPCs).

const NPC_PROFILES: Dictionary = {
	"mera": {
		"display_name": "梅拉",
		"role_title": "老板娘",
		"full_name": "老板娘 · 梅拉",
		"portrait": "res://modules/npcs/assets/portrait_mera.png",
		"sprite": "res://modules/npcs/assets/npc_mera_sheet.png",
		"accent": Color(0.95, 0.72, 0.36),
	},
	"lorn": {
		"display_name": "洛恩",
		"role_title": "吟游诗人",
		"full_name": "吟游诗人 · 洛恩",
		"portrait": "res://modules/npcs/assets/portrait_lorn.png",
		"sprite": "res://modules/npcs/assets/npc_lorn_sheet.png",
		"accent": Color(0.48, 0.88, 0.76),
	},
	"barton": {
		"display_name": "巴顿",
		"role_title": "老猎人",
		"full_name": "老猎人 · 巴顿",
		"portrait": "res://modules/npcs/assets/portrait_barton.png",
		"sprite": "res://modules/npcs/assets/npc_barton_sheet.png",
		"accent": Color(0.92, 0.68, 0.44),
	},
	"alan": {
		"display_name": "艾伦",
		"role_title": "镇口守卫",
		"full_name": "镇口守卫 · 艾伦",
		"portrait": "res://modules/npcs/assets/portrait_alan.png",
		"sprite": "res://modules/npcs/assets/npc_alan_sheet.png",
		"accent": Color(0.58, 0.78, 0.98),
	},
	"grey": {
		"display_name": "格雷",
		"role_title": "铁匠",
		"full_name": "铁匠 · 格雷",
		"portrait": "res://modules/npcs/assets/portrait_grey.png",
		"sprite": "res://modules/npcs/assets/npc_grey_sheet.png",
		"accent": Color(0.98, 0.60, 0.36),
	},
	"fiona": {
		"display_name": "菲奥娜",
		"role_title": "草药师",
		"full_name": "草药师 · 菲奥娜",
		"portrait": "res://modules/npcs/assets/portrait_fiona.png",
		"sprite": "res://modules/npcs/assets/npc_fiona_sheet.png",
		"accent": Color(0.52, 0.94, 0.72),
	},
	"otto": {
		"display_name": "老奥托",
		"role_title": "微光镇长",
		"full_name": "镇长 · 老奥托",
		"portrait": "res://modules/npcs/assets/portrait_otto.png",
		"sprite": "res://modules/npcs/assets/npc_otto_sheet.png",
		"accent": Color(0.96, 0.80, 0.42),
	},
}


static func get_profile(npc_id: String) -> Dictionary:
	return NPC_PROFILES.get(npc_id, {
		"display_name": npc_id,
		"role_title": "旅人",
		"full_name": npc_id,
		"portrait": "res://modules/npcs/assets/portrait_player.png",
		"sprite": "res://modules/npcs/assets/npc_player_sheet.png",
		"accent": Color(0.92, 0.78, 0.46),
	})


static func get_dialogue_for_npc(npc_id: String) -> Dictionary:
	var count := StoryProgress.get_talk_count(npc_id)
	var has_clue: bool = bool(StoryProgress.get_flag("tavern_clue_heard", false))
	var has_comm: bool = bool(StoryProgress.get_flag("otto_commission_accepted", false))
	var has_tips: bool = bool(StoryProgress.get_flag("hunter_tips_received", false))
	var boss_done: bool = bool(StoryProgress.get_flag("boss_defeated", false))

	if boss_done:
		return _victory_dialogue(npc_id)

	match npc_id:
		"mera":
			return _mera_dialogue(count, has_clue, has_comm)
		"lorn":
			return _lorn_dialogue(count, has_clue)
		"barton":
			return _barton_dialogue(count, has_tips)
		"alan":
			return _alan_dialogue(count, has_clue, has_comm)
		"grey":
			return _grey_dialogue(count, has_tips, has_comm)
		"fiona":
			return _fiona_dialogue(count, has_clue, has_comm)
		"otto":
			return _otto_dialogue(count, has_clue, has_comm)
		_:
			return {
				"start": {
					"speaker": npc_id,
					"text": "微风轻拂微光镇，愿你的旅途一路顺风。",
					"next": "",
				}
			}


static func _victory_dialogue(npc_id: String) -> Dictionary:
	match npc_id:
		"otto":
			return {
				"start": {
					"speaker": "otto",
					"text": "英雄归来了！你竟然平息了月影祭坛的「幽林古灵·荆棘守卫」——镇上的青雾已经渐渐散去，琥珀溪镇全体居民向你致敬！",
					"next": "otto_v2",
				},
				"otto_v2": {
					"speaker": "otto",
					"text": "若你还想重温古林祭坛的试炼，北侧幽光林道的大门随时为你敞开。",
					"next": "",
				},
			}
		"mera":
			return {
				"start": {
					"speaker": "mera",
					"text": "快进来坐！听说你击败了林道深处的荆棘守卫，整座酒馆都在传颂你的壮举——今晚暖蜜麦酒管够，全算老板娘请客！",
					"next": "",
				}
			}
		"lorn":
			return {
				"start": {
					"speaker": "lorn",
					"text": "太棒了！我正为你谱写一首新诗《琥珀溪与月影之剑》，听听这欢快的鲁特琴尾音吧！",
					"action": "play_bard_lute",
					"next": "",
				}
			}
		"barton":
			return {
				"start": {
					"speaker": "barton",
					"text": "哈，击碎三层护盾一举制胜？不愧是我看中的好苗子！古林的古老灵脉总算恢复宁静了。",
					"next": "",
				}
			}
		"alan":
			return {
				"start": {
					"speaker": "alan",
					"text": "敬礼，旅人！北侧林道不再有危险的妖雾，镇口终于恢复了往日的祥和，多亏了你！",
					"next": "",
				}
			}
		"grey":
			return {
				"start": {
					"speaker": "grey",
					"text": "听说连荆棘守卫的古木甲壳都被你斩破了！痛快！以后随时来我这儿免费保养剑刃！",
					"next": "",
				}
			}
		"fiona":
			return {
				"start": {
					"speaker": "fiona",
					"text": "欢迎平安归来！溪畔的月露花与萤露草重新绽放得无比柔和，我已经泡好月露花茶等你啦！",
					"next": "",
				}
			}
		_:
			return {
				"start": {
					"speaker": npc_id,
					"text": "感谢你守护了琥珀溪镇与幽光林道的安宁！",
					"next": "",
				}
			}


static func _mera_dialogue(count: int, has_clue: bool, has_comm: bool) -> Dictionary:
	var greeting := "欢迎来到「暖炉旅馆」，远道而来的旅人！外头山风渐凉，先来炉火旁暖暖身子吧。"
	if has_comm:
		greeting = "听说老奥托镇长已经托付你去北边探查了？路上千万小心，旅馆的炉火会一直为你留着。"
	elif count > 0 and has_clue:
		greeting = "又见面啦，旅人！关于北侧林道的事，你可以再去广场找老奥托镇长商量，也可以多听听洛恩和巴顿的说法。"
	elif count > 0:
		greeting = "欢迎回来！今天想喝点热麦酒，还是打听镇上的新鲜事？"

	return {
		"start": {
			"speaker": "mera",
			"text": greeting,
			"choices": [
				{"text": "打听小镇近况与林道异动", "next": "clue_1"},
				{"text": "点一杯招牌暖蜜麦酒", "next": "drink"},
				{"text": "聊聊旅馆里的熟客们", "next": "guests"},
				{"text": "我先四处看看", "next": "bye"},
			],
		},
		"clue_1": {
			"speaker": "mera",
			"text": "说起来，这半个月镇北的「幽光林道」确实不太安宁……每到黄昏，林深处就会飘出淡青色的雾气，伴着像风铃一样的回响。",
			"next": "clue_2",
		},
		"clue_2": {
			"speaker": "mera",
			"text": "采药人和樵夫都不敢靠近石拱门那边了。大伙儿都在议论，是不是沉睡多年的「古老林灵」被什么惊动了。",
			"set_flags": {"tavern_clue_heard": true},
			"next": "clue_3",
		},
		"clue_3": {
			"speaker": "mera",
			"text": "你若对林道有兴趣，不妨先问问壁炉边的吟游诗人洛恩和角落的老猎人巴顿，再去广场见见镇长老奥托，他正愁找不到可靠的调查者呢！",
			"next": "",
		},
		"drink": {
			"speaker": "mera",
			"text": "好嘞！刚温好的微光镇蜜酿麦酒，带一点松针与蜂蜜的甜香——第一杯算我请客，愿暖意伴你前行！",
			"next": "",
		},
		"guests": {
			"speaker": "mera",
			"text": "壁炉旁拨弄鲁特琴的是吟游诗人洛恩，熟知这一带的古老歌谣；东边木桌那位是老猎人巴顿，林子里的路数没人比他更清楚。",
			"next": "",
		},
		"bye": {
			"speaker": "mera",
			"text": "随时欢迎你来柜台聊聊天，壁炉的柴火整夜都不会熄。",
			"next": "",
		},
	}


static func _lorn_dialogue(count: int, has_clue: bool) -> Dictionary:
	var opening := "叮咚——哦，一位眼神清澈的旅人！正巧我新谱了一段曲子，要听听森林与星光的传说，还是点一首暖炉小调？"
	if count > 0 and has_clue:
		opening = "你已经听说幽光林道的传闻了吧？微风把古老的旋律吹回了微光镇，需要我再为你弹奏一曲吗？"
	elif count > 0:
		opening = "炉火映照着琴弦，多适合讲故事的夜晚。想听点什么呢，朋友？"

	return {
		"start": {
			"speaker": "lorn",
			"text": opening,
			"choices": [
				{"text": "请弹奏一曲《暖炉微光》", "next": "song_1", "action": "play_bard_lute"},
				{"text": "讲述「古老林灵」的森林传说", "next": "legend_1"},
				{"text": "改天再听你吟唱", "next": "bye"},
			],
		},
		"song_1": {
			"speaker": "lorn",
			"text": "「琥珀炉火跃窗棂，松风轻叩旧木门；青苔幽处星河落，莫忘归途点灯人……」",
			"set_flags": {"heard_bard_song": true},
			"next": "song_2",
		},
		"song_2": {
			"speaker": "lorn",
			"text": "哈哈，希望这曲鲁特琴小调能洗去你的风尘！若你真的踏入幽光林道，回来一定要把见闻讲给我写进新诗里。",
			"next": "",
		},
		"legend_1": {
			"speaker": "lorn",
			"text": "在微光镇立村之前，北侧山谷曾有一位守护林木的「古老林灵」。每当林间失衡，林道上的青苔便会发出幽蓝荧光，指引能倾听风声的旅人。",
			"set_flags": {"tavern_clue_heard": true},
			"next": "legend_2",
		},
		"legend_2": {
			"speaker": "lorn",
			"text": "如今荧光再度在雾中亮起，或许并非灾厄，而是林灵在呼唤回应……不过，雾里的古代守卫可不会轻易放陌生人通行。",
			"next": "",
		},
		"bye": {
			"speaker": "lorn",
			"text": "好说好说，我的琴弦随时为懂故事的人留着。",
			"next": "",
		},
	}


static func _barton_dialogue(count: int, has_tips: bool) -> Dictionary:
	var opening := "哼，生面孔。看你的靴子沾着远山的泥，是准备往北边林道去吗？"
	if has_tips:
		opening = "记住我说过的话：林雾里的古代守卫蓄力时核心会发亮，别贪刀，看准空档再反击。"
	elif count > 0:
		opening = "还没动身？若要去林道，把补给和招式都备齐了再上路。"

	return {
		"start": {
			"speaker": "barton",
			"text": opening,
			"choices": [
				{"text": "请教幽光林道的战斗与生存建议", "next": "tips_1"},
				{"text": "林雾里的荧光植物与守卫危险吗？", "next": "warn_1"},
				{"text": "谢谢提醒，我只是来打声招呼", "next": "bye"},
			],
		},
		"tips_1": {
			"speaker": "barton",
			"text": "听好了：幽光林道深处雾气很重，视野受限，沿着发青光的苔石路走才不会迷失方向。",
			"set_flags": {"hunter_tips_received": true, "tavern_clue_heard": true},
			"next": "tips_2",
		},
		"tips_2": {
			"speaker": "barton",
			"text": "要是撞上雾中的古代石木守卫，千万别硬顶它的重击！它挥击前纹路会泛出橙红光芒，侧步闪开后再趁硬直出击，就能稳稳占得上风。",
			"next": "",
		},
		"warn_1": {
			"speaker": "barton",
			"text": "那些荧光草本身无毒，草药师菲奥娜还拿它们配药呢。真正棘手的是徘徊在林道石坛附近的古代守卫，前天把我的一把猎弓都震裂了。",
			"set_flags": {"tavern_clue_heard": true},
			"next": "",
		},
		"bye": {
			"speaker": "barton",
			"text": "嗯，保持警觉总是好事。活着回来我请你喝一杯烈酒。",
			"next": "",
		},
	}


static func _alan_dialogue(count: int, has_clue: bool, has_comm: bool) -> Dictionary:
	if has_comm:
		return {
			"start": {
				"speaker": "alan",
				"text": "镇长已经把调查北侧林道的委托交给你了？太好了！北口哨岗这边我会替你守好后路，祝你凯旋！",
				"next": "",
			}
		}
	if count > 0 and has_clue:
		return {
			"start": {
				"speaker": "alan",
				"text": "从暖炉旅馆打听到幽光林道的动静了吗？广场那边的老奥托镇长一直在等你这样身手利落的旅人呢。",
				"next": "",
			}
		}
	return {
		"start": {
			"speaker": "alan",
			"text": "站住——啊，原来是新来的旅人！欢迎来到微光镇，我是镇口守卫艾伦。",
			"next": "guide",
		},
		"guide": {
			"speaker": "alan",
			"text": "镇上气氛一向祥和，就是北边林道最近起了古怪的荧光雾。建议你先去「暖炉旅馆」歇脚，老板娘梅拉的消息最灵通！",
			"next": "",
		},
	}


static func _grey_dialogue(count: int, has_tips: bool, has_comm: bool) -> Dictionary:
	var intro := "叮当、叮当！呼……炉火正旺呢。旅人，需要打磨一下兵刃，还是来看看我新锻的防具？"
	if has_comm:
		intro = "听说你要去北侧幽光林道查探？我刚用寒泉水淬好了一批精钢刃口，带上十足的信心去闯吧！"
	elif has_tips:
		intro = "老猎人巴顿都给你传授林道对敌心得了？那家伙眼光可挑剔得很，看来你绝非寻常旅人！"
	elif count > 0:
		intro = "武器就像老伙计，趁手才靠得住。镇北森林遗迹的古老矿石，真叫人好奇啊……"

	return {
		"start": {
			"speaker": "grey",
			"text": intro,
			"choices": [
				{"text": "聊聊森林遗迹与武器整备", "next": "forge"},
				{"text": "你最近听到北边林道的动静了吗？", "next": "rumor"},
				{"text": "打扰你打铁了，回头见", "next": "bye"},
			],
		},
		"forge": {
			"speaker": "grey",
			"text": "听说林道深处的遗迹守卫覆盖着青铜与古木甲壳，普通钝器很难破防。出招前看清破绽、稳扎稳打，比蛮力管用得多！",
			"next": "",
		},
		"rumor": {
			"speaker": "grey",
			"text": "夜里收工时，我总能听见北坡传来低沉的嗡鸣，像是沉睡百年的石门在缓缓转动。镇长老奥托正为此事发愁呢。",
			"next": "",
		},
		"bye": {
			"speaker": "grey",
			"text": "哈哈，随时来我炉子旁烤烤火！",
			"next": "",
		},
	}


static func _fiona_dialogue(count: int, has_clue: bool, has_comm: bool) -> Dictionary:
	var intro := "呀，小心别踩到这丛刚移栽的月露花！你好呀旅人，我是微光镇的草药师菲奥娜。"
	if has_comm:
		intro = "你要替镇长前往幽光林道了吗？如果在溪畔看到发着淡青微光的「萤露草」，记得采些防身，它的香气能安抚躁动的林间气息。"
	elif count > 0 and has_clue:
		intro = "你也听说了幽光林道的异象呀……其实荧光草药开得越盛，越说明古老林灵的力量正在苏醒呢。"

	return {
		"start": {
			"speaker": "fiona",
			"text": intro,
			"choices": [
				{"text": "请教林道里荧光草药的用途", "next": "herb"},
				{"text": "水岸边的花坛真漂亮", "next": "garden"},
			],
		},
		"herb": {
			"speaker": "fiona",
			"text": "幽光林道生长的「萤露草」和「星苔」能炼制回复体力的草药膏。它们平时只微弱发光，这阵子却亮得像小灯笼，准是林灵的灵脉涌动起来了！",
			"next": "",
		},
		"garden": {
			"speaker": "fiona",
			"text": "谢谢夸奖！微光镇的溪水清甜，最适合培育草药了。等你平安从林道归来，我泡一壶月露花茶请你喝！",
			"next": "",
		},
	}


static func _otto_dialogue(count: int, has_clue: bool, has_comm: bool) -> Dictionary:
	if has_comm:
		return {
			"start": {
				"speaker": "otto",
				"text": "微光镇的安宁就拜托你了，年轻的旅人！北侧「幽光林道」的入口就在广场北面，一路多加小心。",
				"next": "",
			}
		}

	if has_clue:
		return {
			"start": {
				"speaker": "otto",
				"text": "哦！你就是大家提起的那位热心旅人吧？看你的神情，已经在暖炉旅馆听说了北侧「幽光林道」的异象。",
				"next": "otto_ask",
			},
			"otto_ask": {
				"speaker": "otto",
				"text": "连日来林雾越来越浓，商路受阻，镇民们都很担忧。老夫想正式委托你前往北侧幽光林道，查明「古老林灵」异动的真相——你愿意接受吗？",
				"choices": [
					{"text": "我接受委托！立即准备前往幽光林道", "next": "accept"},
					{"text": "我再在镇上多做些准备", "next": "later"},
				],
			},
			"accept": {
				"speaker": "otto",
				"text": "太感谢你了！这是微光镇的通行信物。无论林道深处等待着什么，镇上所有人都祝福你平安归来！",
				"set_flags": {"otto_commission_accepted": true, "forest_path_unlocked": true},
				"next": "",
			},
			"later": {
				"speaker": "otto",
				"text": "稳重行事是好事。你可以在镇上找铁匠格雷、草药师菲奥娜聊聊，准备妥当再来找我吧。",
				"next": "",
			},
		}

	var first_text := "你好，远方的旅人，我是微光镇的镇长老奥托。欢迎在这座宁静的小镇稍作停留。"
	if count > 0:
		first_text = "又见面了，旅人。关于镇北林道的荧光雾气，你若去过暖炉旅馆打听详情，随时可以来接下调查委托。"

	return {
		"start": {
			"speaker": "otto",
			"text": first_text,
			"next": "otto_hint",
		},
		"otto_hint": {
			"speaker": "otto",
			"text": "说来惭愧，镇北的「幽光林道」近来每夜雾光弥漫，老夫正想找人前去探查。你要是感兴趣，可以先去「暖炉旅馆」听听梅拉与巴顿掌握的线索，或直接向我接下委托。",
			"choices": [
				{"text": "我愿意直接接下探索北侧林道的委托", "next": "accept_direct"},
				{"text": "好的，我先去酒馆和镇上打听打听", "next": "explore_first"},
			],
		},
		"accept_direct": {
			"speaker": "otto",
			"text": "好魄力！那老夫便正式委托你前往镇北的「幽光林道」查明异象源头。出发前也别忘了去暖炉旅馆向老猎人巴顿讨教几招！",
			"set_flags": {"otto_commission_accepted": true, "forest_path_unlocked": true},
			"next": "",
		},
		"explore_first": {
			"speaker": "otto",
			"text": "去吧，镇上的人都很友善，多听听大家的见闻总没错。",
			"next": "",
		},
	}
