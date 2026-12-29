import 'package:flutter/material.dart';

import '../models/silent_ping_models.dart';

class ProfileAvatarImage extends StatelessWidget {
  const ProfileAvatarImage(this.avatar, {super.key, this.radius = 18});

  final ProfileAvatar avatar;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final diameter = radius * 2;
    return SizedBox.square(
      dimension: diameter,
      child: ClipOval(
        child: Image.asset(
          'assets/images/avatars/${avatar.name}.webp',
          fit: BoxFit.cover,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) =>
              CircleAvatar(child: Icon(Icons.person_outline, size: radius)),
        ),
      ),
    );
  }
}
