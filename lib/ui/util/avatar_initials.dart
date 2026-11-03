import 'package:fluent_ui/fluent_ui.dart';

import 'relative_time.dart';

class AvatarInitials extends StatelessWidget {
  const AvatarInitials(this.name, {super.key, this.radius = 8});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: radius * 2,
      height: radius * 2,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: Color(0xFF5B9BD5),
        shape: BoxShape.circle,
      ),
      child: Text(
        initials(name),
        style: TextStyle(
          fontSize: radius * 0.9,
          color: const Color(0xFFFFFFFF),
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
