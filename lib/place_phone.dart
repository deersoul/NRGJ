import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog.dart';
import 'design.dart';
import 'tour_details.dart';

// Allow complete Korean telephone numbers only. Do not forward text,
// extension digits, dialler commands or arbitrary URI fragments to the OS.
List<String> phoneNumbers(String contact) {
  final matches = RegExp(
    r'(?:^|[^0-9+*#])((?:(?:\+82[ .-]?(?:\(0\))?|0)\(?(?:2|50\d|[1-9]\d)\)?[ .-]?\d{3,4}[ .-]?\d{4}|1[568]\d{2}[ .-]?\d{4}))(?![\d*#])',
  ).allMatches(contact);
  return {
    for (final m in matches)
      m[1]!
          .replaceFirst(RegExp(r'^\+82[ .-]?\(0\)'), '+82')
          .replaceAll(RegExp(r'[^+0-9]'), ''),
  }.toList();
}

Future<bool> dialNumber(Uri number) =>
    launchUrl(number, mode: LaunchMode.externalApplication);

class PlacePhone extends StatelessWidget {
  final String contact;
  final Future<bool> Function(Uri) dial;
  final bool compact;
  const PlacePhone(
    this.contact, {
    super.key,
    this.dial = dialNumber,
    this.compact = false,
  });

  Future<void> call(BuildContext context, List<String> numbers) async {
    final number = numbers.length == 1
        ? numbers.single
        : await showModalBottomSheet<String>(
            context: context,
            useSafeArea: true,
            builder: (ctx) => SafeArea(
              child: ListView(
                shrinkWrap: true,
                children: [
                  ListTile(title: title('전화번호 선택')),
                  for (final value in numbers)
                    ListTile(
                      leading: const Icon(Icons.call_outlined, color: teal),
                      title: Text(value),
                      onTap: () => Navigator.pop(ctx, value),
                    ),
                ],
              ),
            ),
          );
    if (number == null || !context.mounted) return;
    try {
      if (await dial(Uri(scheme: 'tel', path: number))) return;
    } catch (_) {
      // A tablet or desktop may have no app associated with tel: links.
    }
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: title('전화 앱을 열 수 없어요'),
        content: SelectableText(number),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('확인'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final numbers = phoneNumbers(contact);
    if (contact.isEmpty || (compact && numbers.isEmpty)) {
      return const SizedBox.shrink();
    }
    final label = txt(contact, compact ? 13.5 : 15, ink, FontWeight.w500);
    final button = TextButton.icon(
      onPressed: () => call(context, numbers),
      icon: const Icon(Icons.call_outlined, size: 17),
      label: const Text('전화 걸기'),
      style: TextButton.styleFrom(
        foregroundColor: teal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
      ),
    );
    return LayoutBuilder(
      builder: (_, bounds) {
        if (numbers.isEmpty) return label;
        if (bounds.maxWidth < 221 * MediaQuery.textScalerOf(context).scale(1) ||
            contact.length > 23 ||
            contact.contains('\n')) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [label, button],
          );
        }
        return Row(
          children: [
            Expanded(child: label),
            button,
          ],
        );
      },
    );
  }
}

/// The course card needs only the intro, already cached for the detail page.
class CardPhone extends StatefulWidget {
  final Spot spot;
  const CardPhone(this.spot, {super.key});
  @override
  State<CardPhone> createState() => _CardPhoneState();
}

class _CardPhoneState extends State<CardPhone> {
  late final phone = TourDetails.phone(widget.spot);
  @override
  Widget build(BuildContext context) => FutureBuilder<String>(
    future: phone,
    builder: (_, snap) => PlacePhone(snap.data ?? '', compact: true),
  );
}
