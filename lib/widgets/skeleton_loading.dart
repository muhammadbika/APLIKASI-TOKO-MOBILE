import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

const _skeletonGray = Color(0xFFE0E4E7);
const _skeletonHighlight = Color(0xFFFAFBFC);
const _skeletonEffect = ShimmerEffect(
  baseColor: _skeletonGray,
  highlightColor: _skeletonHighlight,
  duration: Duration(milliseconds: 1100),
);

class SkeletonLoadingList extends StatelessWidget {
  const SkeletonLoadingList({
    this.itemCount = 5,
    this.itemHeight = 76,
    this.leadingSize = 42,
    this.trailingWidth = 34,
    this.trailingHeight = 24,
    this.trailingSecondary = false,
    this.gap = 8,
    this.card = true,
    this.scrollable = false,
    super.key,
  });

  final int itemCount;
  final double itemHeight;
  final double leadingSize;
  final double trailingWidth;
  final double trailingHeight;
  final bool trailingSecondary;
  final double gap;
  final bool card;
  final bool scrollable;

  @override
  Widget build(BuildContext context) {
    Widget buildItem(int index) => Container(
          height: itemHeight,
          margin: EdgeInsets.only(bottom: gap),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: card
              ? BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: _skeletonGray),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14012D1D),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                )
              : null,
          child: Row(
            children: [
              if (leadingSize > 0) ...[
                if (leadingSize <= 40)
                  _IconSkeleton(size: leadingSize)
                else
                  _BoneBox(
                    width: leadingSize,
                    height: leadingSize,
                    radius: 12,
                  ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _BoneBox(width: 108 - (index % 3) * 12, height: 13),
                    const SizedBox(height: 8),
                    _BoneBox(width: 76 + (index % 2) * 12, height: 11),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _BoneBox(
                    width: trailingWidth,
                    height: trailingHeight,
                    radius: 12,
                  ),
                  if (trailingSecondary) ...[
                    const SizedBox(height: 4),
                    const _PlusButtonSkeleton(size: 22),
                  ],
                ],
              ),
            ],
          ),
        );

    return _GraySkeleton(
      child: scrollable
          ? ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: itemCount,
              itemBuilder: (context, index) => buildItem(index),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: List.generate(itemCount, buildItem),
            ),
    );
  }
}

class SkeletonCashierGrid extends StatelessWidget {
  const SkeletonCashierGrid({
    required this.itemHeight,
    required this.horizontalPadding,
    this.hasCart = false,
    super.key,
  });

  final double itemHeight;
  final double horizontalPadding;
  final bool hasCart;

  @override
  Widget build(BuildContext context) => _GraySkeleton(
    child: GridView.builder(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        2,
        horizontalPadding,
        hasCart ? 104 : 24,
      ),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        mainAxisExtent: itemHeight,
      ),
      itemCount: 6,
      itemBuilder: (context, index) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _skeletonGray),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14012D1D),
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 112,
              child: Stack(
                children: const [
                  _BoneBox(width: double.infinity, height: 112),
                  Positioned(
                    left: 7,
                    top: 7,
                    child: _BoneBox(width: 54, height: 20, radius: 10),
                  ),
                  Positioned(
                    right: 7,
                    top: 7,
                    child: _BoneBox(width: 24, height: 24, radius: 12),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _BoneBox(width: 92 - (index % 2) * 12, height: 13),
                    const SizedBox(height: 7),
                    const _BoneBox(width: 68, height: 11),
                    const Spacer(),
                    const Align(
                      alignment: Alignment.centerRight,
                      child: _PlusButtonSkeleton(size: 30),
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
}

class SkeletonCashierCartBar extends StatelessWidget {
  const SkeletonCashierCartBar({super.key});

  @override
  Widget build(BuildContext context) => _GraySkeleton(
    child: Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _skeletonGray),
      ),
      child: Row(
        children: const [
          _IconSkeleton(size: 34),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BoneBox(width: 100, height: 12),
                SizedBox(height: 5),
                _BoneBox(width: 72, height: 10),
              ],
            ),
          ),
          SizedBox(width: 12),
          _ActionButtonSkeleton(width: 86),
        ],
      ),
    ),
  );
}

class SkeletonHomeDashboard extends StatelessWidget {
  const SkeletonHomeDashboard({super.key});

