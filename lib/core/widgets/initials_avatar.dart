import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Red-ringed initials avatar, as on the Trip Details and Driver Profile mockups.
class InitialsAvatar extends StatelessWidget {
  const InitialsAvatar({super.key, required this.initials, this.size = 44});

  final String initials;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.redSoft,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.red, width: size > 60 ? 0 : 1.5),
      ),
      child: Text(
        initials.isEmpty ? '?' : initials,
        style: TextStyle(
          color: AppColors.red,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.36,
        ),
      ),
    );
  }
}
