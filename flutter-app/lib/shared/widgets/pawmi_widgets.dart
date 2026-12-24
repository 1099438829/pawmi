import 'package:flutter/material.dart';

import '../../core/models/models.dart';
import '../../core/theme/app_theme.dart';

/// 毛玻璃圆形按钮（截图1/3 右上角齿轮、返回键）
class GlassCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  const GlassCircleButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 46,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withOpacity(0.18),
          border: Border.all(color: Colors.white.withOpacity(0.38)),
        ),
        child: Icon(icon, color: Colors.white, size: 21),
      ),
    );
  }
}

/// 顶部宠物名胶囊（截图1 左上角）
class PetNamePill extends StatelessWidget {
  final String petName;
  final VoidCallback? onTap;
  const PetNamePill({super.key, required this.petName, this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.18),
          borderRadius: BorderRadius.circular(PawmiRadius.pill),
          border: Border.all(color: Colors.white.withOpacity(0.38)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.pets, color: Colors.white, size: 16),
            const SizedBox(width: 6),
            Text(
              petName,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
                fontSize: 15.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 奶油胶囊主按钮（截图3/4 的 Continue）—— 居中定宽胶囊，调用方无需再包 Center
class PawmiCta extends StatelessWidget {
  final String text;
  final VoidCallback? onPressed;
  const PawmiCta({super.key, required this.text, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: PawmiColors.cream,
          foregroundColor: PawmiColors.ink,
          elevation: 4,
          shadowColor: Colors.black38,
          minimumSize: const Size(228, 56),
          padding: const EdgeInsets.symmetric(horizontal: 30),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(PawmiRadius.pill)),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
        ),
      ),
    );
  }
}

/// 积分余额胶囊
class PointsPill extends StatelessWidget {
  final int points;
  const PointsPill({super.key, required this.points});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
      decoration: BoxDecoration(
        color: PawmiColors.ink,
        borderRadius: BorderRadius.circular(PawmiRadius.pill),
      ),
      child: Text(
        '⭐ $points 积分',
        style: const TextStyle(
          color: PawmiColors.cream,
          fontWeight: FontWeight.w800,
          fontSize: 14,
        ),
      ),
    );
  }
}

/// 对话气泡：宠物纯白底 / 用户右藏青（截图2：均匀大圆角、无小尾巴尖角）
class ChatBubble extends StatelessWidget {
  final ChatMessage message;
  const ChatBubble({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final mine = message.isMe;
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 302),
        margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 16),
        padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 12),
        decoration: BoxDecoration(
          color: mine ? PawmiColors.ink : Colors.white,
          borderRadius: BorderRadius.circular(24),
          boxShadow: const [
            BoxShadow(
              color: Colors.black12,
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: message.imageAsset != null || message.imageUrl != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: message.imageUrl != null
                        ? Image.network(
                            message.imageUrl!,
                            width: 230,
                            height: 168,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => Image.asset(
                              message.imageAsset ?? 'assets/pets/cat.jpg',
                              width: 230,
                              height: 168,
                              fit: BoxFit.cover,
                            ),
                          )
                        : Image.asset(
                            message.imageAsset!,
                            width: 230,
                            height: 168,
                            fit: BoxFit.cover,
                          ),
                  ),
                  if (message.text.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      message.text,
                      style: TextStyle(
                        color: mine ? Colors.white : const Color(0xFF333333),
                        fontSize: 15.5,
                        height: 1.45,
                      ),
                    ),
                  ],
                ],
              )
            : message.typing && message.text.isEmpty
            ? const Text(
                '· · ·',
                style: TextStyle(
                  color: PawmiColors.muted,
                  letterSpacing: 3,
                  fontSize: 16,
                ),
              )
            : Text(
                message.text,
                style: TextStyle(
                  color: mine ? Colors.white : const Color(0xFF333333),
                  fontSize: 15.5,
                  height: 1.45,
                ),
              ),
      ),
    );
  }
}

/// 宠物全屏背景层：海报兜底（GLB 未启用时）+ 底部雾莓紫渐变罩。
/// background 主题通过轻染色模拟（正式版由 3D 场景/背景图切换实现）。
class PetBackdrop extends StatelessWidget {
  final String speciesCode;
  final String background;
  final Widget? child;
  const PetBackdrop({
    super.key,
    required this.speciesCode,
    this.background = 'bluehour',
    this.child,
  });

  Color? get _tint {
    switch (background) {
      case 'peach':
        return const Color(0xFFFF9E86).withOpacity(0.18);
      case 'sage':
        return const Color(0xFF9DBE8C).withOpacity(0.16);
      case 'night':
        return const Color(0xFF2A2140).withOpacity(0.34);
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.asset(
          speciesByCode(speciesCode).asset,
          fit: BoxFit.cover,
          alignment: const Alignment(0, -0.25),
        ),
        if (_tint != null) ColoredBox(color: _tint!),
        Container(decoration: const BoxDecoration(gradient: pawmiFadeGradient)),
        if (child != null) child!,
      ],
    );
  }
}
