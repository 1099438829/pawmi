/// 数据模型与演示种子数据。
/// 字段与 Go 后端 / docs/03 接口契约一致；后端不可达时 UI 使用这里的种子数据兜底，
/// 保证脚手架在无后端环境也能完整走查流程（正式版应移除兜底或仅保留 fallback 配置）。

class SpeciesData {
  final String code; // cat/dog/rabbit/hamster
  final String name;
  final String asset;
  final String defaultPersona;
  const SpeciesData(this.code, this.name, this.asset, this.defaultPersona);
}

const speciesList = <SpeciesData>[
  SpeciesData('cat', '小猫咪', 'assets/pets/cat.jpg', 'cat_clingy'),
  SpeciesData('dog', '小狗', 'assets/pets/dog.jpg', 'dog_lively'),
  SpeciesData('rabbit', '小兔子', 'assets/pets/rabbit.jpg', 'rabbit_calm'),
  SpeciesData('hamster', '小仓鼠', 'assets/pets/hamster.jpg', 'hamster_foodie'),
];

SpeciesData speciesByCode(String code) => speciesList.firstWhere(
  (s) => s.code == code,
  orElse: () => speciesList.first,
);

class PersonaData {
  final String code;
  final String name;
  final String species;
  final String tagline;
  final String example;
  final bool isDefault;
  const PersonaData(
    this.code,
    this.name,
    this.species,
    this.tagline,
    this.example,
    this.isDefault,
  );
}

/// 与 Go seed（internal/store/seed.go）和 docs/02 模板 A–E 一一对应。
const personaList = <PersonaData>[
  PersonaData(
    'cat_clingy',
    '粘人小猫咪',
    'cat',
    '最喜欢蹭蹭你、求摸摸的小猫咪',
    '「主人回来啦！今天累不累呀？让我蹭蹭……」',
    true,
  ),
  PersonaData(
    'cat_cool',
    '高冷短毛猫',
    'cat',
    '话不多，但一直都在',
    '「……你回来了。今天，还好吗？」',
    false,
  ),
  PersonaData(
    'dog_lively',
    '活泼小狗',
    'dog',
    '元气满满，随时为你摇尾巴',
    '「主人主人！你终于来了！快讲讲今天的开心事！」',
    true,
  ),
  PersonaData(
    'rabbit_calm',
    '安静小兔子',
    'rabbit',
    '温柔耐心，最会好好倾听',
    '「你好呀……今天，想跟我聊聊吗？我慢慢听。」',
    true,
  ),
  PersonaData(
    'hamster_foodie',
    '贪吃仓鼠',
    'hamster',
    '慢半拍，满脑子都是好吃的',
    '「唔……你来啦。我正想着瓜子呢，你怎么样呀？」',
    true,
  ),
];

PersonaData personaByCode(String code) => personaList.firstWhere(
  (p) => p.code == code,
  orElse: () => personaList.first,
);

class ShopItemData {
  final int id; // 与 Go seed 的 item id 对齐
  final String code;
  final String name;
  final String category; // outfit/headwear/collar/background/prop/limited
  final String slot;
  final int price;
  final String emoji;
  final bool limited;
  const ShopItemData(
    this.id,
    this.code,
    this.name,
    this.category,
    this.slot,
    this.price,
    this.emoji, {
    this.limited = false,
  });
}

const shopCatalog = <ShopItemData>[
  ShopItemData(1, 'bow_pink', '粉色蝴蝶结', 'headwear', 'headwear', 150, '🎀'),
  ShopItemData(2, 'strawberry_clip', '草莓发夹', 'headwear', 'headwear', 120, '🍓'),
  ShopItemData(
    3,
    'xmas_hat',
    '圣诞帽（限定）',
    'limited',
    'headwear',
    800,
    '🎅',
    limited: true,
  ),
  ShopItemData(4, 'sweater_cream', '奶油毛衣', 'outfit', 'outfit', 260, '🧶'),
  ShopItemData(5, 'qipao_red', '新年小旗袍', 'outfit', 'outfit', 480, '👘'),
  ShopItemData(6, 'bell_collar', '金色铃铛项圈', 'collar', 'collar', 180, '🔔'),
  ShopItemData(7, 'star_necklace', '星星项链', 'collar', 'collar', 240, '⭐'),
  ShopItemData(8, 'mini_cake', '迷你小蛋糕', 'prop', 'prop', 200, '🍰'),
  ShopItemData(9, 'daisy', '雏菊小花束', 'prop', 'prop', 160, '🌼'),
  ShopItemData(10, 'bg_peach', '蜜桃午后背景', 'background', 'background', 600, '🌸'),
  ShopItemData(11, 'bg_sage', '森系晨雾背景', 'background', 'background', 600, '🌿'),
  ShopItemData(12, 'bg_night', '星夜暖灯背景', 'background', 'background', 900, '🌙'),
];

/// 订阅档位（与后端 billing.Plans 一一对应）
class PlanTier {
  final String code;
  final String name;
  final String tagline;
  final int priceYuan;
  final int pointsBonus;
  final List<String> perks;
  final bool highlight;
  const PlanTier(
    this.code,
    this.name,
    this.tagline,
    this.priceYuan,
    this.pointsBonus,
    this.perks, {
    this.highlight = false,
  });
}

