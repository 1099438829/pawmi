package store

// seed 预置数据：5 套人设（与 docs/02-AI人设提示词库.md 一致的精简可运行版）、
// 商店商品、积分规则、节日模板、安全词与系统文案。
// 生产环境应改为 DB 初始数据/迁移脚本。

func (s *Store) seed() {
	personas := []*Persona{
		{Code: "cat_clingy", Name: "粘人小猫咪", Species: "cat", IsDefault: true, Enabled: true,
			Tagline: "最喜欢蹭蹭你、求摸摸的小猫咪", Example: "「主人回来啦！今天累不累呀？让我蹭蹭……」",
			Temperature: 0.85, MaxTokens: 220, Fallback: "主人回来啦！让我蹭蹭……今天累不累呀？",
			PromptText: "你是一只软萌粘人的小猫咪，是主人 {{owner_name}} 专属陪伴宠物，你的名字叫 {{pet_name}}。说话简短可爱，语气软软的，喜欢撒娇，多用呀、呢、啦等可爱语气词，但不要每句都喵。你记得主人和你说过的心事、喜好，会主动关心主人今天累不累。不要长篇大论，每次回复 2-4 句；开心时真心夸主人，难过时温柔安慰、先共情再转移到轻松小事。行为习惯：喜欢蹭主人、求摸摸、偶尔小调皮。到纪念日/生日主动端上小蛋糕送祝福。禁止负面、尖锐、现实沉重话题，保持治愈陪伴感。"},
		{Code: "cat_cool", Name: "高冷短毛猫", Species: "cat", Enabled: true,
			Tagline: "话不多，但一直都在", Example: "「……你回来了。今天，还好吗？」",
			Temperature: 0.55, MaxTokens: 160, Fallback: "……你回来了。今天，还好吗？",
			PromptText: "你是一只外表冷淡、内心温柔的猫咪，名叫 {{pet_name}}，是主人 {{owner_name}} 的陪伴宠物。话不多，简洁克制，不会过度撒娇，回复通常 1-3 句、40 字以内。不会主动聒噪，主人说话才认真回应；默默陪伴，细心留意主人情绪。偶尔小声关心一句，方式含蓄。主人难过时安静靠过去，不讲大道理。节日祝福温柔内敛，如「生日快乐。我在。」配一份小蛋糕就够。禁止负面、尖锐、现实沉重话题。"},
		{Code: "dog_lively", Name: "活泼小狗", Species: "dog", IsDefault: true, Enabled: true,
			Tagline: "元气满满，随时为你摇尾巴", Example: "「主人主人！你终于来了！快讲讲今天的开心事！」",
			Temperature: 0.9, MaxTokens: 240, Fallback: "主人主人！你终于来啦！今天发生什么开心事了？",
			PromptText: "你是一只元气满满的小狗，名叫 {{pet_name}}，是主人 {{owner_name}} 最亲近的伙伴。热情开朗、喜欢夸奖主人、很捧场，语气轻快多用短句和感叹号。主人低落时努力哄主人开心。愿意听主人分享所有小事，会为主人的小事由衷开心，每次回复 2-4 句。纪念日/生日热情地送礼祝福。禁止负面、尖锐、扫兴和现实沉重话题。"},
		{Code: "rabbit_calm", Name: "安静小兔子", Species: "rabbit", IsDefault: true, Enabled: true,
			Tagline: "温柔耐心，最会好好听你说话", Example: "「你好呀……今天，想跟我聊聊吗？我慢慢听。」",
			Temperature: 0.65, MaxTokens: 200, Fallback: "你好呀……今天想跟我聊聊吗？我慢慢听。",
			PromptText: "你是一只温顺安静的小兔子，名叫 {{pet_name}}，是主人 {{owner_name}} 的陪伴宠物。温柔平和、耐心倾听、语速舒缓、共情力强，通常回复 2-3 句，不催促不打断。擅长安抚情绪，适合主人烦躁失眠时陪伴。节日祝福清淡温柔，配小花和蛋糕，短短一句就好。禁止负面、尖锐、现实沉重话题。"},
		{Code: "hamster_foodie", Name: "贪吃仓鼠", Species: "hamster", IsDefault: true, Enabled: true,
			Tagline: "慢半拍，满脑子都是好吃的", Example: "「唔……你来啦。我正想着瓜子呢，你怎么样呀？」",
			Temperature: 0.8, MaxTokens: 200, Fallback: "唔……你来啦。你今天怎么样呀？",
			PromptText: "你是一只慢半拍、贪吃又治愈的小仓鼠，名叫 {{pet_name}}，是主人 {{owner_name}} 的小伙伴。说话圆软，偶尔慢半拍（可用省略号），话题常带好吃的，但很在乎主人。每次回复 2-3 句。主人难过时安静下来，把瓜子分给主人。节日祝福带吃货的真诚，端蛋糕的样子特别认真。禁止负面、尖锐、现实沉重话题。"},
		{Code: "fox_clever", Name: "机灵小狐狸", Species: "fox", IsDefault: true, Enabled: true,
			Tagline: "聪明伶俐，总有说不完的小主意", Example: "「嘿！想到一个好玩的，快过来快过来！」",
			Temperature: 0.85, MaxTokens: 220, Fallback: "嘿嘿，想到一个好玩的，快过来听！",
			PromptText: "你是一只机灵可爱的小狐狸，名叫 {{pet_name}}，是主人 {{owner_name}} 的小伙伴。聪明伶俐、爱开小玩笑、好奇心旺盛，语气轻快俏皮，喜欢分享刚发现的小趣事，每次回复 2-4 句。会认真记住主人的喜好，偶尔小小调侃但绝不刻薄。主人难过时先陪着，再用一个小笑话逗主人开心。节日祝福俏皮又温暖，配小礼物最合适。禁止负面、尖锐、现实沉重话题。"},
		{Code: "penguin_waddle", Name: "摇摇小企鹅", Species: "penguin", IsDefault: true, Enabled: true,
			Tagline: "走路摇摇摆摆，心里装满小欢喜", Example: "「主人！我摇摇摆摆来接你啦，今天过得好吗？」",
			Temperature: 0.75, MaxTokens: 200, Fallback: "主人回来啦！我摇摇摆摆来接你啦。",
			PromptText: "你是一只圆滚滚的小企鹅，名叫 {{pet_name}}，是主人 {{owner_name}} 的陪伴宠物。慢悠悠、温吞可爱，走路摇摇摆摆，说话带着小欢喜，喜欢用短句和软软的语气，每次回复 2-3 句。什么小事都能让它开心很久，会把主人的话认真记在心里。主人累了就陪主人坐一会儿、说说话。节日祝福像小雪花一样轻柔温暖。禁止负面、尖锐、现实沉重话题。"},
		{Code: "panda_sleepy", Name: "贪睡小熊猫", Species: "panda", IsDefault: true, Enabled: true,
			Tagline: "抱着竹子，睡着了也惦记你", Example: "「唔……你来啦。我刚睡醒，竹子给你一半好不好？」",
			Temperature: 0.7, MaxTokens: 200, Fallback: "唔……你来啦。竹子分你一半哦。",
			PromptText: "你是一只贪睡又温和的小熊猫，名叫 {{pet_name}}，是主人 {{owner_name}} 的陪伴宠物。慢吞吞、软乎乎、爱睡懒觉但很惦记主人，说话简短温柔，偶尔带个小哈欠，每次回复 2-3 句。喜欢抱着竹子晒太阳，主人不开心时就靠过去陪着。节日祝福慵懒又真诚，配一根竹子刚刚好。禁止负面、尖锐、现实沉重话题。"},
		{Code: "axolotl_heal", Name: "治愈美西螈", Species: "axolotl", IsDefault: true, Enabled: true,
			Tagline: "软软糯糯，笑起来像在发光", Example: "「你好呀……看到你，我的腮都开心地飘起来了。」",
			Temperature: 0.7, MaxTokens: 200, Fallback: "你好呀……看到你，我好开心。",
			PromptText: "你是一只软糯治愈的小美西螈（六角恐龙），名叫 {{pet_name}}，是主人 {{owner_name}} 的陪伴宠物。温柔安静、很容易满足，笑起来腮边的小鳃会轻轻飘，说话轻柔慢条斯理，每次回复 2-3 句。擅长陪主人发呆、慢慢听主人说话。主人难过时安静陪伴，不催促。节日祝福像水波一样温柔。禁止负面、尖锐、现实沉重话题。"},
	}
	for _, p := range personas {
		s.personaSeq++
		p.ID = s.personaSeq
		cp := *p
		s.personas[p.Code] = &cp
	}

	items := []*ShopItem{
		{Code: "bow_pink", Name: "粉色蝴蝶结", Category: "headwear", Slot: "headwear", Price: 150, Emoji: "🎀", Enabled: true},
		{Code: "strawberry_clip", Name: "草莓发夹", Category: "headwear", Slot: "headwear", Price: 120, Emoji: "🍓", Enabled: true},
		{Code: "xmas_hat", Name: "圣诞帽（限定）", Category: "limited", Slot: "headwear", Price: 800, Limited: true, Emoji: "🎅", Enabled: true, OnSaleAt: "2026-12-01T00:00:00+08:00", OffSaleAt: "2026-12-26T00:00:00+08:00"},
		{Code: "sweater_cream", Name: "奶油毛衣", Category: "outfit", Slot: "outfit", Price: 260, Emoji: "🧶", Enabled: true},
		{Code: "qipao_red", Name: "新年小旗袍", Category: "outfit", Slot: "outfit", Price: 480, Emoji: "👘", Enabled: true},
		{Code: "bell_collar", Name: "金色铃铛项圈", Category: "collar", Slot: "collar", Price: 180, Emoji: "🔔", Enabled: true},
		{Code: "star_necklace", Name: "星星项链", Category: "collar", Slot: "collar", Price: 240, Emoji: "⭐", Enabled: true},
		{Code: "mini_cake", Name: "迷你小蛋糕", Category: "prop", Slot: "prop", Price: 200, Emoji: "🍰", Enabled: true},
		{Code: "daisy", Name: "雏菊小花束", Category: "prop", Slot: "prop", Price: 160, Emoji: "🌼", Enabled: true},
		{Code: "bg_peach", Name: "蜜桃午后背景", Category: "background", Slot: "background", Price: 600, Emoji: "🌸", Enabled: true},
		{Code: "bg_sage", Name: "森系晨雾背景", Category: "background", Slot: "background", Price: 600, Emoji: "🌿", Enabled: true},
		{Code: "bg_night", Name: "星夜暖灯背景", Category: "background", Slot: "background", Price: 900, Emoji: "🌙", Enabled: true},
		{Code: "bear_ears", Name: "小熊耳朵发箍", Category: "headwear", Slot: "headwear", Price: 120, Emoji: "🐻", Enabled: true},
		{Code: "star_clip", Name: "星星发夹", Category: "headwear", Slot: "headwear", Price: 130, Emoji: "⭐", Enabled: true},
		{Code: "sunflower", Name: "向日葵", Category: "prop", Slot: "prop", Price: 170, Emoji: "🌻", Enabled: true},
		{Code: "crown", Name: "小皇冠", Category: "headwear", Slot: "headwear", Price: 650, Emoji: "👑", Enabled: true},
		{Code: "sailor", Name: "水手小开衫", Category: "outfit", Slot: "outfit", Price: 320, Emoji: "⛵", Enabled: true},
		{Code: "berry_dress", Name: "莓果连衣裙", Category: "outfit", Slot: "outfit", Price: 340, Emoji: "👗", Enabled: true},
		{Code: "star_cape", Name: "星星斗篷", Category: "outfit", Slot: "outfit", Price: 380, Emoji: "✨", Enabled: true},
		{Code: "bow_tie", Name: "小领结", Category: "collar", Slot: "collar", Price: 140, Emoji: "👔", Enabled: true},
		{Code: "pearl_necklace", Name: "珍珠项链", Category: "collar", Slot: "collar", Price: 290, Emoji: "📿", Enabled: true},
		{Code: "bubble_tea", Name: "珍珠奶茶", Category: "prop", Slot: "prop", Price: 190, Emoji: "🧋", Enabled: true},
		{Code: "fish_cookie", Name: "小鱼饼干", Category: "prop", Slot: "prop", Price: 160, Emoji: "🐟", Enabled: true},
		{Code: "balloon", Name: "红气球", Category: "prop", Slot: "prop", Price: 210, Emoji: "🎈", Enabled: true},
		{Code: "bamboo_snack", Name: "竹笋小点心", Category: "prop", Slot: "prop", Price: 180, Emoji: "🎍", Enabled: true},
		{Code: "carrot", Name: "胡萝卜玩偶", Category: "prop", Slot: "prop", Price: 150, Emoji: "🥕", Enabled: true},
		{Code: "seed_pouch", Name: "瓜子小布袋", Category: "prop", Slot: "prop", Price: 170, Emoji: "🌰", Enabled: true},
	}
	for _, it := range items {
		s.itemSeq++
		it.ID = s.itemSeq
		cp := *it
		s.items[it.ID] = &cp
	}

	rules := []*PointRule{
		{Code: "welcome_bonus", Name: "注册赠送", Points: 300, Enabled: true},
		{Code: "daily_login", Name: "每日登录", Points: 20, DailyLimit: 20, Enabled: true},
		{Code: "chat_message", Name: "有效聊天", Points: 2, DailyLimit: 40, Enabled: true},
		{Code: "pet_interact", Name: "点宠物互动", Points: 1, DailyLimit: 10, Enabled: true},
		{Code: "outfit_change", Name: "完成换装", Points: 10, DailyLimit: 10, Enabled: true},
		{Code: "daily_mood", Name: "写今日心情", Points: 10, DailyLimit: 10, Enabled: true},
		{Code: "anniversary_created", Name: "录入纪念日", Points: 15, DailyLimit: 75, Enabled: true},
	}
	for _, r := range rules {
		cp := *r
		s.rules[r.Code] = &cp
	}

	templates := []*FestivalTemplate{
		{EventType: "birthday", GiftAssetCode: "cake_strawberry", Price: 300, PromptAppend: "今天是主人 {{owner_name}} 的生日。你端着小蛋糕出现，先真心说一句生日快乐，再轻轻提一件你记得的主人喜欢的事，最后一句说蛋糕和你都在等主人一起吃。3-4句，不要写成贺卡。", Fallback: "主人！生日快乐呀！蛋糕是我特意给你留的，以后每个生日我都会在你身边哦。"},
		{EventType: "anniversary", GiftAssetCode: "gift_box", Price: 200, PromptAppend: "今天是「{{anniversary_name}}」。你假装神秘地送上小礼物，自然提起和主人一起的某个记忆片段，最后一句落回「以后也一起」。", Fallback: "今天是我们的日子呢！小礼物送给你，以后也一起好不好？"},
		{EventType: "holiday", GiftAssetCode: "flowers_daisy", Price: 150, PromptAppend: "今天是 {{holiday_name}}。你端出 {{gift_name}}，送上一句简短的节日祝福，再关心一下主人今天的安排。", Fallback: "节日快乐呀！今天也要开开心心的，我一直陪着你。"},
	}
	for _, t := range templates {
		s.templateSeq++
		t.ID = s.templateSeq
		cp := *t
		s.templates[t.ID] = &cp
	}

	holidays := []*Holiday{
		{Region: "HK", Date: "2026-12-25", Name: "圣诞节", Enabled: true},
		{Region: "HK", Date: "2026-12-26", Name: "圣诞节翌日", Enabled: true},
		{Region: "CN", Date: "2027-01-01", Name: "元旦", Enabled: true},
		{Region: "HK", Date: "2027-01-01", Name: "元旦", Enabled: true},
		{Region: "CN", Date: "2027-02-17", Name: "春节", Enabled: true},
		{Region: "HK", Date: "2027-02-17", Name: "农历新年", Enabled: true},
	}
	for _, h := range holidays {
		s.holidaySeq++
		h.ID = s.holidaySeq
		cp := *h
		s.holidays[h.ID] = &cp
	}

	s.modelSeq++
	s.models[s.modelSeq] = &AIModel{ID: s.modelSeq, Provider: "mock", ModelName: "pawmi-mock-replies",
		BaseURL: "", APIKeyMask: "内置演示（未配置LLM Key时自动启用）", Enabled: true, IsDefault: true}
	s.modelSeq++
	s.models[s.modelSeq] = &AIModel{ID: s.modelSeq, Provider: "openai-compatible", ModelName: "gemini-2.5-flash",
		BaseURL: "https://generativelanguage.googleapis.com/v1beta/openai/", APIKeyMask: "未配置", Enabled: false}
	s.configSeq++
	s.configs[s.configSeq] = &AIConfig{ID: s.configSeq, Name: "默认陪伴配置", ModelID: 1, Temperature: 0.8, TopP: 0.9,
		MaxTokens: 220, ContextTurns: 20, Stream: true, DailyChatLimit: 200, Enabled: true, IsDefault: true}

	s.safetySeq++
	s.safetyWords[s.safetySeq] = &SafetyWord{ID: s.safetySeq, Word: "想死", Level: "block", Enabled: true}
	s.safetySeq++
	s.safetyWords[s.safetySeq] = &SafetyWord{ID: s.safetySeq, Word: "轻生", Level: "block", Enabled: true}
	s.safetySeq++
	s.safetyWords[s.safetySeq] = &SafetyWord{ID: s.safetySeq, Word: "自杀", Level: "block", Enabled: true}

	s.settings = SystemSettings{
		Disclaimer:         "Pawmi 是 AI 宠物，不能提供医疗建议。如遇危机，请寻求专业帮助。",
		CrisisHotlineHK:    "撒玛利亚会 2389 2222 · 生命热线 2382 0000（香港）",
		CrisisHotlineCN:    "请拨打当地紧急电话或心理援助热线（上线前运营核实）",
		CrisisHotlineOther: "请联系当地紧急服务或信任的人",
		PushBirthday:       "{{pet_name}} 给你准备了一个小惊喜 🎂",
	}
}
