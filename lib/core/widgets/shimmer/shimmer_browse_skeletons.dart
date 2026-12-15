part of '../omnime_shimmer.dart';

class OmnimeMoviesBodySkeleton extends StatelessWidget {
  const OmnimeMoviesBodySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _ShimmerCardBox(
              width: double.infinity,
              height: 244,
              radius: 20,
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _Bone(
                        width: 128,
                        height: 24,
                        radius: 9999,
                        color: Color(0xFF1E2434),
                      ),
                      _Bone(
                        width: 102,
                        height: 24,
                        radius: 9999,
                        color: Color(0xFF1B2030),
                      ),
                    ],
                  ),
                  Spacer(),
                  _Bone(
                    width: 210,
                    height: 22,
                    radius: 6,
                    color: Color(0xFF212738),
                  ),
                  SizedBox(height: 6),
                  _Bone(
                    width: 176,
                    height: 14,
                    radius: 4,
                    color: Color(0xFF1A202E),
                  ),
                  SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: _Bone(
                          width: double.infinity,
                          height: 40,
                          radius: 9999,
                          color: Color(0xFF1F273B),
                        ),
                      ),
                      SizedBox(width: 10),
                      _Bone(
                        width: 104,
                        height: 40,
                        radius: 9999,
                        color: Color(0xFF1B2030),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            const _Bone(width: 190, height: 20, radius: 6),
            const SizedBox(height: 6),
            const _Bone(
              width: 180,
              height: 13,
              radius: 4,
              color: Color(0xFF181C28),
            ),
            const SizedBox(height: 12),
            _ShimmerGroupedCard(
              rowCount: 2,
              peakAlpha: 0.11,
              dividerMargin: const EdgeInsets.only(left: 92, right: 14),
              rowBuilder: (_) => SizedBox(
                height: 92,
                child: Row(
                  children: [
                    Container(
                      width: 90,
                      height: 92,
                      color: const Color(0xFF1B2030),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Bone(width: 168, height: 15, radius: 5),
                          SizedBox(height: 7),
                          _Bone(
                            width: 132,
                            height: 12,
                            radius: 4,
                            color: Color(0xFF181C28),
                          ),
                          SizedBox(height: 7),
                          _Bone(
                            width: 112,
                            height: 11,
                            radius: 4,
                            color: Color(0xFF1A1F2E),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    const _Bone(
                      width: 34,
                      height: 34,
                      radius: 9999,
                      color: Color(0xFF1E2434),
                    ),
                    const SizedBox(width: 14),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 22),
            const _Bone(width: 184, height: 20, radius: 6),
            const SizedBox(height: 6),
            const _Bone(
              width: 152,
              height: 13,
              radius: 4,
              color: Color(0xFF181C28),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: _movieGridCardBone()),
                const SizedBox(width: 12),
                Expanded(child: _movieGridCardBone()),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static Widget _movieGridCardBone() {
    return const AspectRatio(
      aspectRatio: 194 / 262,
      child: _ShimmerCardBox(
        width: double.infinity,
        height: double.infinity,
        radius: 18,
        peakAlpha: 0.11,
        padding: EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Bone(
              width: 54,
              height: 22,
              radius: 9999,
              color: Color(0xFF1C2131),
            ),
            Spacer(),
            _Bone(width: 120, height: 15, radius: 5),
            SizedBox(height: 6),
            _Bone(
              width: 88,
              height: 11,
              radius: 4,
              color: Color(0xFF181C28),
            ),
          ],
        ),
      ),
    );
  }
}

class OmnimeNotificationsBodySkeleton extends StatelessWidget {
  const OmnimeNotificationsBodySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(width: 72, height: 18, radius: 5),
                _Bone(
                  width: 96,
                  height: 14,
                  radius: 4,
                  color: Color(0xFF1A2133),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _groupedRowsSkeleton(rowCount: 3, rowHeight: 84, posterWidth: 80),
            const SizedBox(height: 20),
            const _Bone(width: 176, height: 18, radius: 5),
            const SizedBox(height: 10),
            _groupedRowsSkeleton(rowCount: 3, rowHeight: 80, posterWidth: 78),
          ],
        ),
      ),
    );
  }

  static Widget _groupedRowsSkeleton({
    required int rowCount,
    required double rowHeight,
    required double posterWidth,
  }) {
    return _ShimmerGroupedCard(
      rowCount: rowCount,
      peakAlpha: 0.11,
      dividerMargin: EdgeInsets.only(left: posterWidth, right: 14),
      rowBuilder: (_) => SizedBox(
        height: rowHeight,
        child: Row(
          children: [
            Container(
              width: posterWidth,
              height: rowHeight,
              color: const Color(0xFF1B2030),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _Bone(width: 162, height: 14, radius: 4),
                  SizedBox(height: 6),
                  _Bone(
                    width: 140,
                    height: 12,
                    radius: 4,
                    color: Color(0xFF181C28),
                  ),
                  SizedBox(height: 6),
                  _Bone(
                    width: 78,
                    height: 10,
                    radius: 3,
                    color: Color(0xFF1A2030),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const _Bone(
              width: 30,
              height: 30,
              radius: 9999,
              color: Color(0xFF1C2131),
            ),
            const SizedBox(width: 14),
          ],
        ),
      ),
    );
  }
}

class OmnimeTrendingBodySkeleton extends StatelessWidget {
  const OmnimeTrendingBodySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(
                  width: 196,
                  height: 14,
                  radius: 4,
                  color: Color(0xFF181C28),
                ),
                _Bone(
                  width: 58,
                  height: 14,
                  radius: 4,
                  color: Color(0xFF1A2236),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const _ShimmerSpotlightCardSkeleton(
              height: 214,
              badge1Width: 96,
              badge1Height: 22,
              badge1Color: Color(0xFF21283B),
              badge2Width: 48,
              rightPillWidth: 102,
              titleWidth: 190,
              sub1Width: 164,
              sub1Height: 13,
              sub2Width: 176,
              ctaSpacer: 12,
              ctaPrimaryWidth: 86,
              ctaSecondaryWidth: 72,
              ctaHeight: 34,
            ),
            const SizedBox(height: 16),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(width: 118, height: 18, radius: 5),
                _Bone(
                  width: 44,
                  height: 13,
                  radius: 4,
                  color: Color(0xFF181C28),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _podiumCardBone()),
                const SizedBox(width: 12),
                Expanded(child: _podiumCardBone()),
              ],
            ),
            const SizedBox(height: 18),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(width: 116, height: 18, radius: 5),
                _Bone(
                  width: 74,
                  height: 13,
                  radius: 4,
                  color: Color(0xFF1A2236),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _ShimmerGroupedCard(
              rowCount: 4,
              peakAlpha: 0.11,
              dividerMargin: const EdgeInsets.only(left: 90, right: 14),
              rowBuilder: (_) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    _Bone(
                      width: 24,
                      height: 16,
                      radius: 4,
                      color: Color(0xFF1B2030),
                    ),
                    SizedBox(width: 12),
                    _Bone(
                      width: 40,
                      height: 56,
                      radius: 8,
                      color: Color(0xFF1C2130),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Bone(width: 168, height: 14, radius: 4),
                          SizedBox(height: 6),
                          _Bone(
                            width: 138,
                            height: 11,
                            radius: 4,
                            color: Color(0xFF181C28),
                          ),
                          SizedBox(height: 6),
                          _Bone(
                            width: 110,
                            height: 11,
                            radius: 4,
                            color: Color(0xFF1A2236),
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

  static Widget _podiumCardBone() {
    return const _ShimmerCardBox(
      width: double.infinity,
      height: 204,
      radius: 18,
      peakAlpha: 0.11,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Bone(
            width: double.infinity,
            height: 118,
            radius: 0,
            color: Color(0xFF1A202F),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 10, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Bone(width: 128, height: 14, radius: 4),
                SizedBox(height: 6),
                _Bone(
                  width: 100,
                  height: 11,
                  radius: 4,
                  color: Color(0xFF181C28),
                ),
                SizedBox(height: 6),
                _Bone(
                  width: 84,
                  height: 11,
                  radius: 4,
                  color: Color(0xFF1A2236),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class OmnimeLatestBodySkeleton extends StatelessWidget {
  const OmnimeLatestBodySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _ShimmerSpotlightCardSkeleton(
              height: 198,
              badge1Width: 82,
              badge2Width: 48,
              rightPillWidth: 72,
              titleWidth: 176,
              sub1Width: 132,
              sub2Width: 152,
              ctaPrimaryWidth: 98,
              ctaSecondaryWidth: 70,
            ),
            const SizedBox(height: 18),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(width: 124, height: 18, radius: 5),
                _Bone(
                  width: 44,
                  height: 13,
                  radius: 4,
                  color: Color(0xFF181C28),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _dropCardBone()),
                const SizedBox(width: 12),
                Expanded(child: _dropCardBone()),
              ],
            ),
            const SizedBox(height: 20),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(width: 162, height: 18, radius: 5),
                _Bone(
                  width: 76,
                  height: 13,
                  radius: 4,
                  color: Color(0xFF1A2236),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _ShimmerGroupedCard(
              rowCount: 4,
              peakAlpha: 0.11,
              dividerMargin: const EdgeInsets.only(left: 70, right: 14),
              rowBuilder: (_) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  children: [
                    _Bone(
                      width: 44,
                      height: 60,
                      radius: 10,
                      color: Color(0xFF1C2130),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Bone(width: 174, height: 14, radius: 4),
                          SizedBox(height: 6),
                          _Bone(
                            width: 146,
                            height: 11,
                            radius: 4,
                            color: Color(0xFF181C28),
                          ),
                          SizedBox(height: 6),
                          Row(
                            children: [
                              _Bone(
                                width: 44,
                                height: 16,
                                radius: 9999,
                                color: Color(0xFF1F2A42),
                              ),
                              SizedBox(width: 8),
                              _Bone(
                                width: 96,
                                height: 11,
                                radius: 4,
                                color: Color(0xFF191E2C),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 10),
                    _Bone(
                      width: 32,
                      height: 32,
                      radius: 9999,
                      color: Color(0xFF1D2334),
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

  static Widget _dropCardBone() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _ShimmerCardBox(
          width: double.infinity,
          height: 108,
          radius: 14,
          peakAlpha: 0.11,
          child: SizedBox.shrink(),
        ),
        SizedBox(height: 6),
        _Bone(width: 132, height: 14, radius: 4),
        SizedBox(height: 4),
        _Bone(
          width: 102,
          height: 11,
          radius: 4,
          color: Color(0xFF181C28),
        ),
        SizedBox(height: 4),
        _Bone(
          width: 78,
          height: 11,
          radius: 4,
          color: Color(0xFF1A2236),
        ),
      ],
    );
  }
}

class OmnimeDonghuaBodySkeleton extends StatelessWidget {
  const OmnimeDonghuaBodySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.only(top: 2, bottom: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _Bone(
                    width: 210,
                    height: 13,
                    radius: 4,
                    color: Color(0xFF181C28),
                  ),
                  _Bone(
                    width: 46,
                    height: 13,
                    radius: 4,
                    color: Color(0xFF1A2236),
                  ),
                ],
              ),
            ),
            const _ShimmerSpotlightCardSkeleton(
              height: 196,
              badge1Width: 68,
              badge2Width: 48,
              rightPillWidth: 64,
              titleWidth: 176,
              sub1Width: 136,
              sub2Width: 148,
              ctaPrimaryWidth: 82,
              ctaSecondaryWidth: 70,
            ),
            const SizedBox(height: 18),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(width: 132, height: 18, radius: 5),
                _Bone(
                  width: 46,
                  height: 13,
                  radius: 4,
                  color: Color(0xFF181C28),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _posterBone()),
                const SizedBox(width: 11),
                Expanded(child: _posterBone()),
                const SizedBox(width: 11),
                Expanded(child: _posterBone()),
              ],
            ),
            const SizedBox(height: 20),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(width: 128, height: 18, radius: 5),
                _Bone(
                  width: 46,
                  height: 13,
                  radius: 4,
                  color: Color(0xFF1A2236),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _ShimmerGroupedCard(
              rowCount: 4,
              peakAlpha: 0.11,
              dividerMargin: const EdgeInsets.only(left: 72, right: 14),
              rowBuilder: (_) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  children: [
                    _Bone(
                      width: 46,
                      height: 64,
                      radius: 10,
                      color: Color(0xFF1C2130),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Bone(width: 168, height: 14, radius: 4),
                          SizedBox(height: 6),
                          _Bone(
                            width: 142,
                            height: 11,
                            radius: 4,
                            color: Color(0xFF181C28),
                          ),
                          SizedBox(height: 6),
                          Row(
                            children: [
                              _Bone(
                                width: 48,
                                height: 16,
                                radius: 9999,
                                color: Color(0xFF1C202E),
                              ),
                              SizedBox(width: 8),
                              _Bone(
                                width: 104,
                                height: 11,
                                radius: 4,
                                color: Color(0xFF1A2236),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    _Bone(
                      width: 12,
                      height: 12,
                      radius: 4,
                      color: Color(0xFF1B2030),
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

  static Widget _posterBone() {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 126 / 162,
          child: _ShimmerCardBox(
            width: double.infinity,
            height: double.infinity,
            radius: 14,
            peakAlpha: 0.11,
            child: SizedBox.shrink(),
          ),
        ),
        SizedBox(height: 6),
        _Bone(width: 92, height: 13, radius: 4),
        SizedBox(height: 4),
        _Bone(
          width: 72,
          height: 10,
          radius: 4,
          color: Color(0xFF181C28),
        ),
      ],
    );
  }
}

class OmnimeUpcomingBodySkeleton extends StatelessWidget {
  const OmnimeUpcomingBodySkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return OmnimeShimmerScope(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _ShimmerSpotlightCardSkeleton(
              height: 202,
              badge1Width: 112,
              badge1Height: 21,
              badge2Width: 52,
              rightPillWidth: 96,
              titleWidth: 192,
              sub1Width: 120,
              sub2Width: 158,
              ctaPrimaryWidth: 86,
              ctaSecondaryWidth: 70,
            ),
            const SizedBox(height: 18),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(width: 130, height: 18, radius: 5),
                _Bone(
                  width: 78,
                  height: 13,
                  radius: 4,
                  color: Color(0xFF181C28),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _upcomingGridCardBone()),
                const SizedBox(width: 12),
                Expanded(child: _upcomingGridCardBone()),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _upcomingGridCardBone()),
                const SizedBox(width: 12),
                Expanded(child: _upcomingGridCardBone()),
              ],
            ),
            const SizedBox(height: 18),
            const Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _Bone(width: 112, height: 18, radius: 5),
                _Bone(
                  width: 72,
                  height: 13,
                  radius: 4,
                  color: Color(0xFF1A2236),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _ShimmerGroupedCard(
              rowCount: 3,
              peakAlpha: 0.11,
              dividerMargin: const EdgeInsets.only(left: 70, right: 14),
              rowBuilder: (_) => const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 9),
                child: Row(
                  children: [
                    _Bone(
                      width: 44,
                      height: 60,
                      radius: 10,
                      color: Color(0xFF1C2130),
                    ),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _Bone(width: 162, height: 14, radius: 4),
                          SizedBox(height: 6),
                          _Bone(
                            width: 118,
                            height: 11,
                            radius: 4,
                            color: Color(0xFF181C28),
                          ),
                          SizedBox(height: 6),
                          _Bone(
                            width: 126,
                            height: 11,
                            radius: 4,
                            color: Color(0xFF1A2236),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 10),
                    _Bone(
                      width: 64,
                      height: 28,
                      radius: 9999,
                      color: Color(0xFF1D2334),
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

  static Widget _upcomingGridCardBone() {
    return const _ShimmerCardBox(
      width: double.infinity,
      height: 198,
      radius: 18,
      peakAlpha: 0.11,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Bone(
            width: double.infinity,
            height: 116,
            radius: 0,
            color: Color(0xFF1B2030),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(12, 10, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Bone(width: 126, height: 14, radius: 4),
                SizedBox(height: 6),
                _Bone(
                  width: 96,
                  height: 11,
                  radius: 4,
                  color: Color(0xFF181C28),
                ),
                SizedBox(height: 6),
                _Bone(
                  width: 82,
                  height: 11,
                  radius: 4,
                  color: Color(0xFF1A2236),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
