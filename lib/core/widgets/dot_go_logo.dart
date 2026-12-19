import 'package:flutter/material.dart';

/// Text logo used until the real brand asset is added to assets/.
class DotGoLogo extends StatelessWidget {
  const DotGoLogo({super.key, this.color = Colors.white, this.size = 52});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: 'Dot', style: TextStyle(fontWeight: FontWeight.w900)),
        TextSpan(text: 'Go', style: TextStyle(fontStyle: FontStyle.italic, fontWeight: FontWeight.w400)),
      ]),
      style: TextStyle(color: color, fontSize: size, letterSpacing: -1),
    );
  }
}
