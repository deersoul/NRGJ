import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'catalog.dart';
import 'city_lookup.dart';
import 'design.dart';
import 'planner.dart';
import 'origin_picker.dart';

Future<Point?> _readPosition() async {
  try {
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw StateError('denied');
    }
    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 12),
      ),
    );
    return (lat: p.latitude, lon: p.longitude);
  } catch (_) {
    return null;
  }
}

Future<String?> detectDepartureCity() async {
  final p = await _readPosition();
  return p == null ? null : cityAt(p);
}

Future<Point?> locate(BuildContext context) async {
  final p = await _readPosition();
  if (p == null && context.mounted) {
    toast(context, '위치를 확인할 수 없어요. 위치 권한을 확인하거나 직접 선택해 주세요.');
  }
  return p;
}

Future<int?> timeInput(BuildContext context, int minute) async {
  final result = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    initialEntryMode: TimePickerEntryMode.input,
  );
  return result == null ? null : result.hour * 60 + result.minute;
}

Future<int?> moneyInput(
  BuildContext context,
  String label,
  int initial, {
  int minimum = 0,
}) async {
  final key = GlobalKey<FormState>();
  int amount = initial;
  return showDialog<int>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      title: title(label),
      content: Form(
        key: key,
        child: TextFormField(
          autofocus: true,
          initialValue: '$initial',
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(8),
          ],
          decoration: const InputDecoration(suffixText: '원'),
          onChanged: (v) => amount = int.tryParse(v) ?? -1,
          validator: (_) =>
              amount < minimum ? '${won(minimum)} 이상 입력해 주세요' : null,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('취소'),
        ),
        TextButton(
          onPressed: () {
            if (key.currentState!.validate()) Navigator.pop(ctx, amount);
          },
          child: const Text('확인'),
        ),
      ],
    ),
  );
}

class EditOptions extends StatefulWidget {
  final Options initial;
  const EditOptions(this.initial, {super.key});
  @override
  State<EditOptions> createState() => _EditOptionsState();
}

class _EditOptionsState extends State<EditOptions> {
  late final o = widget.initial.copy();
  bool loading = false;
  Future<void> chooseCity() async {
    final result = await Navigator.push<Options>(
      context,
      MaterialPageRoute(builder: (_) => OriginPicker(o)),
    );
    if (result != null && mounted) {
      setState(
        () => o.setDeparture(
          result.city,
          point: result.departurePoint,
          label: result.departureName,
          spotId: result.departureId,
        ),
      );
    }
  }

  Future<void> gps() async {
    setState(() => loading = true);
    final pos = await locate(context);
    final city = pos == null ? null : await cityAt(pos).catchError((_) => null);
    if (!mounted) return;
    setState(() => loading = false);
    if (pos != null) {
      if (city == null || !cities.containsKey(city)) {
        toast(context, '주변에 지원 도시가 없어요. 직접 선택해 주세요.');
        return;
      }
      setState(() => o.setDeparture(city, point: pos, label: 'GPS 위치'));
      toast(context, '확인한 GPS 위치를 출발지로 설정했어요.');
    }
  }

