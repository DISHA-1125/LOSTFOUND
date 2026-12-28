import 'dart:typed_data';

import 'package:printing/printing.dart';

Future<void> exportStickerPdf(Uint8List bytes) async {
  await Printing.sharePdf(bytes: bytes, filename: 'plush-stickers.pdf');
}