const planTiers = <PlanTier>[
  PlanTier('free', '免费陪伴', '日常聊天与互动', 0, 0, [
    'AI 聊天与长期记忆',
    '每日登录与聊天积分',
    '生日/纪念日提醒',
    '节日惊喜包原价',
  ]),
  PlanTier('silver', '银铃会员', '给它多一点仪式感', 18, 500, [
    '每月 +500 积分',
    '节日惊喜包 8 折',
    '专属会员头饰',
    'AR 滤镜抢先用',
  ]),
  PlanTier('star', '星夜会员', '最完整的陪伴体验', 38, 1500, [
    '每月 +1500 积分',
    '节日惊喜包 6 折',
    '每月赠一件专属装扮',
    '优先体验新品种与新功能',
    'AR 滤镜抢先用',
  ], highlight: true),
];

PlanTier planByCode(String code) =>
    planTiers.firstWhere((p) => p.code == code, orElse: () => planTiers.first);

class ChatMessage {
  final int id;
  final bool isMe;
  final String text;
  final bool typing;
  final String? imageAsset; // 非空为图片消息（宠物照片，对标 Replika 发照片互动）
  final String? imageUrl; // 非空为远程图片（AI 生成照片）
  const ChatMessage({
    required this.id,
    required this.isMe,
    required this.text,
    this.typing = false,
    this.imageAsset,
    this.imageUrl,
  });
  ChatMessage copyWith({
    String? text,
    bool? typing,
    String? imageAsset,
    String? imageUrl,
  }) => ChatMessage(
    id: id,
    isMe: isMe,
    text: text ?? this.text,
    typing: typing ?? this.typing,
    imageAsset: imageAsset ?? this.imageAsset,
    imageUrl: imageUrl ?? this.imageUrl,
  );
}

class MemoryItem {
  final int id;
  final String text;
  const MemoryItem(this.id, this.text);
}

const seedMemories = <MemoryItem>[
  MemoryItem(1, '☕ 喜欢燕麦拿铁，不加糖'),
  MemoryItem(2, '🌙 最近经常失眠，睡前想有人陪聊'),
  MemoryItem(3, '🐱 小时候养过一只橘猫，叫阿橘'),
];

/// 用户表达「想看照片/发图」意图（关键词触发与附件菜单共用同一套文案）
bool wantsPhoto(String text) =>
    text.contains('拍照') ||
    text.contains('照片') ||
    text.contains('发张图') ||
    text.contains('看看你') ||
    text.contains('自拍');

/// 宠物照片消息的配文（按人设）
String photoCaptionFor(String personaCode) {
  switch (personaCode) {
    case 'cat_cool':
      return '……喏，这张。别盯着看太久。';
    case 'dog_lively':
      return '看我看我！这张拍得怎么样，是不是超精神！📸';
    case 'rabbit_calm':
      return '拍好啦……今天的我，是不是很乖？';
    case 'hamster_foodie':
      return '唔——拍好啦！正好爪子上还有瓜子屑，不许笑我！';
    default:
      return '喏！这是刚刚拍的我，好不好看？';
  }
}

/// 无后端/Key 时的本地演示回复（与 Go mock / 原型 JS 规则一致）。
String mockReply(String text, String personaCode) {
  bool has(String s) => text.contains(s);
  if (wantsPhoto(text)) return photoCaptionFor(personaCode);
  if (['累', '难过', '哭', '烦', '失眠', '焦虑', '不开心'].any(has)) {
    return personaCode == 'cat_cool'
        ? '……辛苦了。我在这儿，慢慢说。'
        : '辛苦了……让我蹭蹭你好不好？今天先不想那么多，我陪着你。';
  }
  if (['开心', '好吃', '喜欢'].any(has)) return '哇！听得我都想打滚啦！你开心，我也好开心！';
  if (['生日', '纪念日', '惊喜'].any(has))
    return '嘿嘿，生日和纪念日我都记在小本本上啦！到时候我会端着蛋糕突然出现，给你一个大惊喜！';
  switch (personaCode) {
    case 'cat_cool':
      return '……嗯。我在听。';
    case 'dog_lively':
      return '哇！说得对！我都跟着摇尾巴啦！';
    case 'rabbit_calm':
      return '嗯……我慢慢听着呢，你继续说就好。';
    case 'hamster_foodie':
      return '唔……说到这个，我突然好想吃瓜子。你今天吃好吃的了吗？';
    default:
      return '真的吗？让我蹭蹭！你最喜欢跟我说了，对不对？';
  }
}

String greetingFor(String speciesCode, String personaCode, String petName) {
  if (personaCode == 'cat_cool') return '……你回来了。今天，还好吗？我一直在。';
  switch (speciesCode) {
    case 'dog':
      return '主人主人！你终于来了！今天发生什么开心事了吗，快讲快讲！';
    case 'rabbit':
      return '你好呀……今天，想跟我聊聊吗？我慢慢听。';
    case 'hamster':
      return '唔……你来啦。我正想着瓜子呢，你今天怎么样呀？';
    default:
      return '主人回来啦！今天累不累呀？让我蹭蹭……有什么心事都可以和我说说哦。';
  }
}

String interactLineFor(String personaCode) {
  switch (personaCode) {
    case 'cat_cool':
      return '……（轻轻靠过来）';
    case 'dog_lively':
      return '嘿嘿！看见你啦，今天也要开心哦！';
    case 'rabbit_calm':
      return '嗯？我在听哦。';
    case 'hamster_foodie':
      return '哎呀——陪我吃口瓜子再聊嘛';
    default:
      return '蹭蹭……就一下，再一下嘛';
  }
}