  @override
  Widget build(BuildContext context) => _GraySkeleton(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SkeletonCard(
          height: 150,
          radius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  _IconSkeleton(size: 22),
                  SizedBox(width: 8),
                  _BoneBox(width: 96, height: 12),
                ],
              ),
              const SizedBox(height: 12),
              const _BoneBox(width: 190, height: 30),
              const Spacer(),
              const Align(
                alignment: Alignment.centerRight,
                child: _ActionButtonSkeleton(width: 118),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: const [
            Expanded(
              child: _SkeletonCard(
                height: 78,
                radius: 20,
                child: _QuickAccessSkeleton(),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: _SkeletonCard(
                height: 78,
                radius: 20,
                child: _QuickAccessSkeleton(),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _SkeletonCard(
          height: 184,
          radius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _BoneBox(width: 112, height: 16),
                  _BoneBox(width: 76, height: 26, radius: 13),
                ],
              ),
              const SizedBox(height: 12),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: const [
                    _BoneBox(width: 18, height: 30, radius: 6),
                    _BoneBox(width: 18, height: 48, radius: 6),
                    _BoneBox(width: 18, height: 38, radius: 6),
                    _BoneBox(width: 18, height: 62, radius: 6),
                    _BoneBox(width: 18, height: 42, radius: 6),
                    _BoneBox(width: 18, height: 54, radius: 6),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _BoneBox(width: 64, height: 11),
                  _BoneBox(width: 64, height: 11),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        _SkeletonCard(
          height: 176,
          radius: 22,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              Row(
                children: [
                  _BoneBox(width: 24, height: 24, radius: 12),
                  SizedBox(width: 8),
                  _BoneBox(width: 138, height: 16),
                ],
              ),
              SizedBox(height: 14),
              _RecentRowSkeleton(),
              SizedBox(height: 10),
              _RecentRowSkeleton(),
              SizedBox(height: 10),
              _RecentRowSkeleton(),
            ],
          ),
        ),
      ],
    ),
  );
}

class SkeletonReportGrid extends StatelessWidget {
  const SkeletonReportGrid({super.key});

  @override
  Widget build(BuildContext context) => _GraySkeleton(
    child: LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = (constraints.maxWidth - 10) / 2;
        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var index = 0; index < 5; index++)
              _SkeletonCard(
                width: index == 4 ? constraints.maxWidth : tileWidth,
                height: index == 4 ? 118 : 100,
                radius: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        const _BoneIcon(size: 18),
                        const SizedBox(width: 6),
                        _BoneBox(width: 72 + index * 8, height: 12),
                      ],
                    ),
                    _BoneBox(width: index == 4 ? 190 : 104, height: 22),
                    if (index == 0 || index == 2)
                      const _BoneBox(width: 84, height: 10),
                  ],
                ),
              ),
          ],
        );
      },
    ),
  );
}

class SkeletonHistoryRows extends StatelessWidget {
  const SkeletonHistoryRows({this.itemCount = 5, super.key});

  final int itemCount;

