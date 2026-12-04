import 'dart:typed_data';
import 'dart:ui';

import 'muscle_map_data.dart';

/// Canonical SVG viewBox dimensions for both Front and Back anatomical diagrams.
const double kMuscleSvgWidth = 300.0;
const double kMuscleSvgHeight = 560.0;

/// Parses a standard SVG `d` path string (`M, L, H, V, C, S, Q, Z` and relative
/// lowercase variants) into a Flutter [Path].
Path parseSvgPath(String d) {
  final path = Path();
  final tokens = RegExp(
    r'[MmLlHhVvCcSsQqZz]|[-+]?(?:\d*\.\d+|\d+\.?)(?:[eE][-+]?\d+)?',
  ).allMatches(d).map((m) => m.group(0)!).toList(growable: false);

  var i = 0;
  var cmd = '';
  var curX = 0.0;
  var curY = 0.0;
  var startX = 0.0;
  var startY = 0.0;
  var prevCtrlX = 0.0;
  var prevCtrlY = 0.0;
  var prevCmd = '';

  bool isCommand(String s) =>
      s.length == 1 && RegExp(r'[MmLlHhVvCcSsQqZz]').hasMatch(s);

  double nextNum() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    if (isCommand(tokens[i])) {
      cmd = tokens[i++];
      if (cmd == 'Z' || cmd == 'z') {
        path.close();
        curX = startX;
        curY = startY;
        prevCmd = cmd;
        continue;
      }
    } else if (cmd == 'M') {
      cmd = 'L';
    } else if (cmd == 'm') {
      cmd = 'l';
    }

    switch (cmd) {
      case 'M':
        curX = nextNum();
        curY = nextNum();
        startX = curX;
        startY = curY;
        path.moveTo(curX, curY);
      case 'm':
        curX += nextNum();
        curY += nextNum();
        startX = curX;
        startY = curY;
        path.moveTo(curX, curY);
      case 'L':
        curX = nextNum();
        curY = nextNum();
        path.lineTo(curX, curY);
      case 'l':
        curX += nextNum();
        curY += nextNum();
        path.lineTo(curX, curY);
      case 'H':
        curX = nextNum();
        path.lineTo(curX, curY);
      case 'h':
        curX += nextNum();
        path.lineTo(curX, curY);
      case 'V':
        curY = nextNum();
        path.lineTo(curX, curY);
      case 'v':
        curY += nextNum();
        path.lineTo(curX, curY);
      case 'C':
        final x1 = nextNum();
        final y1 = nextNum();
        final x2 = nextNum();
        final y2 = nextNum();
        curX = nextNum();
        curY = nextNum();
        path.cubicTo(x1, y1, x2, y2, curX, curY);
        prevCtrlX = x2;
        prevCtrlY = y2;
      case 'c':
        final x1 = curX + nextNum();
        final y1 = curY + nextNum();
        final x2 = curX + nextNum();
        final y2 = curY + nextNum();
        curX += nextNum();
        curY += nextNum();
        path.cubicTo(x1, y1, x2, y2, curX, curY);
        prevCtrlX = x2;
        prevCtrlY = y2;
      case 'S':
        final x1 = (prevCmd == 'C' || prevCmd == 'c' || prevCmd == 'S' || prevCmd == 's')
            ? 2 * curX - prevCtrlX
            : curX;
        final y1 = (prevCmd == 'C' || prevCmd == 'c' || prevCmd == 'S' || prevCmd == 's')
            ? 2 * curY - prevCtrlY
            : curY;
        final x2 = nextNum();
        final y2 = nextNum();
        curX = nextNum();
        curY = nextNum();
        path.cubicTo(x1, y1, x2, y2, curX, curY);
        prevCtrlX = x2;
        prevCtrlY = y2;
      case 's':
        final x1 = (prevCmd == 'C' || prevCmd == 'c' || prevCmd == 'S' || prevCmd == 's')
            ? 2 * curX - prevCtrlX
            : curX;
        final y1 = (prevCmd == 'C' || prevCmd == 'c' || prevCmd == 'S' || prevCmd == 's')
            ? 2 * curY - prevCtrlY
            : curY;
        final x2 = curX + nextNum();
        final y2 = curY + nextNum();
        curX += nextNum();
        curY += nextNum();
        path.cubicTo(x1, y1, x2, y2, curX, curY);
        prevCtrlX = x2;
        prevCtrlY = y2;
      case 'Q':
        final x1 = nextNum();
        final y1 = nextNum();
        curX = nextNum();
        curY = nextNum();
        path.quadraticBezierTo(x1, y1, curX, curY);
        prevCtrlX = x1;
        prevCtrlY = y1;
      case 'q':
        final x1 = curX + nextNum();
        final y1 = curY + nextNum();
        curX += nextNum();
        curY += nextNum();
        path.quadraticBezierTo(x1, y1, curX, curY);
        prevCtrlX = x1;
        prevCtrlY = y1;
      default:
        break;
    }
    prevCmd = cmd;
  }

  return path;
}

