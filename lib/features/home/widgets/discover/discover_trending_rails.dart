import 'package:flutter/material.dart';

import '../../../../core/models/anime_models.dart';
import '../../../../core/theme/omnime_colors.dart';
import '../../../../core/widgets/omnime_artwork.dart';
import '../../../../core/widgets/omnime_icons.dart';

class DiscoverTrendingTicketsRail extends StatelessWidget {
  const DiscoverTrendingTicketsRail({
    super.key,
    required this.items,
    required this.onTapItem,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onTapItem;

  static const double _cardWidth = 358.0;
  static const double _cardHeight = 216.0;
  static const double _posterWidth = 136.0;
  static const double _cornerRadius = 20.0;
  static const double _notchRadius = 10.0;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: _cardHeight,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final item = items[index];
          final rank = index + 1;
          final isFirst = rank == 1;

          return GestureDetector(
            onTap: () => onTapItem(item),
            child: SizedBox(
              width: _cardWidth,
              height: _cardHeight,
              child: CustomPaint(
                foregroundPainter: const _CinemaTicketForegroundPainter(
                  cornerRadius: _cornerRadius,
                  notchX: _posterWidth,
                  notchRadius: _notchRadius,
                  borderColor: Color(0x18FFFFFF),
                  perforationColor: Color(0x52FFFFFF),
                ),
                child: ClipPath(
                  clipper: const _CinemaTicketClipper(
                    cornerRadius: _cornerRadius,
                    notchX: _posterWidth,
                    notchRadius: _notchRadius,
                  ),
                  child: ColoredBox(
                    color: OmnimeColors.surfaceCard,
                    child: Row(
                      children: [
                        SizedBox(
                          width: _posterWidth,
                          height: double.infinity,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              OmnimeArtwork(
                                imageUrl: item.posterUrl,
                                assetPath: item.assetPoster,
                                fit: BoxFit.cover,
                              ),
                              Positioned(
                                top: 10,
                                left: 10,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: isFirst
                                        ? OmnimeColors.warningAmber
                                        : const Color(0xFFE6EEFA),
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: 0.32,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '$rank',
                                    style: const TextStyle(
                                      color: Color(0xFF090B11),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      height: 1.0,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(15, 13, 14, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OmnimeColors.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: -0.25,
                                    height: 1.22,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  item.statusGenreLine,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: OmnimeColors.textMuted,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    height: 1.22,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  item.synopsisPreview,
                                  maxLines: 4,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFFB8C0D0),
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w400,
                                    height: 1.34,
                                  ),
                                ),
                                const Spacer(),
                                Text(
                                  'Trending #$rank',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF384055),
                                    fontSize: 20.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.1,
                                    height: 1.08,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                SizedBox(
                                  height: 1,
                                  width: double.infinity,
                                  child: CustomPaint(
                                    painter: _DashedLinePainter(
                                      color: Colors.white.withValues(
                                        alpha: 0.22,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Expanded(
                                      flex: 38,
                                      child: _TicketMetric(
                                        label: 'Penonton',
                                        value: formatCompactCount(
                                          item.views > 0 ? item.views : 12400,
                                        ),
                                        valueColor: OmnimeColors.textPrimary,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      flex: 34,
                                      child: _TicketMetric(
                                        label: 'Favorit',
                                        value: formatCompactCount(
                                          item.favorites > 0
                                              ? item.favorites
                                              : 620,
                                        ),
                                        valueColor: const Color(0xFF38D39F),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      flex: 28,
                                      child: _TicketMetric(
                                        label: 'Skor',
                                        value: '★ ${item.displayRating}',
                                        valueColor: OmnimeColors.warningAmber,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

Path _buildCinemaTicketPath(
  Size size, {
  required double cornerRadius,
  required double notchX,
  required double notchRadius,
  double inset = 0.0,
}) {
  final left = inset;
  final top = inset;
  final right = size.width - inset;
  final bottom = size.height - inset;
  final r = (cornerRadius - inset).clamp(2.0, cornerRadius);
  final nr = notchRadius + inset * 0.5;
  final nx = notchX.clamp(left + r + nr + 2.0, right - r - nr - 2.0);

  return Path()
    ..moveTo(left + r, top)
    ..lineTo(nx - nr, top)
    ..arcToPoint(
      Offset(nx + nr, top),
      radius: Radius.circular(nr),
      clockwise: false,
    )
    ..lineTo(right - r, top)
    ..arcToPoint(
      Offset(right, top + r),
      radius: Radius.circular(r),
      clockwise: true,
    )
    ..lineTo(right, bottom - r)
    ..arcToPoint(
      Offset(right - r, bottom),
      radius: Radius.circular(r),
      clockwise: true,
    )
    ..lineTo(nx + nr, bottom)
    ..arcToPoint(
      Offset(nx - nr, bottom),
      radius: Radius.circular(nr),
      clockwise: false,
    )
    ..lineTo(left + r, bottom)
    ..arcToPoint(
      Offset(left, bottom - r),
      radius: Radius.circular(r),
      clockwise: true,
    )
    ..lineTo(left, top + r)
    ..arcToPoint(
      Offset(left + r, top),
      radius: Radius.circular(r),
      clockwise: true,
    )
    ..close();
}

class _CinemaTicketClipper extends CustomClipper<Path> {
  const _CinemaTicketClipper({
    required this.cornerRadius,
    required this.notchX,
    required this.notchRadius,
  });

  final double cornerRadius;
  final double notchX;
  final double notchRadius;

  @override
  Path getClip(Size size) => _buildCinemaTicketPath(
    size,
    cornerRadius: cornerRadius,
    notchX: notchX,
    notchRadius: notchRadius,
  );

  @override
  bool shouldReclip(covariant _CinemaTicketClipper oldClipper) =>
      oldClipper.cornerRadius != cornerRadius ||
      oldClipper.notchX != notchX ||
      oldClipper.notchRadius != notchRadius;
}

class _CinemaTicketForegroundPainter extends CustomPainter {
  const _CinemaTicketForegroundPainter({
    required this.cornerRadius,
    required this.notchX,
    required this.notchRadius,
    required this.borderColor,
    required this.perforationColor,
  });

  final double cornerRadius;
  final double notchX;
  final double notchRadius;
  final Color borderColor;
  final Color perforationColor;

  @override
  void paint(Canvas canvas, Size size) {
    final startY = notchRadius + 3.0;
    final endY = size.height - notchRadius - 3.0;

    final seamBackingPaint = Paint()
      ..color = const Color(0x52080A10)
      ..strokeWidth = 2.0;
    canvas.drawLine(
      Offset(notchX, startY),
      Offset(notchX, endY),
      seamBackingPaint,
    );

    final dashPaint = Paint()
      ..color = perforationColor
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.butt;
    const dashLen = 3.5;
    const dashGap = 4.0;
    double y = startY;
    while (y < endY) {
      canvas.drawLine(
        Offset(notchX, y),
        Offset(notchX, (y + dashLen).clamp(startY, endY)),
        dashPaint,
      );
      y += dashLen + dashGap;
    }

    final borderPath = _buildCinemaTicketPath(
      size,
      cornerRadius: cornerRadius,
      notchX: notchX,
      notchRadius: notchRadius,
      inset: 0.5,
    );
    final borderPaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(borderPath, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _CinemaTicketForegroundPainter oldDelegate) =>
      oldDelegate.cornerRadius != cornerRadius ||
      oldDelegate.notchX != notchX ||
      oldDelegate.notchRadius != notchRadius ||
      oldDelegate.borderColor != borderColor ||
      oldDelegate.perforationColor != perforationColor;
}

class _TicketMetric extends StatelessWidget {
  const _TicketMetric({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: OmnimeColors.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w500,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            maxLines: 1,
            style: TextStyle(
              color: valueColor,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1;
    const dashWidth = 4.0;
    const dashSpace = 4.0;
    double x = 0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, 0),
        Offset((x + dashWidth).clamp(0.0, size.width), 0),
        paint,
      );
      x += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) =>
      oldDelegate.color != color;
}

class DiscoverLatestEpisodesRail extends StatelessWidget {
  const DiscoverLatestEpisodesRail({
    super.key,
    required this.items,
    required this.onTapItem,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    final columnCount = (items.length / 2).ceil();
    return SizedBox(
      height: 186,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: columnCount,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, colIndex) {
          final first = items[colIndex * 2];
          final second = colIndex * 2 + 1 < items.length
              ? items[colIndex * 2 + 1]
              : null;
          return SizedBox(
            width: 312,
            child: Column(
              children: [
                _EpisodeStripCard(item: first, onTap: () => onTapItem(first)),
                const SizedBox(height: 10),
                if (second != null)
                  _EpisodeStripCard(
                    item: second,
                    onTap: () => onTapItem(second),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _EpisodeStripCard extends StatelessWidget {
  const _EpisodeStripCard({required this.item, required this.onTap});

  final AnimeItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final timePart = item.uploadedAgo ?? 'Baru dirilis';
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 88,
        decoration: BoxDecoration(
          color: OmnimeColors.surfaceCard,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Row(
            children: [
              SizedBox(
                width: 64,
                height: 88,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    OmnimeArtwork(
                      imageUrl: item.posterUrl,
                      assetPath: item.assetPoster,
                      fit: BoxFit.cover,
                    ),
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: OmnimeColors.primaryBlue,
                          borderRadius: BorderRadius.circular(9999),
                        ),
                        child: Text(
                          item.episodeBadge,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        item.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OmnimeColors.textPrimary,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$timePart · ${item.type}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OmnimeColors.textMuted,
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '★ ${item.displayRating} · Sub Indo',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: OmnimeColors.warningAmber,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(
                    color: OmnimeColors.primaryBlue,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: const OmnimePlayIcon(size: 14),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DiscoverUpcomingRail extends StatelessWidget {
  const DiscoverUpcomingRail({
    super.key,
    required this.items,
    required this.onTapItem,
  });

  final List<AnimeItem> items;
  final ValueChanged<AnimeItem> onTapItem;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 222,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          final item = items[index];
          return GestureDetector(
            onTap: () => onTapItem(item),
            child: SizedBox(
              width: 126,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 126,
                    height: 176,
                    decoration: BoxDecoration(
                      color: OmnimeColors.surfaceCard,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.09),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          OmnimeArtwork(
                            imageUrl: item.posterUrl,
                            assetPath: item.assetPoster,
                            fit: BoxFit.cover,
                          ),
                          Positioned(
                            top: 8,
                            left: 8,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: OmnimeColors.obsidian.withValues(
                                  alpha: 0.85,
                                ),
                                borderRadius: BorderRadius.circular(9999),
                              ),
                              child: Text(
                                item.type,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.type} · Upcoming',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: OmnimeColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
