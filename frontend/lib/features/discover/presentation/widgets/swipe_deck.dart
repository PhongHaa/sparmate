import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/fighter_card.dart';
import 'fighter_card_view.dart';

/// Chồng thẻ kéo-thả kiểu "quẹt":
/// phải = CHIẾN, trái = NÉ, lên = THÁCH ĐẤU.
/// Gọi `key.currentState!.swipe(...)` để quẹt bằng nút bấm,
/// `expectReturn(...)` trước khi hoàn tác để thẻ bay ngược về.
class SwipeDeck extends StatefulWidget {
  const SwipeDeck({
    super.key,
    required this.cards,
    required this.onSwiped,
    this.onOpen,
    this.challengeLocked = false,
    this.onChallengeLocked,
  });

  final List<FighterCard> cards;
  final void Function(FighterCard card, SwipeAction action) onSwiped;

  /// Chạm vào thẻ trên cùng để xem hồ sơ đầy đủ.
  final void Function(FighterCard card)? onOpen;

  /// Hết lượt thách đấu: quẹt lên thì thẻ bật lại chỗ cũ thay vì bay đi.
  final bool challengeLocked;
  final VoidCallback? onChallengeLocked;

  @override
  State<SwipeDeck> createState() => SwipeDeckState();
}

class SwipeDeckState extends State<SwipeDeck> with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: AppMotion.base,
  )..addListener(_tick);

  Offset _drag = Offset.zero;
  Animation<Offset>? _flight;
  var _busy = false;

  /// Đã vượt ngưỡng quẹt chưa — để rung đúng một lần khi vượt qua.
  var _armed = false;

  /// Thẻ đang chờ được hoàn tác: khi nó xuất hiện lại ở đầu chồng thì bay về từ hướng đã đi.
  ({String id, SwipeAction from})? _returning;

  /// Gọi trước khi hoàn tác (trước khi thẻ được thêm lại vào danh sách).
  void expectReturn(String cardId, SwipeAction from) => _returning = (id: cardId, from: from);

  void cancelReturn() => _returning = null;

  @override
  void didUpdateWidget(SwipeDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    final r = _returning;
    if (r == null || widget.cards.isEmpty || widget.cards.first.id != r.id) return;
    _returning = null;
    // Đặt thẻ ngoài màn hình ngay trong lần vẽ này để không bị nháy ở giữa, rồi mới bay về.
    _busy = true;
    _drag = _offscreen(r.from);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _animateTo(Offset.zero, AppMotion.standard).then((_) {
        _flight = null;
        _busy = false;
      });
    });
  }

  Offset _offscreen(SwipeAction action) {
    final size = MediaQuery.sizeOf(context);
    return switch (action) {
      SwipeAction.fight => Offset(size.width * 1.5, _drag.dy + 40),
      SwipeAction.dodge => Offset(-size.width * 1.5, _drag.dy + 40),
      SwipeAction.challenge => Offset(_drag.dx, -size.height),
    };
  }

  void _onPanUpdate(DragUpdateDetails d) {
    setState(() => _drag += d.delta);
    final size = MediaQuery.sizeOf(context);
    final armed = _drag.dx.abs() > size.width * 0.28 || _drag.dy < -size.height * 0.18;
    if (armed != _armed) {
      _armed = armed;
      HapticFeedback.selectionClick();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _tick() {
    final flight = _flight;
    if (flight != null) setState(() => _drag = flight.value);
  }

  Future<void> swipe(SwipeAction action) async {
    if (_busy || widget.cards.isEmpty) return;
    if (action == SwipeAction.challenge && widget.challengeLocked) {
      if (_drag != Offset.zero) _animateTo(Offset.zero, AppMotion.spring).then((_) => _flight = null);
      HapticFeedback.heavyImpact();
      widget.onChallengeLocked?.call();
      return;
    }
    _busy = true;
    await _animateTo(_offscreen(action), AppMotion.exit);
    final card = widget.cards.first;
    setState(() {
      _drag = Offset.zero;
      _flight = null;
    });
    _busy = false;
    widget.onSwiped(card, action);
  }

  Future<void> _animateTo(Offset target, Curve curve) {
    _flight = Tween(begin: _drag, end: target).animate(CurvedAnimation(parent: _anim, curve: curve));
    return _anim.forward(from: 0);
  }

  void _onPanEnd(DragEndDetails details) {
    if (_busy) return;
    _armed = false;
    final size = MediaQuery.sizeOf(context);
    final v = details.velocity.pixelsPerSecond;
    if (_drag.dx > size.width * 0.28 || v.dx > 900) {
      swipe(SwipeAction.fight);
    } else if (_drag.dx < -size.width * 0.28 || v.dx < -900) {
      swipe(SwipeAction.dodge);
    } else if (_drag.dy < -size.height * 0.18 || v.dy < -1000) {
      swipe(SwipeAction.challenge);
    } else {
      _animateTo(Offset.zero, AppMotion.spring).then((_) => _flight = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards.take(3).toList();
    final width = MediaQuery.sizeOf(context).width;
    final progress = (_drag.dx.abs() / (width * 0.3)).clamp(0.0, 1.0);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        for (var i = cards.length - 1; i >= 0; i--)
          if (i == 0)
            Positioned.fill(
              key: ValueKey(cards[i].id),
              child: GestureDetector(
                onTap: widget.onOpen == null || _busy ? null : () => widget.onOpen!(cards[i]),
                onPanUpdate: _busy ? null : _onPanUpdate,
                onPanEnd: _onPanEnd,
                child: Transform.translate(
                  offset: _drag,
                  child: Transform.rotate(
                    angle: _drag.dx / width * (math.pi / 10),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        FighterCardView(
                          fighter: cards[i],
                          onInfo: widget.onOpen == null ? null : () => widget.onOpen!(cards[i]),
                        ),
                        _Stamp(drag: _drag, width: width, challengeLocked: widget.challengeLocked),
                      ],
                    ),
                  ),
                ),
              ),
            )
          else
            // Thẻ phía sau phóng to dần khi thẻ trên bị kéo
            Positioned.fill(
              key: ValueKey(cards[i].id),
              child: Transform.scale(
                scale: 1 - 0.05 * i + (i == 1 ? 0.05 * progress : 0),
                alignment: Alignment.bottomCenter,
                child: Transform.translate(
                  offset: Offset(0, 14.0 * i - (i == 1 ? 14 * progress : 0)),
                  child: FighterCardView(fighter: cards[i]),
                ),
              ),
            ),
      ],
    );
  }
}

