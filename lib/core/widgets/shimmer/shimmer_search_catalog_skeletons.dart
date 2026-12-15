part of '../omnime_shimmer.dart';

class OmnimeSearchSuggestSkeleton extends StatelessWidget {
  const OmnimeSearchSuggestSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    const titleWidths = <double>[188.0, 154.0, 204.0, 142.0];

    return OmnimeShimmerScope(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int i = 0; i < 4; i++) ...[
            OmnimeShimmerSurface(
              borderRadius: BorderRadius.circular(14),
              peakAlpha: 0.08,
              child: Container(
                width: double.infinity,
                height: 68,
                decoration: BoxDecoration(
                  color: OmnimeColors.surfaceCard,
                  borderRadius: BorderRadius.circular(14),
                ),
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.07),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: Row(
                  children: [
                    const _Bone(
                      width: 48,
                      height: 68,
                      radius: 0,
                      color: Color(0xFF1C2233),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Bone(
                              width: titleWidths[i],
                              height: 13.5,
                              radius: 5,
                              color: const Color(0xFF22283A),
                            ),
                            const SizedBox(height: 6),
                            const _Bone(
                              width: 116,
                              height: 10.5,
                              radius: 4,
                              color: Color(0xFF191F2E),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Padding(
                      padding: EdgeInsets.only(right: 14),
                      child: _Bone(
                        width: 8,
                        height: 12,
                        radius: 3,
                        color: Color(0xFF1D2333),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 2),
          OmnimeShimmerSurface(
            borderRadius: BorderRadius.circular(9999),
            peakAlpha: 0.08,
            child: Container(
              width: double.infinity,
              height: 46,
              decoration: BoxDecoration(
                color: const Color(0xFF112040),
                borderRadius: BorderRadius.circular(9999),
                border: Border.all(
                  color: OmnimeColors.primaryBlue.withValues(alpha: 0.30),
                ),
              ),
              child: const Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _Bone(
                      width: 14,
                      height: 14,
                      radius: 9999,
                      color: Color(0xFF2B4A8A),
                    ),
                    SizedBox(width: 8),
                    _Bone(
                      width: 164,
                      height: 12,
                      radius: 6,
                      color: Color(0xFF243E75),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class OmnimeSearchResultsSkeleton extends StatelessWidget {
  const OmnimeSearchResultsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    const filterWidths = <double>[86.0, 68.0, 58.0, 52.0, 110.0];
    const cardTitleWidths = <double>[186.0, 152.0, 204.0, 166.0];
    const cardSubWidths = <double>[142.0, 124.0, 158.0, 134.0];

    return OmnimeShimmerScope(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const NeverScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: List<Widget>.generate(filterWidths.length, (i) {
                final isFirst = i == 0;
                return Padding(
                  padding: EdgeInsets.only(
                    right: i < filterWidths.length - 1 ? 8 : 0,
                  ),
                  child: OmnimeShimmerSurface(
                    borderRadius: BorderRadius.circular(9999),
                    peakAlpha: 0.08,
                    child: Container(
                      width: filterWidths[i],
                      height: 36,
                      decoration: BoxDecoration(
                        color: isFirst
                            ? const Color(0xFF16274B)
                            : OmnimeColors.surfaceCard,
                        borderRadius: BorderRadius.circular(9999),
                        border: Border.all(
                          color: isFirst
                              ? OmnimeColors.primaryBlue.withValues(alpha: 0.40)
                              : Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _ShimmerBone(
                  width: 138,
                  height: 14,
                  radius: 5,
                  peakAlpha: 0.08,
                  color: Color(0xFF202638),
                ),
                _ShimmerBone(
                  width: 78,
                  height: 12,
                  radius: 4,
                  peakAlpha: 0.08,
                  color: Color(0xFF191F2E),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              children: List<Widget>.generate(4, (index) {
                return Padding(
                  padding: EdgeInsets.only(bottom: index == 3 ? 0 : 10),
                  child: OmnimeShimmerSurface(
                    borderRadius: BorderRadius.circular(16),
                    peakAlpha: 0.08,
                    child: Container(
                      width: double.infinity,
                      height: 112,
                      decoration: BoxDecoration(
                        color: OmnimeColors.surfaceCard,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      foregroundDecoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.07),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Row(
                        children: [
                          const _Bone(
                            width: 78,
                            height: 112,
                            radius: 0,
                            color: Color(0xFF1C2233),
                          ),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _Bone(
                                    width: cardTitleWidths[index],
                                    height: 14.5,
                                    radius: 5,
                                    color: const Color(0xFF22283A),
                                  ),
                                  const SizedBox(height: 5),
                                  _Bone(
                                    width: cardSubWidths[index],
                                    height: 11,
                                    radius: 4,
                                    color: const Color(0xFF191F2E),
                                  ),
                                  const SizedBox(height: 5),
                                  const _Bone(
                                    width: double.infinity,
                                    height: 11,
                                    radius: 4,
                                    color: Color(0xFF171C2A),
                                  ),
                                  const Spacer(),
                                  const Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Row(
                                        children: [
                                          _Bone(
                                            width: 44,
                                            height: 20,
                                            radius: 6,
                                            color: Color(0xFF1C2233),
                                          ),
                                          SizedBox(width: 8),
                                          _Bone(
                                            width: 34,
                                            height: 12,
                                            radius: 4,
                                            color: Color(0xFF202534),
                                          ),
                                        ],
                                      ),
                                      _Bone(
                                        width: 66,
                                        height: 28,
                                        radius: 9999,
                                        color: Color(0xFF1B2B4E),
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
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class OmnimeCatalogGridSkeleton extends StatelessWidget {
  const OmnimeCatalogGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          children: List<Widget>.generate(3, (row) {
            return Padding(
              padding: EdgeInsets.only(bottom: row == 2 ? 0 : 14),
              child: Row(
                children: [
                  Expanded(child: _catalogCardBone()),
                  const SizedBox(width: 12),
                  Expanded(child: _catalogCardBone()),
                ],
              ),
            );
          }),
        ),
      ),
    );
  }

  static Widget _catalogCardBone() {
    return const AspectRatio(
      aspectRatio: 194 / 256,
      child: _ShimmerCardBox(
        width: double.infinity,
        height: double.infinity,
        radius: 18,
        peakAlpha: 0.11,
        padding: EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(
                  width: 48,
                  height: 22,
                  radius: 9999,
                  color: Color(0xFF1C2131),
                ),
                _Bone(
                  width: 44,
                  height: 22,
                  radius: 9999,
                  color: Color(0xFF1C2131),
                ),
              ],
            ),
            Spacer(),
            Padding(
              padding: EdgeInsets.fromLTRB(2, 0, 2, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Bone(width: 124, height: 15, radius: 5),
                  SizedBox(height: 5),
                  _Bone(
                    width: 96,
                    height: 11,
                    radius: 4,
                    color: Color(0xFF181C28),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