/// Mirrors [source] horizontally around `x = kMuscleSvgWidth / 2`.
Path mirrorPathX(Path source) {
  final matrix = Float64List.fromList(<double>[
    -1, 0, 0, 0,
    0, 1, 0, 0,
    0, 0, 1, 0,
    kMuscleSvgWidth, 0, 0, 1,
  ]);
  return source.transform(matrix);
}

List<Path> _symmetric(List<String> leftSvgDs) {
  final out = <Path>[];
  for (final d in leftSvgDs) {
    final left = parseSvgPath(d);
    out.add(left);
    out.add(mirrorPathX(left));
  }
  return List<Path>.unmodifiable(out);
}

/// One tappable anatomical muscle group and its SVG vector paths.
class AnatomicalMusclePaths {
  const AnatomicalMusclePaths({
    required this.group,
    required this.paths,
  });

  final BodyMuscleGroup group;
  final List<Path> paths;
}

/// Pre-parsed realistic Front & Back anatomical SVG vector paths.
abstract final class MuscleSvgAtlas {
  static final Path headPath = parseSvgPath(
    'M 150 14 '
    'C 166 14 173 26 172 42 '
    'C 171 58 162 72 150 76 '
    'C 138 72 129 58 128 42 '
    'C 127 26 134 14 150 14 Z',
  );

  static final Path bodySilhouettePath = parseSvgPath(
    'M 136 71 '
    'L 135 90 '
    'C 122 96 102 104 88 112 '
    'C 74 120 70 138 72 154 '
    'C 68 176 64 198 60 218 '
    'C 56 226 54 234 52 242 '
    'C 46 264 42 284 38 302 '
    'C 34 314 31 328 34 338 '
    'C 36 344 42 344 46 338 '
    'C 49 330 52 318 54 306 '
    'C 60 286 66 264 72 242 '
    'C 76 224 82 204 86 184 '
    'C 89 172 93 162 96 156 '
    'C 98 184 104 214 108 238 '
    'C 102 258 96 274 96 296 '
    'C 94 328 97 364 104 396 '
    'C 106 408 106 418 104 428 '
    'C 98 450 98 474 105 498 '
    'C 109 512 110 522 106 530 '
    'C 100 538 92 544 96 549 '
    'C 102 553 122 552 130 546 '
    'C 134 542 132 532 130 520 '
    'C 134 498 140 474 139 448 '
    'C 138 430 136 416 136 404 '
    'C 140 374 146 338 150 298 '
    // Mirrored right side back to neck
    'C 154 338 160 374 164 404 '
    'C 164 416 162 430 161 448 '
    'C 160 474 166 498 170 520 '
    'C 168 532 166 542 170 546 '
    'C 178 552 198 553 204 549 '
    'C 208 544 200 538 194 530 '
    'C 190 522 191 512 195 498 '
    'C 202 474 202 450 196 428 '
    'C 194 418 194 408 196 396 '
    'C 203 364 206 328 204 296 '
    'C 204 274 198 258 192 238 '
    'C 196 214 202 184 204 156 '
    'C 207 162 211 172 214 184 '
    'C 218 204 224 224 228 242 '
    'C 234 264 240 286 246 306 '
    'C 248 318 251 330 254 338 '
    'C 258 344 264 344 266 338 '
    'C 269 328 266 314 262 302 '
    'C 258 284 254 264 248 242 '
    'C 246 234 244 226 240 218 '
    'C 236 198 232 176 228 154 '
    'C 230 138 226 120 212 112 '
    'C 198 104 178 96 165 90 '
    'L 164 71 Z',
  );

  static final List<Path> frontDetailLines = <Path>[
    // Clavicles + sternum + linea alba
    parseSvgPath('M 134 106 Q 116 110 100 118'),
    parseSvgPath('M 166 106 Q 184 110 200 118'),
    parseSvgPath('M 150 116 L 150 278'),
    // Knee contours
    parseSvgPath('M 114 404 Q 122 414 130 404'),
    parseSvgPath('M 170 404 Q 178 414 186 404'),
  ];

