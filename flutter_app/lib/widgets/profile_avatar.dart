import 'package:flutter/material.dart';

import '../models/silent_ping_models.dart';

class ProfileAvatarIcon extends StatelessWidget {
  const ProfileAvatarIcon(this.avatar, {super.key, this.radius = 18});

  final ProfileAvatar avatar;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
        radius: radius,
        child: Icon(switch (avatar) {
          ProfileAvatar.person => Icons.person_outline,
          ProfileAvatar.paw => Icons.pets,
          ProfileAvatar.eye => Icons.visibility_outlined,
          ProfileAvatar.flower => Icons.local_florist_outlined,
          ProfileAvatar.moon => Icons.dark_mode_outlined,
          ProfileAvatar.star => Icons.star_outline,
        }, size: radius),
      );
}
