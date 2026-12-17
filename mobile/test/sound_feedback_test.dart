import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:iron_coach/core/services/sound_service.dart';
import 'package:iron_coach/data/repositories/local_settings_repository.dart';
import 'package:iron_coach/features/auth/presentation/auth_form_widgets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('credential clicks only follow single insertions at the cursor', () {
    TextEditingValue edit(String text, int caret) => TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: caret),
    );
    const click = CredentialClick.isSingleInsertion;
    expect(click(edit('', 0), edit('a', 1)), isTrue);
    expect(click(edit('ab', 1), edit('a@b', 2)), isTrue);
    expect(click(edit('ab', 1), edit('aبb', 2)), isTrue);
    expect(click(edit('', 0), edit('bulk', 4)), isFalse);
    expect(click(edit('ab', 2), edit('a', 1)), isFalse);
    expect(click(edit('ab', 2), edit('abc', 1)), isFalse);
    expect(click(edit('ab', 2), edit('xyz', 3)), isFalse);
    expect(click(edit('ab', 1), edit('ab', 2)), isFalse);
  });

  test('typing choice persists independently of master mute', () {
    final old = AppSettings.fromJson({'sound_effects_enabled': false});
    expect(old.typingSoundEnabled, isTrue);
    final muted = old.copyWith(typingSoundEnabled: false);
    final saved = AppSettings.fromJson(muted.toJson());
    expect(saved.soundEffectsEnabled, isFalse);
    expect(
      saved.copyWith(soundEffectsEnabled: true).typingSoundEnabled,
      isFalse,
    );
  });

  test('every cue has a distinct bundled PCM wave and safe volume', () async {
    final paths = <String>{};
    for (final cue in IronSound.values) {
      expect(paths.add(cue.assetPath), isTrue);
      expect(cue.defaultVolume, inInclusiveRange(0.01, 1.0));
      final bytes = await rootBundle.load('assets/${cue.assetPath}');
      expect(bytes.getUint32(0), 0x52494646);
      expect(bytes.getUint32(8), 0x57415645);
      expect(bytes.getUint16(20, Endian.little), 1);
      expect(bytes.getUint32(40, Endian.little), bytes.lengthInBytes - 44);
    }
  });
}
