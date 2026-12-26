import 'package:flutter/material.dart';

import '../../../models/match_item.dart';
import '../../../services/match_controller.dart';
import '../../chat/chat_detail_screen.dart';
import '../friend_screen.dart';
import '../match_feedback.dart';
import '../../shared/safety.dart';

class MatchCard extends StatefulWidget {
  const MatchCard({super.key, required this.match});

  final MatchItem match;

  @override
  State<MatchCard> createState() => _MatchCardState();
}

class _MatchCardState extends State<MatchCard> {
  bool _revealing = false;

  Future<void> _reveal() async {
    if (_revealing) return;
    setState(() => _revealing = true);
    try {
      await MatchController.instance.reveal(widget.match.id);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(matchErrorMessage(error))));
      }
    } finally {
      if (mounted) setState(() => _revealing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final partner = widget.match.partnerContactLabel;
    final restricted = widget.match.state == CardState.restricted;
    final roomId = widget.match.roomId;
    final reducedMotion = MediaQuery.disableAnimationsOf(context);
    final time = widget.match.matchedAt;
    final date = time == null
        ? ''
        : MaterialLocalizations.of(context).formatShortDate(time.toLocal());

    // 새 매칭 카드가 목록에 들어올 때만 등장 애니메이션을 적용합니다.
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reducedMotion ? 1.0 : 0.88, end: 1.0),
      duration: reducedMotion
          ? Duration.zero
          : const Duration(milliseconds: 480),
      curve: Curves.easeOutBack,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: GestureDetector(
        excludeFromSemantics: true,
        onTap: partner == null && !restricted && !_revealing ? _reveal : null,
        child: AnimatedContainer(
          duration: reducedMotion
              ? Duration.zero
              : const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
          decoration: BoxDecoration(
            color: partner == null
                ? FriendColors.matchCardBackground
                : Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: FriendColors.matchCardBorder),
          ),
          child: Column(
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: FriendColors.primary,
                child: Icon(
                  restricted
                      ? Icons.block
                      : partner == null
                      ? Icons.lock_outline
                      : Icons.favorite,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                partner ?? '비공개',
                textAlign: TextAlign.center,
                style: FriendTextStyles.matchPrivateText,
              ),
              if (date.isNotEmpty)
                Text(date, style: FriendTextStyles.matchDateText),
              const SizedBox(height: 6),
              if (restricted)
                const Text('연락 중단')
              else if (partner == null)
                TextButton(
                  onPressed: _revealing ? null : _reveal,
                  child: Text(_revealing ? '공개 중…' : '상대 공개'),
                )
              else if (roomId != null)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) => ChatDetailScreen(roomId: roomId),
                    ),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: const Text('채팅하기'),
                )
              else
                const Text(
                  '양쪽 모두 공개하면 채팅이 열려요.',
                  textAlign: TextAlign.center,
                  style: FriendTextStyles.matchDateText,
                ),
              SafetyMenu(matchId: widget.match.id, allowBlock: !restricted),
            ],
          ),
        ),
      ),
    );
  }
}