  static final List<Path> backDetailLines = <Path>[
    // Spine groove
    parseSvgPath('M 150 94 L 150 282'),
    // Popliteal (back of knee) creases
    parseSvgPath('M 110 412 Q 122 418 134 412'),
    parseSvgPath('M 166 412 Q 178 418 190 412'),
  ];

  static final List<AnatomicalMusclePaths> frontMuscles =
      <AnatomicalMusclePaths>[
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.chest,
          paths: _symmetric(<String>[
            'M 148 122 C 134 118 112 120 100 132 C 95 140 97 154 106 162 C 118 170 138 170 148 164 C 149 150 149 134 148 122 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.shoulders,
          paths: _symmetric(<String>[
            'M 98 114 C 82 118 74 134 75 152 C 77 162 84 168 92 162 C 97 152 100 134 102 122 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.biceps,
          paths: _symmetric(<String>[
            'M 88 166 C 78 168 72 184 70 202 C 69 214 74 222 81 220 C 87 210 90 190 91 174 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.forearms,
          paths: _symmetric(<String>[
            'M 69 232 C 59 236 52 256 46 280 C 44 290 48 296 53 294 C 60 278 68 256 72 240 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.abs,
          paths: _symmetric(<String>[
            // Upper, middle, lower rectus abdominis blocks
            'M 132 174 C 138 172 145 174 148 178 L 148 197 C 143 199 135 198 131 194 Z',
            'M 131 201 C 136 200 144 201 148 204 L 148 223 C 143 225 135 224 131 220 Z',
            'M 132 227 C 137 226 144 227 148 230 L 148 252 C 142 254 136 250 133 244 Z',
            'M 135 256 C 140 255 145 257 148 260 L 148 278 C 143 279 138 274 136 266 Z',
            // External oblique
            'M 107 186 C 114 186 123 196 126 214 C 127 230 125 246 118 254 C 111 246 106 226 107 186 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.quads,
          paths: _symmetric(<String>[
            // Vastus lateralis sweep
            'M 118 288 C 103 298 99 332 103 366 C 106 384 114 396 122 394 C 122 368 122 326 126 294 Z',
            // Rectus femoris & VMO teardrop
            'M 142 292 C 131 294 126 322 125 358 C 124 382 130 398 137 396 C 143 386 146 352 146 316 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.calves,
          paths: _symmetric(<String>[
            'M 107 434 C 101 448 101 470 106 488 C 110 478 112 454 111 438 Z',
            'M 134 434 C 139 448 139 470 133 488 C 130 474 129 452 131 438 Z',
          ]),
        ),
      ];

  static final List<AnatomicalMusclePaths> backMuscles =
      <AnatomicalMusclePaths>[
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.upperBack,
          paths: <Path>[
            // Trapezius diamond
            parseSvgPath(
              'M 150 92 C 136 98 118 108 106 118 C 118 134 134 156 150 176 '
              'C 166 156 182 134 194 118 C 182 108 164 98 150 92 Z',
            ),
            // Left & Right Lats
            ..._symmetric(<String>[
              'M 106 144 C 98 156 98 182 107 208 C 116 226 132 230 144 214 C 142 190 128 164 106 144 Z',
            ]),
          ],
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.shoulders,
          paths: _symmetric(<String>[
            'M 102 116 C 84 120 75 134 76 152 C 79 162 88 164 96 156 C 102 144 104 128 102 116 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.triceps,
          paths: _symmetric(<String>[
            'M 88 164 C 78 168 71 184 68 204 C 67 216 73 224 80 220 C 87 208 90 186 90 172 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.forearms,
          paths: _symmetric(<String>[
            'M 69 232 C 59 236 52 256 46 280 C 44 290 48 296 53 294 C 60 278 68 256 72 240 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.lowerBack,
          paths: _symmetric(<String>[
            'M 147 216 C 134 218 124 230 124 248 C 124 264 134 274 147 272 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.glutes,
          paths: _symmetric(<String>[
            'M 147 276 C 126 274 106 282 101 298 C 98 314 107 332 126 334 C 139 334 146 322 147 302 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.hamstrings,
          paths: _symmetric(<String>[
            'M 138 338 C 122 336 108 344 105 364 C 103 386 108 406 120 408 C 132 408 139 388 140 362 Z',
          ]),
        ),
        AnatomicalMusclePaths(
          group: BodyMuscleGroup.calves,
          paths: _symmetric(<String>[
            'M 118 432 C 105 436 101 456 105 478 C 109 492 116 496 120 484 C 121 464 121 446 118 432 Z',
            'M 123 432 C 135 436 138 456 134 478 C 130 492 124 496 121 484 C 120 464 120 446 123 432 Z',
          ]),
        ),
      ];
}
