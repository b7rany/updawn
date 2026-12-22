import 'package:flutter/material.dart';
import 'theme.dart';

class AppCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const AppCard({super.key, required this.child, this.padding = const EdgeInsets.all(16)});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
        ),
        child: child,
      );
}

/// kind: 0 رئيسي، 1 تمييز، 2 محايد، 3 خطر
class Btn extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final int kind;
  final double height;
  const Btn(this.label, {super.key, this.icon, this.onTap, this.kind = 0, this.height = 52});
  @override
  Widget build(BuildContext context) {
    Color bg, fg, bd;
    switch (kind) {
      case 0:
        bg = C.accent; fg = C.onAccent; bd = C.accent;
        break;
      case 1:
        bg = C.tile; fg = C.accent; bd = C.accent;
        break;
      case 3:
        bg = C.badBg; fg = C.bad; bd = C.badLine;
        break;
      default:
        bg = Colors.transparent; fg = C.text; bd = C.line2;
    }
    return Opacity(
      opacity: onTap == null ? 0.5 : 1,
      child: Material(
        color: bg,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: bd),
        ),
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: height,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[Icon(icon, color: fg, size: 20), const SizedBox(width: 8)],
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: fg, fontSize: 16, fontWeight: kind == 0 ? FontWeight.w800 : FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class IconBtn extends StatelessWidget {
  final IconData icon;
  final String tip;
  final VoidCallback? onTap;
  const IconBtn(this.icon, this.tip, this.onTap, {super.key});
  @override
  Widget build(BuildContext context) => Tooltip(
        message: tip,
        child: Material(
          color: C.card,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: const BorderSide(color: C.line2),
          ),
          child: InkWell(
            onTap: onTap,
            child: SizedBox(width: 44, height: 44, child: Icon(icon, size: 22, color: onTap == null ? C.dim : C.text)),
          ),
        ),
      );
}

class SegTabs extends StatelessWidget {
  final List<String> labels;
  final List<IconData>? icons;
  final int index;
  final ValueChanged<int> onChanged;
  const SegTabs({super.key, required this.labels, this.icons, required this.index, required this.onChanged});
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
        ),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Material(
                  color: i == index ? C.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(15),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onChanged(i),
                    child: SizedBox(
                      height: 48,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (icons != null) ...[
                            Icon(icons![i], size: 20, color: i == index ? C.onAccent : C.text),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            labels[i],
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: i == index ? FontWeight.w800 : FontWeight.w700,
                              color: i == index ? C.onAccent : C.text,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class Credit extends StatelessWidget {
  const Credit({super.key});
  @override
  Widget build(BuildContext context) => const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('تصميم وبرمجة: ابو الدرغام البحراني',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.text)),
          SizedBox(height: 3),
          Text('الإصدار V1.0.0',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: C.ok)),
        ],
      );
}

InputDecoration inputDeco(String hint, {Widget? prefix}) => InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: C.dim),
      prefixIcon: prefix,
      filled: true,
      fillColor: C.bg,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: const BorderSide(color: C.accent)),
    );

void snack(BuildContext c, String m) {
  ScaffoldMessenger.of(c).hideCurrentSnackBar();
  ScaffoldMessenger.of(c).showSnackBar(SnackBar(content: Text(m)));
}

Future<String?> askText(BuildContext c, String title, {String initial = '', String? hint, bool obscure = false}) {
  final ctrl = TextEditingController(text: initial);
  return showDialog<String>(
    context: c,
    builder: (_) => AlertDialog(
      backgroundColor: C.card,
      title: Text(title),
      content: TextField(
        controller: ctrl,
        autofocus: true,
        obscureText: obscure,
        textDirection: TextDirection.ltr,
        decoration: inputDeco(hint ?? ''),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('إلغاء')),
        TextButton(
          onPressed: () => Navigator.pop(c, ctrl.text),
          child: const Text('موافق', style: TextStyle(color: C.accent)),
        ),
      ],
    ),
  );
}

Future<bool> confirm(BuildContext c, String title, String body) async {
  final r = await showDialog<bool>(
    context: c,
    builder: (_) => AlertDialog(
      backgroundColor: C.card,
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('إلغاء')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('تأكيد', style: TextStyle(color: C.bad))),
      ],
    ),
  );
  return r ?? false;
}

class SheetRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;
  const SheetRow(this.icon, this.label, this.onTap, {super.key, this.color = C.text});
  @override
  Widget build(BuildContext context) => ListTile(
        minTileHeight: 56,
        leading: Icon(icon, color: color, size: 24),
        title: Text(label, style: TextStyle(color: color, fontSize: 17)),
        onTap: () {
          Navigator.pop(context);
          onTap();
        },
      );
}

Future<void> showSheet(BuildContext c, String title, List<Widget> rows) => showModalBottomSheet(
      context: c,
      backgroundColor: C.card,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(child: Container(margin: const EdgeInsets.only(top: 12), width: 40, height: 4, decoration: BoxDecoration(color: C.line2, borderRadius: BorderRadius.circular(2)))),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
              child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            ),
            ...rows,
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

String ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'الآن';
  if (d.inMinutes < 60) return 'قبل ${d.inMinutes} دقيقة';
  if (d.inHours < 24) return 'قبل ${d.inHours} ساعة';
  return 'قبل ${d.inDays} يوم';
}

String fmtSize(int b) {
  if (b < 1024) return '$b بايت';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} ك.ب';
  return '${(b / 1024 / 1024).toStringAsFixed(1)} م.ب';
}
