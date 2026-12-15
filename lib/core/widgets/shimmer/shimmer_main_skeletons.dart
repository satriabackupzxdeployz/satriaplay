part of '../omnime_shimmer.dart';

class OmnimeHomeSkeleton extends StatelessWidget {
  const OmnimeHomeSkeleton({
    super.key,
    required this.bottomInset,
  });

  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;

    return OmnimeShimmerScope(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20, topPadding + 16, 20, bottomInset),
        children: [
          _ShimmerCardBox(
            height: 380,
            radius: 22,
            peakAlpha: 0.11,
            borderAlpha: 0.063,
            padding: const EdgeInsets.all(20),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Row(
                  children: [
                    _Bone(
                      width: 104,
                      height: 22,
                      radius: 9999,
                      color: Color(0xFF1C202E),
                    ),
                    SizedBox(width: 8),
                    _Bone(
                      width: 52,
                      height: 22,
                      radius: 9999,
                      color: Color(0xFF1C202E),
                    ),
                  ],
                ),
                SizedBox(height: 12),
                _Bone(
                  width: 236,
                  height: 28,
                  radius: 8,
                  color: Color(0xFF1F2433),
                ),
                SizedBox(height: 10),
                _Bone(
                  width: 176,
                  height: 14,
                  radius: 7,
                  color: Color(0xFF181C28),
                ),
                SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      flex: 22,
                      child: _Bone(
                        height: 44,
                        radius: 9999,
                        color: Color(0xFF1F2433),
                      ),
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      flex: 10,
                      child: _Bone(
                        height: 44,
                        radius: 9999,
                        color: Color(0xFF181C28),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Align(
            alignment: Alignment.centerLeft,
            child: _ShimmerBone(
              width: 164,
              height: 18,
              radius: 6,
              peakAlpha: 0.12,
              color: Color(0xFF1A1E2B),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: List<Widget>.generate(3, (i) {
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: i == 0 ? 0 : 6,
                    right: i == 2 ? 0 : 6,
                  ),
                  child: const _ShimmerCardBox(
                    height: 148,
                    radius: 16,
                    peakAlpha: 0.12,
                    borderAlpha: 0.052,
                    child: SizedBox.shrink(),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 24),
          const Align(
            alignment: Alignment.centerLeft,
            child: _ShimmerBone(
              width: 142,
              height: 18,
              radius: 6,
              peakAlpha: 0.12,
              color: Color(0xFF1A1E2B),
            ),
          ),
          const SizedBox(height: 12),
          const OmnimeScheduleRowSkeleton(height: 108, thumbWidth: 118),
          const SizedBox(height: 12),
          const OmnimeScheduleRowSkeleton(height: 108, thumbWidth: 118),
        ],
      ),
    );
  }
}

class OmnimeProfileSkeleton extends StatelessWidget {
  const OmnimeProfileSkeleton({
    super.key,
    required this.bottomInset,
  });

  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: SafeArea(
        bottom: false,
        child: ListView(
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 14, 20, bottomInset),
          children: [
            const Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _ShimmerBone(
                        width: 108,
                        height: 28,
                        radius: 8,
                        color: Color(0xFF1F2433),
                      ),
                      SizedBox(height: 6),
                      _ShimmerBone(
                        width: 196,
                        height: 13,
                        radius: 6,
                        color: Color(0xFF181C28),
                      ),
                    ],
                  ),
                ),
                _ShimmerBone(
                  width: 40,
                  height: 40,
                  radius: 9999,
                  color: Color(0xFF1A1E2B),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _ShimmerCardBox(
              radius: 20,
              borderAlpha: 0.06,
              padding: const EdgeInsets.fromLTRB(17, 17, 17, 15),
              child: Column(
                children: [
                  const Row(
                    children: [
                      _Bone(
                        width: 52,
                        height: 52,
                        radius: 9999,
                        color: Color(0xFF202638),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Bone(
                              width: 128,
                              height: 16,
                              radius: 6,
                              color: Color(0xFF22283A),
                            ),
                            SizedBox(height: 6),
                            _Bone(
                              width: 156,
                              height: 12,
                              radius: 5,
                              color: Color(0xFF1A1F2E),
                            ),
                            SizedBox(height: 8),
                            _Bone(
                              width: 78,
                              height: 20,
                              radius: 999,
                              color: Color(0xFF1C2131),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(width: 8),
                      _Bone(
                        width: 78,
                        height: 34,
                        radius: 9999,
                        color: Color(0xFF1D2334),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Container(
                      height: 1,
                      color: Colors.white.withValues(alpha: 0.06),
                    ),
                  ),
                  const Row(
                    children: [
                      _ProfileStatBone(valueWidth: 28, labelWidth: 54),
                      _ProfileStatBone(valueWidth: 28, labelWidth: 48),
                      _ProfileStatBone(valueWidth: 48, labelWidth: 64),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const _ShimmerCardBox(
              height: 40,
              radius: 9999,
              borderAlpha: 0.06,
              padding: EdgeInsets.all(4),
              child: Row(
                children: [
                  Expanded(
                    child: _Bone(
                      height: 32,
                      radius: 9999,
                      color: Color(0xFF20273B),
                    ),
                  ),
                  SizedBox(width: 8),
                  Expanded(child: SizedBox()),
                  SizedBox(width: 8),
                  Expanded(child: SizedBox()),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const Align(
              alignment: Alignment.centerLeft,
              child: _ShimmerBone(
                width: 174,
                height: 18,
                radius: 6,
                color: Color(0xFF1E2332),
              ),
            ),
            const SizedBox(height: 12),
            const SizedBox(
              height: 146,
              child: Row(
                children: [
                  Expanded(
                    flex: 68,
                    child: _ContinueCardBone(titleWidth: 148, subWidth: 102),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    flex: 32,
                    child: _ContinueCardBone(titleWidth: 68, subWidth: 52),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            const Align(
              alignment: Alignment.centerLeft,
              child: _ShimmerBone(
                width: 148,
                height: 18,
                radius: 6,
                color: Color(0xFF1E2332),
              ),
            ),
            const SizedBox(height: 12),
            _ShimmerGroupedCard(
              rowCount: 3,
              radius: 18,
              borderAlpha: 0.06,
              dividerMargin: const EdgeInsets.only(left: 88),
              dividerAlpha: 0.05,
              rowBuilder: (_) => const Padding(
                padding: EdgeInsets.all(12),
                child: Row(
                  children: [
                    _Bone(
                      width: 64,
                      height: 58,
                      radius: 10,
                      color: Color(0xFF1C2130),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Bone(width: 162, height: 14, radius: 5),
                          SizedBox(height: 7),
                          _Bone(
                            width: 118,
                            height: 11,
                            radius: 4,
                            color: Color(0xFF191D2B),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ProfileStatBone extends StatelessWidget {
  const _ProfileStatBone({
    required this.valueWidth,
    required this.labelWidth,
  });

  final double valueWidth;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          _Bone(width: valueWidth, height: 15, radius: 5),
          const SizedBox(height: 5),
          _Bone(
            width: labelWidth,
            height: 11,
            radius: 4,
            color: const Color(0xFF191D2B),
          ),
        ],
      ),
    );
  }
}

class _ContinueCardBone extends StatelessWidget {
  const _ContinueCardBone({
    required this.titleWidth,
    required this.subWidth,
  });

  final double titleWidth;
  final double subWidth;

  @override
  Widget build(BuildContext context) {
    return _ShimmerCardBox(
      width: double.infinity,
      height: double.infinity,
      radius: 16,
      borderAlpha: 0.06,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          _Bone(width: titleWidth, height: 14, radius: 5),
          const SizedBox(height: 6),
          _Bone(
            width: subWidth,
            height: 10,
            radius: 4,
            color: const Color(0xFF191D2B),
          ),
          const SizedBox(height: 10),
          const _Bone(
            width: double.infinity,
            height: 4,
            radius: 999,
            color: Color(0xFF1F273B),
          ),
        ],
      ),
    );
  }
}

class OmnimeDetailSkeleton extends StatelessWidget {
  const OmnimeDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    final bottomPadding = MediaQuery.of(context).padding.bottom + 28;

    return OmnimeShimmerScope(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(0, 0, 0, bottomPadding),
        children: [
          SizedBox(
            height: 336,
            child: Stack(
              fit: StackFit.expand,
              children: [
                OmnimeShimmerSurface(
                  borderRadius: BorderRadius.zero,
                  child: Container(color: const Color(0xFF141824)),
                ),
                const Positioned(
                  left: 20,
                  right: 20,
                  bottom: 8,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      _ShimmerBone(
                        width: 106,
                        height: 152,
                        radius: 14,
                        color: Color(0xFF1F2536),
                      ),
                      SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _ShimmerBone(
                              width: 120,
                              height: 22,
                              radius: 999,
                              color: Color(0xFF20273B),
                            ),
                            SizedBox(height: 10),
                            _ShimmerBone(
                              width: 190,
                              height: 22,
                              radius: 8,
                              color: Color(0xFF23293C),
                            ),
                            SizedBox(height: 8),
                            _ShimmerBone(
                              width: 146,
                              height: 13,
                              radius: 6,
                              color: Color(0xFF1A1F2E),
                            ),
                            SizedBox(height: 8),
                            _ShimmerBone(
                              width: 168,
                              height: 13,
                              radius: 6,
                              color: Color(0xFF1A1F2E),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: topPadding + 10,
                  left: 20,
                  child: const _ShimmerBone(
                    width: 44,
                    height: 44,
                    radius: 9999,
                    color: Color(0xFF1D2334),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                Expanded(
                  flex: 6,
                  child: _ShimmerBone(
                    height: 48,
                    radius: 9999,
                    color: Color(0xFF1E263B),
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  flex: 3,
                  child: _ShimmerBone(
                    height: 48,
                    radius: 9999,
                    color: Color(0xFF181D2C),
                  ),
                ),
                SizedBox(width: 10),
                _ShimmerBone(
                  width: 48,
                  height: 48,
                  radius: 9999,
                  color: Color(0xFF181D2C),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ShimmerBone(width: 72, height: 30, radius: 9999),
                _ShimmerBone(width: 92, height: 30, radius: 9999),
                _ShimmerBone(width: 84, height: 30, radius: 9999),
                _ShimmerBone(width: 76, height: 30, radius: 9999),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ShimmerBone(width: 82, height: 18, radius: 6),
                SizedBox(height: 10),
                _ShimmerBone(
                  width: double.infinity,
                  height: 13,
                  radius: 5,
                  surfaceRadius: 6,
                  color: Color(0xFF181C28),
                ),
                SizedBox(height: 7),
                _ShimmerBone(
                  width: double.infinity,
                  height: 13,
                  radius: 5,
                  surfaceRadius: 6,
                  color: Color(0xFF181C28),
                ),
                SizedBox(height: 7),
                _ShimmerBone(
                  width: 240,
                  height: 13,
                  radius: 5,
                  surfaceRadius: 6,
                  color: Color(0xFF181C28),
                ),
              ],
            ),
          ),
          const SizedBox(height: 26),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _ShimmerBone(width: 132, height: 18, radius: 6),
                SizedBox(height: 14),
                OmnimeScheduleRowSkeleton(height: 86, thumbWidth: 112),
                SizedBox(height: 10),
                OmnimeScheduleRowSkeleton(height: 86, thumbWidth: 112),
                SizedBox(height: 10),
                OmnimeScheduleRowSkeleton(height: 86, thumbWidth: 112),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class OmnimeScheduleBodySkeleton extends StatelessWidget {
  const OmnimeScheduleBodySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                _ShimmerBone(width: 168, height: 18, radius: 6),
                Spacer(),
                _ShimmerBone(
                  width: 112,
                  height: 12,
                  radius: 5,
                  color: Color(0xFF181C28),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (int c = 0; c < 2; c++) ...[
                  if (c == 1) const SizedBox(width: 12),
                  const Expanded(
                    child: _ShimmerCardBox(
                      width: double.infinity,
                      height: 238,
                      radius: 18,
                      borderAlpha: 0.06,
                      padding: EdgeInsets.all(10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _Bone(
                                width: 66,
                                height: 20,
                                radius: 9999,
                                color: Color(0xFF1E2436),
                              ),
                              _Bone(
                                width: 38,
                                height: 20,
                                radius: 9999,
                                color: Color(0xFF1B2030),
                              ),
                            ],
                          ),
                          Spacer(),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 2),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                _Bone(
                                  width: double.infinity,
                                  height: 15,
                                  radius: 5,
                                  color: Color(0xFF22283A),
                                ),
                                SizedBox(height: 6),
                                _Bone(
                                  width: 98,
                                  height: 11,
                                  radius: 4,
                                  color: Color(0xFF191D2B),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 2),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 24),
            const Row(
              children: [
                _ShimmerBone(width: 96, height: 18, radius: 6),
                Spacer(),
                _ShimmerBone(
                  width: 126,
                  height: 12,
                  radius: 5,
                  color: Color(0xFF181C28),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _ShimmerGroupedCard(
              rowCount: 4,
              radius: 18,
              borderAlpha: 0.06,
              dividerMargin: const EdgeInsets.symmetric(horizontal: 14),
              dividerAlpha: 0.05,
              rowBuilder: (_) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      child: Column(
                        children: [
                          _Bone(width: 40, height: 14, radius: 4),
                          SizedBox(height: 4),
                          _Bone(
                            width: 24,
                            height: 9,
                            radius: 3,
                            color: Color(0xFF191D2B),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    _Bone(
                      width: 42,
                      height: 58,
                      radius: 8,
                      color: Color(0xFF1C2130),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Bone(width: 152, height: 14, radius: 5),
                          SizedBox(height: 7),
                          _Bone(
                            width: 108,
                            height: 11,
                            radius: 4,
                            color: Color(0xFF191D2B),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 10),
                    _Bone(width: 48, height: 24, radius: 9999),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OmnimeScheduleRowSkeleton extends StatelessWidget {
  const OmnimeScheduleRowSkeleton({
    super.key,
    this.height = 84,
    this.thumbWidth = 64,
  });

  final double height;
  final double thumbWidth;

  @override
  Widget build(BuildContext context) {
    return _ShimmerCardBox(
      height: height,
      radius: 16,
      peakAlpha: 0.11,
      borderAlpha: 0.052,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          _Bone(
            width: thumbWidth,
            height: double.infinity,
            radius: 10,
            color: const Color(0xFF1C202E),
          ),
          const SizedBox(width: 14),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _Bone(
                  width: 172,
                  height: 16,
                  radius: 5,
                  color: Color(0xFF1F2433),
                ),
                SizedBox(height: 8),
                _Bone(
                  width: 118,
                  height: 12,
                  radius: 5,
                  color: Color(0xFF181C28),
                ),
                SizedBox(height: 8),
                _Bone(
                  width: 84,
                  height: 12,
                  radius: 5,
                  color: Color(0xFF181C28),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
