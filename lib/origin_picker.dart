import 'package:flutter/material.dart';
import 'catalog.dart';
import 'design.dart';
import 'planner.dart';

class RegionChips extends StatelessWidget {
  final String region;
  final ValueChanged<String> select;
  const RegionChips(this.region, this.select, {super.key});
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final columns =
          (c.maxWidth / (52 * MediaQuery.textScalerOf(context).scale(1)))
              .floor()
              .clamp(3, 6);
      return Wrap(
        spacing: 6,
        runSpacing: 8,
        children: [
          for (final r in regions)
            SizedBox(
              width: (c.maxWidth - 6 * (columns - 1) - .1) / columns,
              child: Semantics(
                button: true,
                selected: r == region,
                child: InkWell(
                  onTap: () => select(r),
                  borderRadius: rounded(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: box(
                      color: r == region ? teal : Colors.white,
                      border: r == region ? teal : line,
                      r: 12,
                    ),
                    child: Center(
                      child: txt(r, 15, r == region ? Colors.white : ink),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class OriginPicker extends StatefulWidget {
  final Options initial;
  const OriginPicker(this.initial, {super.key});
  @override
  State<OriginPicker> createState() => _OriginPickerState();
}

class _OriginPickerState extends State<OriginPicker> {
  final search = TextEditingController();
  final scroll = ScrollController();
  String query = '';
  late String region = cityRegions[widget.initial.city] ?? '경기';
  @override
  void dispose() {
    scroll.dispose();
    search.dispose();
    super.dispose();
  }

  void changeQuery(String text) {
    setState(() => query = compactSearch(text));
    if (scroll.hasClients) scroll.jumpTo(0);
  }

  void choose(String city, {Point? point, String? label, String? spotId}) {
    final result = widget.initial.copy()
      ..setDeparture(city, point: point, label: label, spotId: spotId);
    Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final areas = departures.where((a) {
      if (query.isEmpty) return a.region == region;
      return compactSearch('${a.region} ${a.district}').contains(query) ||
          compactSearch(a.district).contains(query);
    }).toList();
    // Offer city-wide choices as well as their individual districts.
    final whole = cities.keys.where((city) {
      final r = cityRegions[city] ?? '';
      if (query.isEmpty
          ? r != region
          : !compactSearch('$r$city').contains(query)) {
        return false;
      }
      return !departures.any(
        (a) =>
            a.city == city &&
            !a.district.contains(' ') &&
            (a.district == '${city.split(" ").last}시' ||
                a.district == '${city.split(" ").last}군' ||
                city == '세종'),
      );
    }).toList()..sort();
    final places = query.isEmpty
        ? <Spot>[]
        : searchSpots(query).take(80).toList();
    final empty = areas.isEmpty && whole.isEmpty;
    final current = widget.initial.startLabel;
    Widget areaRow(
      String label,
      String prefix,
      VoidCallback select, {
      bool active = false,
    }) => ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: box(color: mint, border: mint, r: 13),
        child: const Icon(Icons.place_outlined, size: 20, color: teal),
      ),
      title: txt(label, 16, active ? teal : ink),
      subtitle: txt(prefix, 13, muted, FontWeight.w500),
      trailing: Icon(
        active ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
        color: active ? teal : muted,
      ),
      onTap: select,
    );
    return Scaffold(
      appBar: AppBar(title: title('출발지 선택')),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: TextField(
                controller: search,
                onChanged: changeQuery,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  filled: true,
                  fillColor: paper,
                  hintText: '시·군·구, 읍·면·동 또는 장소 검색',
                  hintStyle: style(15, FontWeight.w500, muted),
                  prefixIcon: const Icon(Icons.search_rounded, color: teal),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                          tooltip: '검색어 지우기',
                          icon: const Icon(Icons.cancel_rounded),
                          onPressed: () {
                            search.clear();
                            changeQuery('');
                          },
                        ),
                  border: OutlineInputBorder(
                    borderRadius: rounded(16),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: ListView(
                controller: scroll,
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: [
                  if (query.isEmpty) ...[
                    Row(
                      children: [
                        txt('시·도', 17, ink, FontWeight.bold),
                        const Spacer(),
                        txt('전국 ${departures.length}개 지역', 13, muted),
                      ],
                    ),
                    gap(12),
                    RegionChips(region, (r) => setState(() => region = r)),
                    gap(24),
                  ],
                  if (!empty) ...[
                    txt(
                      query.isEmpty ? '$region 출발지' : '지역 검색 결과',
                      18,
                      ink,
                      FontWeight.bold,
                    ),
                    gap(4),
                    txt('지역을 선택하면 대표 지점에서 출발해요.', 13, muted, FontWeight.w500),
                    gap(8),
                    for (final city in whole)
                      areaRow(
                        city,
                        '${cityRegions[city]} · 대표 지점',
                        () => choose(city),
                        active: current == city,
                      ),
                    for (final a in areas)
                      areaRow(
                        a.district,
                        '${a.region} · 대표 지점',
                        () => choose(
                          a.city,
                          point: a.point,
                          label: '${a.region} ${a.district}',
                        ),
                        active: current == '${a.region} ${a.district}',
                      ),
                  ],
                  if (places.isNotEmpty) ...[
                    gap(16),
                    txt('장소에서 출발', 18, ink, FontWeight.bold),
                    gap(5),
                    txt('선택한 장소의 좌표로 이동 시간을 계산해요.', 13, muted, FontWeight.w500),
                    gap(10),
                    for (final s in places)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(icons[s.type], color: colors[s.type]),
                        title: txt(s.name),
                        subtitle: txt(s.address, 13, muted, FontWeight.w500),
                        trailing: const Icon(
                          Icons.chevron_right_rounded,
                          color: muted,
                        ),
                        onTap: () => choose(
                          s.city,
                          point: s.point,
                          label: s.name,
                          spotId: s.id,
                        ),
                      ),
                    if (places.length == 80)
                      txt('최대 80곳을 표시해요. 장소명이나 도로명을 더 입력해 보세요.', 13, muted),
                  ],
                  if (empty && places.isEmpty) ...[
                    gap(34),
                    const Center(
                      child: Icon(
                        Icons.search_off_rounded,
                        size: 44,
                        color: muted,
                      ),
                    ),
                    gap(12),
                    Center(child: title('검색 결과가 없어요')),
                    gap(10),
                    txt('시·군·구 이름으로 검색하거나 여행 조건에서 현재 위치를 사용해 보세요.', 15, muted),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
