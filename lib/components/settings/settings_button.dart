import 'package:material_ui/material_ui.dart';
import 'package:saber/components/goodnotes/gn_style.dart';

class SettingsButton extends StatelessWidget {
  const new({
    super.key,
    required this.title,
    this.subtitle,
    required this.icon,
    required this.onPressed,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onPressed,
      child: ListTile(
        contentPadding: const .symmetric(vertical: 4, horizontal: 16),
        leading: AnimatedSwitcher(
          duration: const Duration(milliseconds: 100),
          child: GnIconTile(
            key: ValueKey(icon),
            ink: .blue,
            size: 40,
            child: Icon(icon),
          ),
        ),
        title: Text(title, style: const TextStyle(fontSize: 18)),
        subtitle: Text(subtitle ?? '', style: const TextStyle(fontSize: 13)),
      ),
    );
  }
}
