import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/data/seed_catalog.dart';
import '../../../core/theme/omnime_colors.dart';

/// Crisp native Flutter tilted anime poster collage over pure obsidian dark canvas.
class OnboardingBackdrop extends StatelessWidget {
  const OnboardingBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final tileWidth = (screen.width * 0.32).clamp(118.0, 148.0);
    final tileHeight = tileWidth * 1.35;

    return ColoredBox(
      color: OmnimeColors.obsidian,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              minWidth: 0,
              maxWidth: double.infinity,
              minHeight: 0,
              maxHeight: double.infinity,
              child: Transform.translate(
                offset: const Offset(-10, -56),
                child: Transform.rotate(
                  angle: -15 * math.pi / 180,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (var rowIndex = 0;
                          rowIndex < SeedCatalog.onboardingCollageRows.length;
                          rowIndex++) ...[
                        Transform.translate(
                          offset: Offset(rowIndex.isOdd ? 44.0 : 0.0, 0.0),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              for (var colIndex = 0;
                                  colIndex <
                                      SeedCatalog
                                          .onboardingCollageRows[rowIndex]
                                          .length;
                                  colIndex++) ...[
                                _CollagePosterTile(
                                  assetPath: SeedCatalog
                                      .onboardingCollageRows[rowIndex][colIndex],
                                  width: tileWidth,
                                  height: tileHeight,
                                ),
                                if (colIndex <
                                    SeedCatalog
                                            .onboardingCollageRows[rowIndex]
                                            .length -
                                        1)
                                  const SizedBox(width: 12),
                              ],
                            ],
                          ),
                        ),
                        if (rowIndex <
                            SeedCatalog.onboardingCollageRows.length - 1)
                          const SizedBox(height: 12),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: const [0.0, 0.30, 0.56, 0.72, 1.0],
                colors: [
                  OmnimeColors.obsidian.withValues(alpha: 0.14),
                  OmnimeColors.obsidian.withValues(alpha: 0.30),
                  OmnimeColors.obsidian.withValues(alpha: 0.88),
                  OmnimeColors.obsidian.withValues(alpha: 0.99),
                  OmnimeColors.obsidian,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CollagePosterTile extends StatelessWidget {
  const _CollagePosterTile({
    required this.assetPath,
    required this.width,
    required this.height,
  });

  final String assetPath;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: OmnimeColors.surfaceCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.06),
          width: 0.8,
        ),
      ),
      child: Image.asset(
        assetPath,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}
