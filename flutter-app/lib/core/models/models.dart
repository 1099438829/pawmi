/// 数据模型与演示种子数据。
/// 字段与 Go 后端 / docs/03 接口契约一致；后端不可达时 UI 使用这里的种子数据兜底，
/// 保证脚手架在无后端环境也能完整走查流程（正式版应移除兜底或仅保留 fallback 配置）。

class SpeciesData {
  final String code; // cat/dog/rabbit/hamster/fox/penguin/panda/axolotl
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
  SpeciesData('fox', '小狐狸', 'assets/pets/fox.jpg', 'fox_clever'),
  SpeciesData('penguin', '小企鹅', 'assets/pets/penguin.jpg', 'penguin_waddle'),
  SpeciesData('panda', '小熊猫', 'assets/pets/panda.jpg', 'panda_sleepy'),
  SpeciesData('axolotl', '美西螈', 'assets/pets/axolotl.jpg', 'axolotl_heal'),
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
  PersonaData(
    'fox_clever',
    '机灵小狐狸',
    'fox',
    '聪明伶俐，总有说不完的小主意',
    '「嘿！想到一个好玩的，快过来快过来！」',
    true,
  ),
  PersonaData(
    'penguin_waddle',
    '摇摇小企鹅',
    'penguin',
    '走路摇摇摆摆，心里装满小欢喜',
    '「主人！我摇摇摆摆来接你啦，今天过得好吗？」',
    true,
  ),
  PersonaData(
    'panda_sleepy',
    '贪睡小熊猫',
    'panda',
    '抱着竹子，睡着了也惦记你',
    '「唔……你来啦。我刚睡醒，竹子给你一半好不好？」',
    true,
  ),
  PersonaData(
    'axolotl_heal',
    '治愈美西螈',
    'axolotl',
    '软软糯糯，笑起来像在发光',
    '「你好呀……看到你，我的腮都开心地飘起来了。」',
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
  ShopItemData(13, 'bear_ears', '小熊耳朵发箍', 'headwear', 'headwear', 120, '🐻'),
  ShopItemData(14, 'star_clip', '星星发夹', 'headwear', 'headwear', 130, '⭐'),
  ShopItemData(15, 'sunflower', '向日葵', 'prop', 'prop', 170, '🌻'),
  ShopItemData(16, 'crown', '小皇冠', 'headwear', 'headwear', 650, '👑'),
  ShopItemData(17, 'sailor', '水手小开衫', 'outfit', 'outfit', 320, '⛵'),
  ShopItemData(18, 'berry_dress', '莓果连衣裙', 'outfit', 'outfit', 340, '👗'),
  ShopItemData(19, 'star_cape', '星星斗篷', 'outfit', 'outfit', 380, '✨'),
  ShopItemData(20, 'bow_tie', '小领结', 'collar', 'collar', 140, '👔'),
  ShopItemData(21, 'pearl_necklace', '珍珠项链', 'collar', 'collar', 290, '📿'),
  ShopItemData(22, 'bubble_tea', '珍珠奶茶', 'prop', 'prop', 190, '🧋'),
  ShopItemData(23, 'fish_cookie', '小鱼饼干', 'prop', 'prop', 160, '🐟'),
  ShopItemData(24, 'balloon', '红气球', 'prop', 'prop', 210, '🎈'),
  ShopItemData(25, 'bamboo_snack', '竹笋小点心', 'prop', 'prop', 180, '🎍'),
  ShopItemData(26, 'carrot', '胡萝卜玩偶', 'prop', 'prop', 150, '🥕'),
  ShopItemData(27, 'seed_pouch', '瓜子小布袋', 'prop', 'prop', 170, '🌰'),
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
  PlanTier(
      'star',
      '星夜会员',
      '最完整的陪伴体验',
      38,
      1500,
      [
        '每月 +1500 积分',
        '节日惊喜包 6 折',
        '每月赠一件专属装扮',
        '优先体验新品种与新功能',
        'AR 滤镜抢先用',
      ],
      highlight: true),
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
  }) =>
      ChatMessage(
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
    case 'fox_clever':
      return '嘿嘿！这张拍得我毛都发光了吧？📸';
    case 'penguin_waddle':
      return '摇摇摆摆拍好啦……有没有很可爱？';
    case 'panda_sleepy':
      return '唔……拍好啦。是不是有点困？眼睛都快闭上了……';
    case 'axolotl_heal':
      return '拍好啦……你看，我的腮是不是在笑？';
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
    case 'fox_clever':
      return '哦？这个有意思！快跟我说说，我帮你一起想办法！';
    case 'penguin_waddle':
      return '哇……听起来好温暖。我摇摇尾巴表示赞同！';
    case 'panda_sleepy':
      return '唔……嗯嗯，我听着呢。说完我们一起睡个午觉吧。';
    case 'axolotl_heal':
      return '嗯……慢慢说就好，我漂在水里听着呢。';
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
    case 'fox':
      return '嘿！你回来啦！想到一个好玩的，快过来快过来！';
    case 'penguin':
      return '主人！我摇摇摆摆来接你啦，今天过得好吗？';
    case 'panda':
      return '唔……你来啦。我刚睡醒，竹子给你一半好不好？';
    case 'axolotl':
      return '你好呀……看到你，我的腮都开心地飘起来了。';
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
    case 'fox_clever':
      return '嘿嘿，被我逮到啦！';
    case 'penguin_waddle':
      return '摇啊摇……主人摸摸我啦？';
    case 'panda_sleepy':
      return '唔……再摸一下，我就醒了。';
    case 'axolotl_heal':
      return '嘿……腮都飘起来了，好舒服。';
    default:
      return '蹭蹭……就一下，再一下嘛';
  }
}

