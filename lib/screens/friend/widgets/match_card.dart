import 'package:flutter/material.dart';
import '../../../models/match_item.dart';
import '../friend_screen.dart';

class MatchCard extends StatefulWidget {
  final MatchItem match;

  const MatchCard({
    super.key,
    required this.match,
  });

  @override
  State<MatchCard> createState() => _MatchCardState();
}

class _MatchCardState extends State<MatchCard> {
  bool _isRevealed = true;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(15),
      onTap: () {
        setState(() {
          _isRevealed = !_isRevealed;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(
          vertical: 20,
          horizontal: 10,
        ),
        decoration: BoxDecoration(
          color: _isRevealed ? Colors.white : FriendColors.matchCardBackground,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: _isRevealed ? FriendColors.primary.withAlpha(80) : FriendColors.matchCardBorder,
            width: _isRevealed ? 1.5 : 1,
          ),
          boxShadow: _isRevealed
              ? [BoxShadow(color: FriendColors.primary.withAlpha(20), blurRadius: 8, offset: const Offset(0, 3))]
              : null,
        ),
        child: Column(
          children: [
            CircleAvatar(
              radius: 25,
              backgroundColor: _isRevealed ? FriendColors.primary : FriendColors.primary,
              child: Text(
                _isRevealed ? (widget.match.targetName.isNotEmpty ? widget.match.targetName[0] : '?') : '?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              _isRevealed ? widget.match.targetName : '비공개',
              style: FriendTextStyles.matchPrivateText.copyWith(
                color: _isRevealed ? FriendColors.primary : FriendColors.textDark,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              widget.match.date,
              style: FriendTextStyles.matchDateText,
            ),
            const SizedBox(height: 12),
            Icon(
              _isRevealed ? Icons.favorite : Icons.lock_outline,
              color: FriendColors.primary,
              size: 18,
            ),
            const SizedBox(height: 2),
            Text(
              _isRevealed ? '매칭 완료 💕' : '탭하여 공개',
              style: FriendTextStyles.revealText,
            ),
          ],
        ),
      ),
    );
  }
}
