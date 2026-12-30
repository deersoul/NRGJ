import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'course_link.dart';
import 'design.dart';
import 'planner.dart';

Future<void> openAppHome() async {
  final base = Uri.base;
  final local = base.host == 'localhost' || base.host == '127.0.0.1';
  await launchUrl(
    local ? base.resolve('/') : Uri.parse(appUrl),
    webOnlyWindowName: '_self',
  );
}

Future<void> showShareLink(BuildContext context, {required Trip trip}) async {
  final String link;
  try {
    link = CourseLink.url(trip);
  } on FormatException {
    toast(context, '현재 목록에 없는 장소가 있거나 공유할 수 없는 코스예요.');
    return;
  }
  final headline = '${trip.area} 여행 · ${trip.stops.length}곳';
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      scrollable: true,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      title: title('여행 코스 공유하기'),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            txt(headline, 17, teal, FontWeight.bold),
            gap(10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: box(color: paper, border: paper, r: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final stop in trip.stops)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          txt(clock(stop.arrival), 14, teal),
                          gap(10),
                          Expanded(child: txt(stop.spot.name, 14)),
                        ],
                      ),
                    ),
                  const Divider(),
                  txt(
                    '${vehicles[trip.options.vehicle]} · ${trip.options.people}명 · ${won(trip.total)}',
                    14,
                  ),
                ],
              ),
            ),
            gap(12),
            txt(
              '링크가 있는 누구나 출발 도시, 일정, 인원과 비용을 볼 수 있어요. 정확한 출발 위치는 제외해요.',
              14,
              muted,
              FontWeight.w500,
            ),
            gap(8),
            txt('공유하기에서 카카오톡을 선택하거나 링크를 복사해 채팅방에 붙여 넣으세요.', 14, ink),
            gap(8),
            SelectableText(
              link,
              maxLines: 2,
              style: style(12, FontWeight.w500, muted),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            try {
              await Clipboard.setData(ClipboardData(text: link));
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                toast(context, '코스 링크를 복사했어요.');
              }
            } catch (_) {
              if (context.mounted) toast(context, '링크를 선택해 직접 복사해 주세요.');
            }
          },
          child: const Text('링크 복사'),
        ),
        Builder(
          builder: (target) => FilledButton.icon(
            onPressed: () async {
              final box = target.findRenderObject() as RenderBox;
              try {
                final result = await SharePlus.instance.share(
                  ShareParams(
                    uri: Uri.parse(link),
                    title: headline,
                    mailToFallbackEnabled: false,
                    sharePositionOrigin:
                        box.localToGlobal(Offset.zero) & box.size,
                  ),
                );
                if (result.status == ShareResultStatus.unavailable) {
                  throw UnsupportedError('Share unavailable');
                }
                if (ctx.mounted) Navigator.pop(ctx);
              } catch (_) {
                if (!ctx.mounted) return;
                await showDialog<void>(
                  context: ctx,
                  builder: (errorCtx) => AlertDialog(
                    content: const Text('이 기기에서는 공유 창을 열 수 없어요. 링크를 복사해 주세요.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(errorCtx),
                        child: const Text('확인'),
                      ),
                    ],
                  ),
                );
              }
            },
            icon: const Icon(Icons.share_outlined, size: 18),
            label: const Text('공유하기'),
          ),
        ),
      ],
    ),
  );
}
