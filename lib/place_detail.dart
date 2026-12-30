import 'package:flutter/material.dart';
import 'catalog.dart';
import 'design.dart';
import 'place_photo.dart';
import 'place_phone.dart';
import 'tour_details.dart';

class PlaceDetail extends StatefulWidget {
  final Spot spot;
  final Widget address;
  final VoidCallback onMap;
  const PlaceDetail(
    this.spot, {
    super.key,
    required this.address,
    required this.onMap,
  });
  @override
  State<PlaceDetail> createState() => _PlaceDetailState();
}

class _PlaceDetailState extends State<PlaceDetail> {
  Spot get spot => widget.spot;
  late Future<VisitInfo> info = TourDetails.info(spot);
  int revision = 0;
  void refresh() => setState(() {
    revision++;
    info = TourDetails.info(spot);
  });
  Widget item(IconData icon, String label, String value, {Widget? content}) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 21, color: teal),
            gap(10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  txt(label, 14, teal),
                  gap(4),
                  content ??
                      txt(
                        value.isEmpty ? '정보 없음' : value,
                        15,
                        value.isEmpty ? muted : ink,
                        FontWeight.w500,
                      ),
                ],
              ),
            ),
          ],
        ),
      );
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: title('장소 상세')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
        children: [
          txt('${spot.city} · ${themes[spot.type]}', 14, teal),
          gap(5),
          txt(spot.name, 24, ink, FontWeight.bold),
          gap(4),
          widget.address,
          gap(12),
          PlacePhoto(spot, key: ValueKey(revision)),
          if (spot.tourId == null)
            txt('이전 버전에서 저장한 장소예요. 자세한 정보는 지도에서 확인해 주세요.', 14, muted)
          else
            FutureBuilder<VisitInfo>(
              future: info,
              builder: (_, snap) {
                if (snap.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: LinearProgressIndicator(),
                  );
                }
                final data = snap.data!;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (data.partial) ...[
                      txt('일부 정보를 불러오지 못했어요. 잠시 후 다시 시도해 주세요.', 14, muted),
                      TextButton(
                        onPressed: refresh,
                        child: const Text('다시 시도'),
                      ),
                    ],
                    gap(10),
                    title('장소 소개'),
                    gap(8),
                    txt(
                      data.description.isEmpty
                          ? '등록된 설명이 없어요.'
                          : data.description,
                      15,
                      ink,
                      FontWeight.w500,
                    ),
                    gap(22),
                    title('방문 정보'),
                    gap(10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      decoration: box(color: paper, border: paper, r: 18),
                      child: Column(
                        children: [
                          item(
                            Icons.schedule_rounded,
                            [1, 2, 5].contains(spot.type) ? '영업시간' : '이용시간',
                            data.hours,
                          ),
                          const Divider(height: 1, color: line),
                          item(Icons.event_busy_rounded, '휴무일', data.closed),
                          const Divider(height: 1, color: line),
                          item(
                            Icons.local_parking_rounded,
                            '주차 정보',
                            data.parking,
                          ),
                          if (data.phone.isNotEmpty) ...[
                            const Divider(height: 1, color: line),
                            item(
                              Icons.call_outlined,
                              '문의',
                              data.phone,
                              content: PlacePhone(data.phone),
                            ),
                          ],
                        ],
                      ),
                    ),
                    gap(14),
                    txt(
                      '한국관광공사 TourAPI 제공 · 운영 일정과 주차 정보는 달라질 수 있어요. 방문 전 확인해 주세요.',
                      13,
                      muted,
                      FontWeight.w500,
                    ),
                  ],
                );
              },
            ),
        ],
      ),
    ),
    bottomNavigationBar: footer(
      action('지도 보기', widget.onMap, icon: Icons.map_outlined),
    ),
  );
}