  Widget section(String s) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 10),
    child: txt(s, 17, ink, FontWeight.bold),
  );
  Widget choices(List<String> values, int index, void Function(int) change) =>
      Wrap(
        spacing: 7,
        runSpacing: 6,
        children: [
          for (var i = 0; i < values.length; i++)
            ChoiceChip(
              showCheckmark: false,
              label: txt(values[i], 14, i == index ? teal : ink),
              selected: index == i,
              onSelected: (_) => setState(() => change(i)),
            ),
        ],
      );
  Widget field(String label, VoidCallback onTap, {IconData? icon}) => InkWell(
    onTap: onTap,
    borderRadius: rounded(14),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
      decoration: box(r: 14),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, color: teal, size: 20), gap(6)],
          Expanded(child: txt(label, 16)),
          const Icon(Icons.expand_more_rounded, color: muted, size: 20),
        ],
      ),
    ),
  );
  Future<void> pickTime(bool start) async {
    final time = await timeInput(context, start ? o.start : o.end);
    if (time != null && mounted) {
      setState(() {
        if (start) {
          o.start = time;
        } else {
          o.end = time;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const limits = [30, 60, 90, 120, 180, 240, 300, 360];
    return Scaffold(
      appBar: AppBar(title: title('여행 조건')),
      bottomNavigationBar: footer(
        action('조건 적용하기', () {
          if (o.end <= o.start) {
            toast(context, '귀가 시간을 출발 시간보다 늦게 설정해 주세요.');
            return;
          }
          Navigator.pop(context, o);
        }),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
        children: [
          section('출발지'),
          Row(
            children: [
              Expanded(
                child: field(
                  o.startLabel,
                  loading ? () {} : chooseCity,
                  icon: Icons.place_outlined,
                ),
              ),
              gap(10),
              TextButton.icon(
                onPressed: loading ? null : gps,
                icon: const Icon(Icons.gps_fixed_rounded, size: 18),
                label: Text(loading ? '확인 중' : '현재 위치'),
              ),
            ],
          ),
          if (o.departureName == 'GPS 위치')
            txt('확인한 시점의 좌표가 이 기기에 저장돼요. 이동 후 다시 눌러 갱신하세요.', 13, muted),
          section('희망 목적지 · 선택'),
          field(o.destination, () async {
            final choice = await Navigator.push<Options>(
              context,
              MaterialPageRoute(builder: (_) => DestinationPicker(o)),
            );
            if (choice != null && mounted) {
              setState(() {
                o.target = choice.target;
                o.radius = choice.radius;
              });
            }
          }, icon: Icons.flag_outlined),
          section('이동 수단'),
          vehiclePicker(o, (i) => setState(() => o.vehicle = i)),
          section('최대 이동 시간 · 편도'),
          choices(
            limits.map(duration).toList(),
            limits.indexOf(o.limit),
            (i) => o.limit = limits[i],
          ),
          section('출발과 귀가 · 당일'),
          Row(
            children: [
              Expanded(
                child: field(
                  clock(o.start),
                  () => pickTime(true),
                  icon: Icons.schedule,
                ),
              ),
              gap(10),
              txt('~'),
              gap(10),
              Expanded(
                child: field(
                  clock(o.end),
                  () => pickTime(false),
                  icon: Icons.schedule,
                ),
              ),
            ],
          ),
          gap(16),
          Row(
            children: [
              txt('여행 인원', 17, ink, FontWeight.bold),
              const Spacer(),
              IconButton.filledTonal(
                onPressed: o.people <= 1
                    ? null
                    : () => setState(() => o.people--),
                icon: const Icon(Icons.remove),
              ),
              SizedBox(
                width: 60,
                child: Center(child: txt('${o.people}명', 17)),
              ),
              IconButton.filledTonal(
                onPressed: o.people >= 12
                    ? null
                    : () => setState(() => o.people++),
                icon: const Icon(Icons.add),
              ),
            ],
          ),
          section('전체 예산 · 숙박비 제외'),
          field(won(o.budget), () async {
            final b = await moneyInput(
              context,
              '일행 전체 예산',
              o.budget,
              minimum: 1000,
            );
            if (b != null) setState(() => o.budget = b);
          }, icon: Icons.wallet_outlined),
          gap(7),
          txt(
            '왕복 ${o.fareName}, 일행의 식사·카페·관람·쇼핑 비용을 포함해요. 통행료와 주차비는 제외해요.',
            13,
            muted,
            FontWeight.w500,
          ),
          section('선호하는 여행'),
          Wrap(
            spacing: 8,
            runSpacing: 10,
            children: [
              for (int i = 0; i < themes.length; i++)
                chip(
                  i,
                  o.likes.contains(i),
                  () => setState(() => toggle(o, i)),
                ),
            ],
          ),
          gap(18),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: txt('방문했던 장소 제외', 16),
            subtitle: txt('여행 기록과 진행 중인 여행의 방문지 기준', 13, muted),
            value: o.exclude,
            onChanged: (v) => setState(() => o.exclude = v),
          ),
        ],
      ),
    );
  }
}

void toggle(Options o, int i) {
  if (!o.likes.add(i)) o.likes.remove(i);
}

class DestinationPicker extends StatefulWidget {
  final Options initial;
  const DestinationPicker(this.initial, {super.key});
  @override
  State<DestinationPicker> createState() => _DestinationPickerState();
}

class _DestinationPickerState extends State<DestinationPicker> {
  late final o = widget.initial.copy();
  final search = TextEditingController();
  String query = '';
  late String region =
      cityRegions[spots[widget.initial.target]?.city ??
          widget.initial.target] ??
      cityRegions[widget.initial.city] ??
      '경기';
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  void select(String? key) {
    FocusScope.of(context).unfocus();
    search.clear();
    setState(() {
      o.target = key;
      region = cityRegions[spots[key]?.city ?? key] ?? region;
      o.radius = spots.containsKey(key) ? 5 : 0;
      query = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final area = cities.keys
        .where(
          (s) => query.isEmpty
              ? cityRegions[s] == region
              : compactSearch(s).contains(query) ||
                    departures.any(
                      (a) =>
                          a.city == s &&
                          compactSearch(
                            '${a.region}${a.district}',
                          ).contains(query),
                    ),
        )
        .toList();
    final matches =
        (query.isEmpty
                ? spots.values.where((s) => cityRegions[s.city] == region)
                : searchSpots(query))
            .take(100)
            .toList();
    final isCity = cities.containsKey(o.target);
    final choices = [if (isCity) 0, 3, 5, 10, 20, 30];
    return Scaffold(
      appBar: AppBar(
        title: title('희망 목적지'),
        actions: [
          TextButton(onPressed: () => select(null), child: const Text('초기화')),
        ],
      ),
      bottomNavigationBar: footer(
        action('목적지 적용', () => Navigator.pop(context, o)),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: TextField(
              controller: search,
              onChanged: (v) => setState(() => query = compactSearch(v)),
              decoration: InputDecoration(
                hintText: '도시·상호·주소 검색',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: paper,
                border: OutlineInputBorder(
                  borderSide: BorderSide.none,
                  borderRadius: rounded(16),
                ),
              ),
            ),
          ),
          if (query.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(15),
                decoration: box(color: mint, border: mint),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.flag_rounded, color: teal, size: 20),
                        gap(6),
                        Expanded(
                          child: txt(o.destination, 17, teal, FontWeight.bold),
                        ),
                      ],
                    ),
                    gap(7),
                    if (o.target == null)
                      txt('지역이나 장소를 고르지 않으면 여행 조건에 맞춰 랜덤으로 뽑아요.', 14, muted)
                    else ...[
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final r in choices)
                            ChoiceChip(
                              label: txt(
                                r == 0 ? '지역 내' : '${r}km',
                                13,
                                o.radius == r ? Colors.white : ink,
                              ),
                              selectedColor: teal,
                              showCheckmark: false,
                              selected: o.radius == r,
                              onSelected: (_) => setState(() => o.radius = r),
                            ),
                        ],
                      ),
                      gap(6),
                      txt(
                        '등록된 장소 ${spots.values.where(o.allows).length}곳 중 시간과 예산에 맞춰 추천해요.',
                        13,
                        muted,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                if (query.isEmpty) ...[
                  RegionChips(region, (r) => setState(() => region = r)),
                  gap(16),
                ],
                if (area.isNotEmpty) ...[
                  title('시·군 및 광역시'),
                  gap(9),
                  Wrap(
                    spacing: 7,
                    runSpacing: 4,
                    children: [
                      for (final city in area)
                        ChoiceChip(
                          label: txt(city, 14, o.target == city ? teal : ink),
                          selected: o.target == city,
                          showCheckmark: false,
                          onSelected: (_) => select(city),
                        ),
                    ],
                  ),
                  gap(18),
                ],
                if (matches.isNotEmpty) ...[title('장소 주변'), gap(8)],
                if (area.isEmpty && matches.isEmpty)
                  txt('검색 결과가 없어요. 등록된 지역이나 관광지를 검색해 보세요.', 15, muted),
                for (final s in matches)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    onTap: () => select(s.id),
                    leading: Icon(icons[s.type], color: colors[s.type]),
                    title: txt(s.name),
                    subtitle: txt(s.address, 13, muted),
                    trailing: Icon(
                      o.target == s.id
                          ? Icons.check_circle
                          : Icons.chevron_right,
                      color: o.target == s.id ? teal : muted,
                    ),
                  ),
                if (matches.length == 100)
                  txt('상위 100곳을 표시해요. 검색어를 더 입력해 보세요.', 13, muted),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
