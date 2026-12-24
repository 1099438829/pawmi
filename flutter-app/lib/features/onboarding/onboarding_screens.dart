import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/models/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/pawmi_widgets.dart';

/// 领养流程四页（docs/01 第 2.3 节）：物种 → 性格 → 起名/关于你 → Preparing。
/// 顶部统一结构复刻截图3：返回圆钮 + 进度条 + Part N/3。

class _StepScaffold extends StatelessWidget {
  final int part; // 1..3
  final String speciesCode;
  final String background;
  final VoidCallback onBack;
  final Widget child;
  const _StepScaffold({
    required this.part,
    required this.speciesCode,
    required this.background,
    required this.onBack,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PetBackdrop(
        speciesCode: speciesCode,
        background: background,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    GlassCircleButton(
                      icon: Icons.arrow_back_ios_new,
                      onTap: onBack,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: part / 3,
                          minHeight: 4,
                          backgroundColor: Colors.white.withOpacity(0.35),
                          valueColor: const AlwaysStoppedAnimation(
                            Colors.white,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Text(
                      'Part $part/3',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                        shadows: [Shadow(color: Colors.black45, blurRadius: 8)],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    return Scaffold(
      body: PetBackdrop(
        speciesCode: state.speciesCode,
        background: state.background,
        child: SafeArea(
          child: Column(
            children: [
              const Spacer(),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.pets, color: PawmiColors.cream, size: 19),
                  SizedBox(width: 7),
                  Text(
                    'Pawmi 帕米',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      shadows: [Shadow(color: Colors.black45, blurRadius: 10)],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 34),
                child: Text(
                  '一只会记住你的 3D 小宠物',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: PawmiColors.cream,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                    shadows: [Shadow(color: Colors.black45, blurRadius: 12)],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  '陪你聊天、听你倾诉，记住你的生日和小心事——过节还会给你送蛋糕。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 14.5,
                    height: 1.6,
                  ),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 30),
                child: PawmiCta(
                  text: '领养我的宠物  >',
                  onPressed: () => context.go('/onboarding/species'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Part 1/3：选种类（截图3：页签 + 底部圆形头像 + 大标题）
class ChooseSpeciesScreen extends ConsumerWidget {
  const ChooseSpeciesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    final notifier = ref.read(appProvider.notifier);
    return _StepScaffold(
      part: 1,
      speciesCode: state.speciesCode,
      background: state.background,
      onBack: () => context.go('/welcome'),
      child: Column(
        children: [
          const Spacer(),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 26),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '选择你的\n小家伙',
                style: TextStyle(
                  color: PawmiColors.paper,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 12)],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SpeciesTab(label: 'All 全部', on: true, onTap: null),
              ...speciesList.map(
                (s) => _SpeciesTab(
                  label: s.name,
                  on: state.speciesCode == s.code,
                  onTap: () => notifier.setSpecies(s.code),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: speciesList.map((s) {
              final on = state.speciesCode == s.code;
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7),
                child: Column(
                  children: [
                    GestureDetector(
                      onTap: () => notifier.setSpecies(s.code),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        width: on ? 82 : 76,
                        height: on ? 82 : 76,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: on ? Colors.white : Colors.transparent,
                            width: 3,
                          ),
                          boxShadow: on
                              ? const [
                                  BoxShadow(
                                    color: Colors.black45,
                                    blurRadius: 16,
                                    offset: Offset(0, 8),
                                  ),
                                ]
                              : null,
                        ),
                        child: ClipOval(
                          child: Image.asset(
                            s.asset,
                            fit: BoxFit.cover,
                            alignment: const Alignment(0, -0.35),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12.5,
                        shadows: [Shadow(color: Colors.black45, blurRadius: 6)],
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 18),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
            child: PawmiCta(
              text: '继续：选性格  >',
              onPressed: () => context.go('/onboarding/persona'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SpeciesTab extends StatelessWidget {
  final String label;
  final bool on;
  final VoidCallback? onTap;
  const _SpeciesTab({required this.label, required this.on, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: on ? Colors.black.withOpacity(0.45) : Colors.transparent,
          borderRadius: BorderRadius.circular(PawmiRadius.pill),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: on ? Colors.white : Colors.white.withOpacity(0.85),
            fontSize: 15,
            fontWeight: on ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ),
    );
  }
}

/// Part 2/3：选性格（后台 persona_code 驱动，物种默认款带角标）
class ChoosePersonaScreen extends ConsumerWidget {
  const ChoosePersonaScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appProvider);
    final notifier = ref.read(appProvider.notifier);
    final options = personaList
        .where((p) => p.species == state.speciesCode)
        .toList();
    final all = options.isEmpty ? personaList : options;
    return _StepScaffold(
      part: 2,
      speciesCode: state.speciesCode,
      background: state.background,
      onBack: () => context.go('/onboarding/species'),
      child: Column(
        children: [
          const Spacer(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '选择 ${state.petName} 的性格',
                style: const TextStyle(
                  color: PawmiColors.paper,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  height: 1.3,
                  shadows: [Shadow(color: Colors.black45, blurRadius: 12)],
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(26, 8, 26, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '它说话的样子、安慰你的方式，都由这里决定（之后可随时切换人设）',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          ...all.map((p) {
            final on = state.personaCode == p.code;
            return GestureDetector(
              onTap: () => notifier.setPersona(p.code),
              child: Container(
                margin: const EdgeInsets.fromLTRB(18, 0, 18, 9),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 13,
                ),
                decoration: BoxDecoration(
                  color: on
                      ? PawmiColors.paper
                      : Colors.white.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: on ? Colors.white : Colors.transparent,
                    width: 3,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 12,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: PawmiColors.ink,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            p.tagline,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF8A7B63),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            p.example,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: Color(0xFFB09A6A),
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (p.isDefault)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: PawmiColors.ink,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        child: const Text(
                          '默认款',
                          style: TextStyle(
                            color: PawmiColors.cream,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          }).toList(),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 28),
            child: PawmiCta(
              text: '继续：起名字  >',
              onPressed: () => context.go('/onboarding/name'),
            ),
          ),
        ],
      ),
    );
  }
}

/// Part 3/3：起名 + 关于你（生日/纪念日/安慰偏好写入初始记忆）
class NamePetScreen extends ConsumerStatefulWidget {
  const NamePetScreen({super.key});
  @override
  ConsumerState<NamePetScreen> createState() => _NamePetScreenState();
}

class _NamePetScreenState extends ConsumerState<NamePetScreen> {
  late final TextEditingController _petCtrl;
  late final TextEditingController _ownerCtrl;
  late final TextEditingController _birthdayCtrl;
  final Set<String> _comfort = {'抱抱我', '听我倾诉'};

  @override
  void initState() {
    super.initState();
    final s = ref.read(appProvider);
    _petCtrl = TextEditingController(text: s.petName);
    _ownerCtrl = TextEditingController(text: s.ownerNickname);
    _birthdayCtrl = TextEditingController(text: s.birthdayMonthDay);
  }

  @override
  void dispose() {
    _petCtrl.dispose();
    _ownerCtrl.dispose();
    _birthdayCtrl.dispose();
    super.dispose();
  }

  InputDecoration _field(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: const Color(0xFFFFFEF9),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: PawmiColors.line),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: PawmiColors.line),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  );

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    return _StepScaffold(
      part: 3,
      speciesCode: state.speciesCode,
      background: state.background,
      onBack: () => context.go('/onboarding/persona'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 0),
        children: [
          const Text(
            '给它起个名字',
            style: TextStyle(
              color: PawmiColors.paper,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              shadows: [Shadow(color: Colors.black45, blurRadius: 12)],
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '再告诉它，怎么称呼你',
            style: TextStyle(color: Colors.white70, fontSize: 14.5),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.96),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '宠物名字 PET NAME',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: PawmiColors.muted,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 7),
                TextField(
                  controller: _petCtrl,
                  maxLength: 8,
                  decoration: _field('例如：团团'),
                  style: const TextStyle(fontSize: 15.5),
                ),
                const SizedBox(height: 10),
                const Text(
                  '它怎么称呼你 OWNER NICKNAME',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: PawmiColors.muted,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 7),
                TextField(
                  controller: _ownerCtrl,
                  maxLength: 10,
                  decoration: _field('例如：小主人'),
                  style: const TextStyle(fontSize: 15.5),
                ),
                const SizedBox(height: 10),
                const Text(
                  '你的生日（月-日，如 12-25）',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: PawmiColors.muted,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 7),
                TextField(
                  controller: _birthdayCtrl,
                  decoration: _field('12-25'),
                  style: const TextStyle(fontSize: 15.5),
                ),
                const SizedBox(height: 12),
                const Text(
                  '难过时，希望它怎么陪你？',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: PawmiColors.muted,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 9),
                Wrap(
                  spacing: 8,
                  children: ['抱抱我', '听我倾诉', '逗我开心', '安静陪着'].map((c) {
                    final on = _comfort.contains(c);
                    return GestureDetector(
                      onTap: () => setState(
                        () => on ? _comfort.remove(c) : _comfort.add(c),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 15,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: on ? PawmiColors.ink : const Color(0xFFFFFEF9),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(
                            color: on ? PawmiColors.ink : PawmiColors.line,
                          ),
                        ),
                        child: Text(
                          c,
                          style: TextStyle(
                            color: on ? PawmiColors.cream : PawmiColors.ink,
                            fontSize: 13.5,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                const Text(
                  '生日与纪念日可跳过、日后在「我的」里补录；到日子它会主动端出蛋糕惊喜 🎂',
                  style: TextStyle(
                    fontSize: 12,
                    color: Color(0xFFA08C66),
                    height: 1.6,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          PawmiCta(
            text: '完成，开始陪伴  >',
            onPressed: () async {
              ref
                  .read(appProvider.notifier)
                  .setIdentity(
                    petName: _petCtrl.text.trim().isEmpty
                        ? state.petName
                        : _petCtrl.text.trim(),
                    owner: _ownerCtrl.text.trim().isEmpty
                        ? state.ownerNickname
                        : _ownerCtrl.text.trim(),
                    birthdayMd: _birthdayCtrl.text.trim(),
                  );
              if (context.mounted) context.go('/onboarding/outfit');
            },
          ),
          const SizedBox(height: 28),
        ],
      ),
    );
  }
}

/// 选第一套穿搭（对标截图3「Continue to outfits」→截图4）：领养时免费选一件/套，之后在商店用积分换。
class ChooseOutfitScreen extends ConsumerStatefulWidget {
  const ChooseOutfitScreen({super.key});
  @override
  ConsumerState<ChooseOutfitScreen> createState() => _ChooseOutfitScreenState();
}

class _ChooseOutfitScreenState extends ConsumerState<ChooseOutfitScreen> {
  final Map<String, ShopItemData> _picked = {};

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    final notifier = ref.read(appProvider.notifier);
    final items = shopCatalog.where((i) => !i.limited).toList();
    final bgItem = _picked['background'];
    final bgCode = bgItem != null
        ? notifier.backgroundForItem(bgItem.code)
        : state.background;
    return Scaffold(
      body: PetBackdrop(
        speciesCode: state.speciesCode,
        background: bgCode,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: GlassCircleButton(
                  icon: Icons.arrow_back_ios_new,
                  onTap: () => context.go('/onboarding/name'),
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    if (_picked['headwear'] != null)
                      Positioned(
                        top: 24,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Text(
                            _picked['headwear']!.emoji,
                            style: const TextStyle(fontSize: 56),
                          ),
                        ),
                      ),
                    if (_picked['outfit'] != null)
                      Positioned(
                        top: 112,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Text(
                            _picked['outfit']!.emoji,
                            style: const TextStyle(fontSize: 64),
                          ),
                        ),
                      ),
                    if (_picked['collar'] != null)
                      Positioned(
                        top: 196,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Text(
                            _picked['collar']!.emoji,
                            style: const TextStyle(fontSize: 44),
                          ),
                        ),
                      ),
                    if (_picked['prop'] != null)
                      Positioned(
                        top: 150,
                        right: 42,
                        child: Text(
                          _picked['prop']!.emoji,
                          style: const TextStyle(fontSize: 46),
                        ),
                      ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(26, 4, 26, 0),
                child: Text(
                  '挑一套见面装',
                  style: TextStyle(
                    color: PawmiColors.paper,
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    shadows: [Shadow(color: Colors.black45, blurRadius: 12)],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(26, 8, 26, 0),
                child: Text(
                  '领养时免费选，日后在商店用积分换更多花样',
                  style: TextStyle(color: Colors.white70, fontSize: 13.5),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                height: 132,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  itemCount: items.length,
                  itemBuilder: (_, idx) {
                    final item = items[idx];
                    final on = _picked[item.slot]?.id == item.id;
                    return GestureDetector(
                      onTap: () => setState(() => _picked[item.slot] = item),
                      child: Container(
                        width: 104,
                        margin: const EdgeInsets.only(right: 12),
                        padding: const EdgeInsets.symmetric(
                          vertical: 12,
                          horizontal: 8,
                        ),
                        decoration: BoxDecoration(
                          color: PawmiColors.paper,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: on ? Colors.white : Colors.transparent,
                            width: 3,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Colors.black26,
                              blurRadius: 10,
                              offset: Offset(0, 5),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              item.emoji,
                              style: const TextStyle(fontSize: 36),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              item.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: PawmiColors.ink,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              '领养礼物',
                              style: TextStyle(
                                fontSize: 11,
                                color: PawmiColors.gold,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
              PawmiCta(
                text: _picked.isEmpty ? '直接领养  >' : '选好啦，继续  >',
                onPressed: () async {
                  for (final item in _picked.values) {
                    notifier.wearItem(item);
                  }
                  await notifier.adopt();
                  if (context.mounted) context.go('/onboarding/preparing');
                },
              ),
              const SizedBox(height: 28),
            ],
          ),
        ),
      ),
    );
  }
}

/// Preparing —— “{petName} is reading your answers”（截图5）
class PreparingScreen extends ConsumerStatefulWidget {
  const PreparingScreen({super.key});
  @override
  ConsumerState<PreparingScreen> createState() => _PreparingScreenState();
}

class _PreparingScreenState extends ConsumerState<PreparingScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 3400), () {
      if (!mounted) return;
      ref.read(appProvider.notifier).greetIfNeeded();
      context.go('/home');
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appProvider);
    return Scaffold(
      body: PetBackdrop(
        speciesCode: state.speciesCode,
        background: state.background,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 16, 18, 0),
                child: GlassCircleButton(
                  icon: Icons.arrow_back_ios_new,
                  onTap: () => context.go('/onboarding/name'),
                ),
              ),
              const Spacer(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 26),
                child: Text(
                  '${state.petName} 正在认真读\n你的答案',
                  style: const TextStyle(
                    color: PawmiColors.paper,
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                    shadows: [Shadow(color: Colors.black45, blurRadius: 12)],
                  ),
                ),
              ),
              const Padding(
                padding: EdgeInsets.fromLTRB(26, 10, 26, 0),
                child: Text(
                  'Takes a moment',
                  style: TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ),
              const SizedBox(height: 26),
              ...['记住你的喜好', '记下你分享的事', '塑造它和你说话的样子'].asMap().entries.map(
                (e) => Padding(
                  padding: const EdgeInsets.fromLTRB(26, 0, 26, 22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        e.value,
                        style: const TextStyle(
                          color: PawmiColors.paper,
                          fontSize: 14.5,
                          shadows: [
                            Shadow(color: Colors.black45, blurRadius: 8),
                          ],
                        ),
                      ),
                      const SizedBox(height: 9),
                      _PrepBar(delayMs: e.key * 950),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              const SizedBox(height: 70),
            ],
          ),
        ),
      ),
    );
  }
}

class _PrepBar extends StatefulWidget {
  final int delayMs;
  const _PrepBar({required this.delayMs});
  @override
  State<_PrepBar> createState() => _PrepBarState();
}

class _PrepBarState extends State<_PrepBar> {
  double _value = 0;
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) setState(() => _value = 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: _value),
        duration: const Duration(milliseconds: 850),
        builder: (_, v, __) => LinearProgressIndicator(
          value: v,
          minHeight: 4,
          backgroundColor: Colors.white.withOpacity(0.35),
          valueColor: const AlwaysStoppedAnimation(Colors.white),
        ),
      ),
    );
  }
}
