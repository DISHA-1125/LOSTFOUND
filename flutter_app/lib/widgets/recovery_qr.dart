import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

class RecoveryQr extends StatelessWidget {
  const RecoveryQr({super.key, required this.data, required this.size});

  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    return QrImageView(
      data: data,
      size: size,
      padding: EdgeInsets.all(size * 0.14),
      backgroundColor: Colors.white,
      errorCorrectionLevel: QrErrorCorrectLevel.M,
    );
  }
}