/// Con dấu "CHIẾN" / "NÉ" / "THÁCH ĐẤU" hiện dần khi kéo.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.drag, required this.width, this.challengeLocked = false});
  final Offset drag;
  final double width;
  final bool challengeLocked;

  @override
  Widget build(BuildContext context) {
    final threshold = width * 0.28;
    final (label, dynamicColor, alignment, angle, strength) = switch (drag) {
      Offset(:final dx) when dx > 0 && dx.abs() >= -drag.dy =>
        ('CHIẾN', AppColors.fight, Alignment.topLeft, -0.22, dx / threshold),
      Offset(:final dx) when dx < 0 && dx.abs() >= -drag.dy =>
        ('NÉ', AppColors.dodge, Alignment.topRight, 0.22, -dx / threshold),
      Offset(:final dy) when dy < 0 =>
        challengeLocked
            ? ('HẾT LƯỢT', AppColors.dodge, const Alignment(0, 0.15), 0.0, -dy / threshold)
            : ('THÁCH ĐẤU', AppColors.challenge, const Alignment(0, 0.15), 0.0, -dy / threshold),
      _ => ('', Colors.transparent, Alignment.center, 0.0, 0.0),
    };
    final color = context.resolve(dynamicColor);
    if (label.isEmpty) return const SizedBox.shrink();
    return Align(
      alignment: alignment,
      child: Padding(
        padding: const EdgeInsets.all(AppSpace.xxxl),
        child: Opacity(
          opacity: strength.clamp(0.0, 1.0),
          child: Transform.rotate(
            angle: angle,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.xs + 2),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.28),
                border: Border.all(color: color, width: 3.5),
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: AppleType.family,
                  color: color,
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
