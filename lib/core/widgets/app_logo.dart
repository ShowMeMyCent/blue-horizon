import 'package:flutter/material.dart';

/// Shows a region of an image asset given in source pixels, so the padded
/// brand artwork can be used at small sizes without re-exporting it.
class CroppedAsset extends StatelessWidget {
  const CroppedAsset({
    super.key,
    required this.asset,
    required this.sourceSize,
    required this.crop,
    required this.height,
    this.semanticLabel,
  });

  final String asset;
  final Size sourceSize;
  final Rect crop;
  final double height;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final scale = height / crop.height;
    final ax = 2 * crop.left / (sourceSize.width - crop.width) - 1;
    final ay = 2 * crop.top / (sourceSize.height - crop.height) - 1;
    return SizedBox(
      height: height,
      width: crop.width * scale,
      child: ClipRect(
        child: OverflowBox(
          maxWidth: sourceSize.width * scale,
          maxHeight: sourceSize.height * scale,
          alignment: Alignment(ax, ay),
          child: Image.asset(
            asset,
            width: sourceSize.width * scale,
            height: sourceSize.height * scale,
            semanticLabel: semanticLabel,
            filterQuality: FilterQuality.medium,
          ),
        ),
      ),
    );
  }
}

enum AppLogoVariant { full, horizontal, mark }

class AppLogo extends StatelessWidget {
  const AppLogo({
    super.key,
    this.variant = AppLogoVariant.horizontal,
    this.height = 32,
  });

  static const _asset = 'assets/images/logo.png';
  static const _source = Size(1536, 1024);
  static const _full = Rect.fromLTRB(270, 215, 1275, 770);
  static const _mark = Rect.fromLTRB(435, 220, 1125, 615);
  static const _wordmark = Rect.fromLTRB(270, 625, 1275, 765);

  final AppLogoVariant variant;
  final double height;

  @override
  Widget build(BuildContext context) {
    CroppedAsset crop(Rect r, double h, [String? label]) => CroppedAsset(
          asset: _asset,
          sourceSize: _source,
          crop: r,
          height: h,
          semanticLabel: label,
        );
    return switch (variant) {
      AppLogoVariant.full => crop(_full, height, 'BlueHorizon'),
      AppLogoVariant.mark => crop(_mark, height, 'BlueHorizon'),
      AppLogoVariant.horizontal => Semantics(
          label: 'BlueHorizon',
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ExcludeSemantics(child: crop(_mark, height)),
              const SizedBox(width: 6),
              ExcludeSemantics(child: crop(_wordmark, height * 0.55)),
            ],
          ),
        ),
    };
  }
}