  @override
  Widget build(BuildContext context) => _GraySkeleton(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: List.generate(
        itemCount,
        (index) => Container(
          height: 82,
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: _skeletonGray)),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  _BoneBox(width: 88 + (index % 2) * 16, height: 13),
                  const Spacer(),
                  const _BoneBox(width: 62, height: 22, radius: 11),
                ],
              ),
              Row(
                children: [
                  const _BoneIcon(size: 16),
                  const SizedBox(width: 6),
                  _BoneBox(width: 82 + (index % 3) * 8, height: 11),
                  const Spacer(),
                  const _BoneBox(width: 74, height: 14),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class SkeletonSettingsForm extends StatelessWidget {
  const SkeletonSettingsForm({super.key});

  @override
  Widget build(BuildContext context) => _GraySkeleton(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...List.generate(
          6,
          (index) => Padding(
            padding: const EdgeInsets.only(bottom: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _BoneBox(width: 112 + (index % 2) * 20, height: 12),
                const SizedBox(height: 8),
                if (index == 4)
                  const _SwitchRowSkeleton()
                else
                  _BoneBox(
                    width: double.infinity,
                    height: index == 5 ? 72 : 48,
                    radius: 14,
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        const Align(
          alignment: Alignment.centerRight,
          child: _ActionButtonSkeleton(width: 132),
        ),
      ],
    ),
  );
}

class SkeletonLoadingBlock extends StatelessWidget {
  const SkeletonLoadingBlock({
    required this.width,
    required this.height,
    this.label = 'Memuat data',
    this.radius = 6,
    this.photo = false,
    super.key,
  });

  final double width;
  final double height;
  final String label;
  final double radius;
  final bool photo;

  @override
  Widget build(BuildContext context) => _GraySkeleton(
    child: SizedBox(
      width: width,
      height: height,
      child: photo
          ? const Center(child: _PhotoIconSkeleton())
          : label.isEmpty
          ? _BoneBox(width: width, height: height, radius: radius)
          : Center(child: _BoneBox(width: width * 0.7, height: 12)),
    ),
  );
}

class _GraySkeleton extends StatelessWidget {
  const _GraySkeleton({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Skeletonizer.zone(
    enabled: true,
    effect: _skeletonEffect,
    containersColor: _skeletonGray,
    ignorePointers: true,
    child: child,
  );
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard({
    this.width,
    required this.height,
    required this.radius,
    this.child,
  });

  final double? width;
  final double height;
  final double radius;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: _skeletonGray),
      boxShadow: const [
        BoxShadow(
          color: Color(0x14012D1D),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

class _QuickAccessSkeleton extends StatelessWidget {
  const _QuickAccessSkeleton();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: _skeletonGray,
          borderRadius: BorderRadius.circular(12),
        ),
        child: _BoneIcon(size: 23),
      ),
      const SizedBox(width: 6),
      const Expanded(child: _BoneBox(width: 56, height: 14)),
      const SizedBox(width: 4),
      const _BoneIcon(size: 22),
    ],
  );
}

class _ActionButtonSkeleton extends StatelessWidget {
  const _ActionButtonSkeleton({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: 36,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: _skeletonGray,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: const [
        _BoneIcon(size: 20),
        SizedBox(width: 7),
        _BoneBox(width: 72, height: 11),
      ],
    ),
  );
}

class _RecentRowSkeleton extends StatelessWidget {
  const _RecentRowSkeleton();

  @override
  Widget build(BuildContext context) => Row(
    children: const [
        _BoneIcon(size: 24),
      SizedBox(width: 8),
      Expanded(child: _BoneBox(width: double.infinity, height: 12)),
      SizedBox(width: 12),
      _BoneBox(width: 58, height: 12),
    ],
  );
}

class _SwitchRowSkeleton extends StatelessWidget {
  const _SwitchRowSkeleton();

  @override
  Widget build(BuildContext context) => Row(
    children: const [
      Expanded(child: _BoneBox(width: double.infinity, height: 14)),
      SizedBox(width: 12),
      _BoneBox(width: 42, height: 24, radius: 12),
    ],
  );
}

class _PlusButtonSkeleton extends StatelessWidget {
  const _PlusButtonSkeleton({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        _BoneBox(width: size, height: size, radius: size * 0.24),
        _BoneIcon(size: size * 0.78),
      ],
    ),
  );
}

class _IconSkeleton extends StatelessWidget {
  const _IconSkeleton({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        _BoneBox(width: size, height: size, radius: 12),
        _BoneIcon(size: size * 0.58),
      ],
    ),
  );
}

class _PhotoIconSkeleton extends StatelessWidget {
  const _PhotoIconSkeleton();

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 44,
    height: 38,
    child: Stack(
      alignment: Alignment.center,
      children: [
        _BoneBox(width: 42, height: 32, radius: 6),
        const Positioned(
          top: 8,
          right: 8,
          child: _BoneBox(width: 6, height: 6, radius: 3),
        ),
        const Positioned(
          bottom: 7,
          left: 8,
          child: _BoneBox(width: 26, height: 10, radius: 4),
        ),
      ],
    ),
  );
}

class _BoneBox extends StatelessWidget {
  const _BoneBox({
    this.width,
    this.height,
    this.radius = 6,
  });

  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    child: Bone(
      width: width,
      height: height,
      borderRadius: BorderRadius.circular(radius),
    ),
  );
}

class _BoneIcon extends StatelessWidget {
  const _BoneIcon({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => Bone.icon(size: size);
}
