import 'package:flutter/material.dart';

import '../models/silent_ping_models.dart';

class ProfileAvatarImage extends StatelessWidget {
  const ProfileAvatarImage(this.avatar, {super.key, this.radius = 18});

  final ProfileAvatar avatar;
  final double radius;

  @override
  Widget build(BuildContext context) {
    // Crop just inside each illustrated circle, excluding the proof sheet's frame.
    final (x, y) = switch (avatar) {
      ProfileAvatar.person => (242.0, 346.0),
      ProfileAvatar.paw => (625.0, 346.0),
      ProfileAvatar.eye => (1008.0, 347.0),
      ProfileAvatar.flower => (240.0, 736.0),
      ProfileAvatar.moon => (625.0, 736.0),
      ProfileAvatar.star => (1009.0, 736.0),
    };
    const sheetSize = 1254.0;
    const cropSize = 350.0;
    final diameter = radius * 2;
    final scale = diameter / cropSize;
    return SizedBox.square(
      dimension: diameter,
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            CircleAvatar(child: Icon(Icons.person_outline, size: radius)),
            Positioned(
              left: diameter / 2 - x * scale,
              top: diameter / 2 - y * scale,
              width: sheetSize * scale,
              height: sheetSize * scale,
              child: Image.asset(
                'assets/images/plush-avatar-illustrations.png',
                fit: BoxFit.fill,
                excludeFromSemantics: true,
                cacheWidth: 640,
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
