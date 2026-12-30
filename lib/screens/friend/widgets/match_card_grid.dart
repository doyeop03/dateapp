import 'package:flutter/material.dart';

import '../../../models/match_item.dart';
import 'match_card.dart';

class MatchCardGrid extends StatelessWidget {
  final List<MatchItem> matches;

  const MatchCardGrid({super.key, required this.matches});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = switch (constraints.maxWidth) {
          < 340 => 1,
          < 650 => 2,
          _ => 3,
        };
        const gap = 12.0;
        final width = (constraints.maxWidth - (columns - 1) * gap) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final match in matches)
              SizedBox(
                key: ValueKey(match.id),
                width: matches.length == 1 ? constraints.maxWidth : width,
                child: MatchCard(match: match),
              ),
          ],
        );
      },
    );
  }
}
