import 'dart:async';
import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:iron_coach/features/workouts/presentation/workout_widgets.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'exercise images reuse the disk cache at different decode sizes',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'exercise_images_',
      );
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        (_) async => directory.path,
      );
      final cache = CachedNetworkImageProvider.defaultCacheManager;
      addTearDown(() async {
        await cache.dispose();
        binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
        await directory.delete(recursive: true);
      });

      const url = 'https://images.example.test/exercise.png';
      await cache.putFile(
        url,
        img.encodePng(img.Image(width: 120, height: 240)),
        fileExtension: 'png',
      );

      final provider = exerciseImageProvider(url);
      for (final (width, height) in <(int?, int)>[(60, 60), (null, 196)]) {
        final image = ResizeImage.resizeIfNeeded(width, height, provider);
        final decodedHeight = Completer<int>();
        final stream = image.resolve(ImageConfiguration.empty);
        final listener = ImageStreamListener((frame, _) {
          decodedHeight.complete(frame.image.height);
          frame.dispose();
        }, onError: decodedHeight.completeError);
        stream.addListener(listener);
        try {
          expect(await decodedHeight.future, height);
        } finally {
          stream.removeListener(listener);
          await image.evict();
        }
      }
    },
  );
}
