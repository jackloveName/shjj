import 'package:flutter/material.dart';

import '../theme.dart';
import 'common.dart';

class LedgerPhotoStrip extends StatelessWidget {
  const LedgerPhotoStrip({
    super.key,
    required this.paths,
    this.height = 112,
    this.tileWidth = 112,
  });

  final List<String> paths;
  final double height;
  final double tileWidth;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: paths.length,
        separatorBuilder: (context, index) => const SizedBox(width: 9),
        itemBuilder: (context, index) =>
            _LedgerPhotoTile(path: paths[index], width: tileWidth, radius: 14),
      ),
    );
  }
}

class LedgerPhotoGrid extends StatelessWidget {
  const LedgerPhotoGrid({super.key, required this.paths});

  final List<String> paths;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
      ),
      itemCount: paths.length,
      itemBuilder: (context, index) =>
          _LedgerPhotoTile(path: paths[index], radius: 14),
    );
  }
}

class _LedgerPhotoTile extends StatelessWidget {
  const _LedgerPhotoTile({
    required this.path,
    required this.radius,
    this.width,
  });

  final String path;
  final double radius;
  final double? width;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => showLedgerPhotoViewer(context, path),
      borderRadius: BorderRadius.circular(radius),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(
          width: width,
          child: Image(
            image: ledgerImageProvider(path),
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(
              color: context.card2,
              alignment: Alignment.center,
              child: Icon(
                Icons.broken_image_outlined,
                size: 24,
                color: context.ink4,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> showLedgerPhotoViewer(BuildContext context, String path) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .9),
    builder: (dialogContext) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.all(18),
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: .8,
              maxScale: 4,
              child: Image(
                image: ledgerImageProvider(path),
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => Container(
                  color: context.card,
                  alignment: Alignment.center,
                  child: Text(
                    '图片无法读取',
                    style: AppTextStyles.sans(color: context.ink3),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: IconButton.filled(
              onPressed: () => Navigator.pop(dialogContext),
              icon: const Icon(Icons.close_rounded),
            ),
          ),
        ],
      ),
    ),
  );
}