/// 宠物玩耍技能：随互动次数（interactCount）逐步解锁，clip 与 GLB 动画剪辑同名。
class PetSkill {
  final String code;
  final String name;
  final String emoji;
  final String clip;
  final int unlockInteract; // 解锁所需累计互动次数
  final String line; // 播放时的气泡台词
  const PetSkill(
    this.code,
    this.name,
    this.emoji,
    this.clip,
    this.unlockInteract,
    this.line,
  );
}

const petSkills = <PetSkill>[
  PetSkill('nuzzle', '蹭蹭', '🥰', 'interact_nuzzle', 0, '蹭蹭……就一下，再一下嘛'),
  PetSkill('wag', '摇尾巴', '🐾', 'interact_wag', 0, '嘿嘿！尾巴都摇出小花啦！'),
  PetSkill('tilt', '歪头', '🤔', 'interact_tilt', 0, '嗯？怎么啦？'),
  PetSkill('wave', '挥手打招呼', '👋', 'wave_hello', 10, '主人好！我在这里等你好久啦！'),
  PetSkill('roll', '打滚', '🌀', 'interact_roll', 25, '看我打滚！再看一次！'),
  PetSkill('stretch', '伸懒腰', '🥱', 'stretch', 50, '啊呜——伸个大懒腰！'),
  PetSkill('jump', '开心跳', '🎉', 'happy_jump', 80, '好开心好开心！'),
  PetSkill('dance', '跳舞', '💃', 'happy_dance', 120, '跟着节奏扭一扭，跳起小舞步！'),
  PetSkill('pounce', '扑玩球', '🧶', 'play_pounce', 180, '看到球球啦，扑！'),
  PetSkill('gift', '送礼物', '🎁', 'gift_present', 250, '小礼物送给你！'),
  PetSkill('cake', '吃蛋糕', '🍰', 'eat_cake', 320, '呜姆——好好吃！'),
];

bool skillUnlocked(PetSkill skill, int interactCount) =>
    interactCount >= skill.unlockInteract;

/// 主动打招呼短句（进入主页挥手时 + 久未互动时随机触发，按物种区分语气）。
String proactiveGreetingFor(String speciesCode) {
  switch (speciesCode) {
    case 'dog':
      return '主人主人！我在等你啦！';
    case 'rabbit':
      return '你回来啦……我一直在认真等哦。';
    case 'hamster':
      return '唔……你来啦！爪子都等软啦。';
    case 'fox':
      return '嘿！你回来啦，想我没？';
    case 'penguin':
      return '主人！我摇摇摆摆来迎接你啦！';
    case 'panda':
      return '唔……你来啦，我刚醒。';
    case 'axolotl':
      return '你好呀……看到你真开心。';
    default:
      return '主人回来啦！让我蹭蹭……';
  }
}
