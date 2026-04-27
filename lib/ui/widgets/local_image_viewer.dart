import 'dart:io';

import 'package:flutter/material.dart';
import 'package:mind_flow/theme/app_theme.dart';

Future<void> showLocalImageViewer(
  BuildContext context, {
  required String imagePath,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.84),
    builder: (context) => LocalImageViewer(imagePath: imagePath),
  );
}

class LocalImageViewer extends StatelessWidget {
  const LocalImageViewer({
    super.key,
    required this.imagePath,
  });

  final String imagePath;

  @override
  Widget build(BuildContext context) {
    final imageFile = File(imagePath);
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        children: [
          Positioned.fill(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4,
              child: Center(
                child: imageFile.existsSync()
                    ? Image.file(
                        imageFile,
                        fit: BoxFit.contain,
                        errorBuilder: (context, error, stackTrace) {
                          return const _ImageUnavailableMessage();
                        },
                      )
                    : const _ImageUnavailableMessage(),
              ),
            ),
          ),
          Positioned(
            top: 16,
            right: 16,
            child: SafeArea(
              child: IconButton.filledTonal(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageUnavailableMessage extends StatelessWidget {
  const _ImageUnavailableMessage();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.broken_image_outlined,
          color: AppTheme.mutedTextColor(
            context,
            opacity: 0.92,
          ),
          size: 42,
        ),
        const SizedBox(height: 12),
        Text(
          'Photo unavailable',
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(color: Colors.white),
        ),
      ],
    );
  }
}
