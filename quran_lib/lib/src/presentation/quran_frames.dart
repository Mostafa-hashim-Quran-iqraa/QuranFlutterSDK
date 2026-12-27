import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';

const _frames = 'packages/quran_lib/assets/frames';

/// The frame around the name of a surah.
enum QuranSuraFrame {
  none(null),

  /// All of the image takes the chosen colour.
  classic('packages/quran_lib/assets/images/surah_title.png', isSilhouette: true),
  madinahLarge('$_frames/sura_frame_madinah_large.webp'),
  madinahFine('$_frames/sura_frame_madinah_fine.webp'),
  madinah1414('$_frames/sura_frame_madinah_1414.webp'),
  hafs('$_frames/sura_frame_hafs.webp'),
  warsh('$_frames/sura_frame_warsh.webp'),
  qalun('$_frames/sura_frame_qalun.webp'),
  duri('$_frames/sura_frame_duri.webp'),
  susi('$_frames/sura_frame_susi.webp'),
  shubah('$_frames/sura_frame_shubah.webp'),

  /// From quran_android, which is under the GPL 3.
  quranAndroid('$_frames/sura_frame_quran_android.webp');

  const QuranSuraFrame(this.image, {this.isSilhouette = false});

  /// The asset of the frame, for [Image.asset]; null for [none].
  final String? image;

  /// All of the image takes the chosen colour. Of the other frames, the darker
  /// a part is, the more of the colour it takes.
  final bool isSilhouette;
}

/// The border around the text of a page: its top left [corner], and one
/// repeat of its left [side].
enum QuranPageBorder {
  none(null, null),
  madinahLarge('$_frames/page_border_madinah_large_corner.webp',
      '$_frames/page_border_madinah_large_side.webp'),
  madinahFine('$_frames/page_border_madinah_fine_corner.webp',
      '$_frames/page_border_madinah_fine_side.webp'),
  madinah1414('$_frames/page_border_madinah_1414_corner.webp',
      '$_frames/page_border_madinah_1414_side.webp'),
  hafs('$_frames/page_border_hafs_corner.webp', '$_frames/page_border_hafs_side.webp'),
  warsh('$_frames/page_border_warsh_corner.webp', '$_frames/page_border_warsh_side.webp'),
  qalun('$_frames/page_border_qalun_corner.webp', '$_frames/page_border_qalun_side.webp'),
  duri('$_frames/page_border_duri_corner.webp', '$_frames/page_border_duri_side.webp'),
  susi('$_frames/page_border_susi_corner.webp', '$_frames/page_border_susi_side.webp'),
  shubah('$_frames/page_border_shubah_corner.webp', '$_frames/page_border_shubah_side.webp');

  const QuranPageBorder(this.corner, this.side);

  final String? corner;
  final String? side;
}

/// Draws an ornament in one [color]: what is dark in it is full, and what is
/// white is left out. Null, to keep its own colours, when [color] is null.
ColorFilter? quranOrnamentFilter(Color? color) {
  if (color == null) return null;
  const gain = 1.3;
  int channel(double c) => (c * 255).round();
  return ColorFilter.matrix([
    0, 0, 0, 0, channel(color.r).toDouble(),
    0, 0, 0, 0, channel(color.g).toDouble(),
    0, 0, 0, 0, channel(color.b).toDouble(),
    -0.299 * gain, -0.587 * gain, -0.114 * gain, gain, 0,
  ]);
}

/// The decoded images of the frames, kept for the whole run: there are few of
/// them, and each page draws them again.
abstract final class QuranFrameImages {
  static final _images = <String, Future<ui.Image>>{};

  static Future<ui.Image> load(String asset) => _images[asset] ??= () async {
        try {
          final data = await rootBundle.load(asset);
          final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
          final frame = await codec.getNextFrame();
          codec.dispose();
          return frame.image;
        } on Object {
          // Try again next time.
          _images.remove(asset);
          rethrow;
        }
      }();
}
