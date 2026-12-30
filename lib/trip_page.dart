import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog.dart';
import 'design.dart';
import 'options.dart';
import 'planner.dart';
import 'place_photo.dart';
import 'place_detail.dart';
import 'place_phone.dart';
import 'store.dart';
import 'share_link.dart';

class TripPage extends StatefulWidget {
  final Journal journal;
  final Trip initial;
  final bool archive, active;
  const TripPage(
    this.journal,
    this.initial, {
    super.key,
    required this.archive,
    required this.active,
  });
  @override
  State<TripPage> createState() => _TripPageState();
}

class _TripPageState extends State<TripPage> {
  late Trip trip = widget.initial;
  late bool active = widget.active;
  Journal get j => widget.journal;
  bool get archive => widget.archive;
  Options get o => trip.options;
  bool get live => o.live;
  bool get shared => trip.shared;
  bool get firstStop => active && live && trip.checked == 0;
  bool get preview => !archive && !shared && (!active || firstStop);
  bool saving = false;
  bool get arrived => trip.checked == trip.stops.length;
  final scroll = ScrollController();
  @override
  void dispose() {
    arrivalGuard?.cancel();
    scroll.dispose();
    super.dispose();
  }

  Future<bool> confirm(String label, String body, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: title(label),
          content: txt(body, 15, muted),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('취소'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(yes),
            ),
          ],
        ),
      ) ??
      false;
  void start() {
    if (j.active != null) {
      toast(context, '진행 중인 여행을 먼저 마쳐 주세요.');
      return;
    }
    setState(() {
      active = true;
      j.active = trip;
    });
    j.persist();
  }

  Future<void> reroll() async {
    if (saving) return;
    final t = j.planner.draw(o, j.visited, previous: trip);
    if (t == null) {
      toast(context, '다른 코스가 없어요. 여행 조건을 바꿔 보세요.');
      return;
    }
    if (live && (firstStop || j.active == null)) {
      setState(() => saving = true);
      final ok = await j.saveFirst(t, replacing: firstStop ? trip : null);
      if (!mounted) return;
      setState(() => saving = false);
      if (!ok) {
        toast(context, '새 장소를 저장하지 못했어요. 다시 시도해 주세요.');
        return;
      }
      active = true;
    }
    setState(() => trip = t);
    scroll.jumpTo(0);
  }

  Future<void> finish() async {
    if (saving || (arrived && justArrived)) return;
    if (!arrived &&
        !await confirm(
          '여행을 마칠까요?',
          trip.checked == 0
              ? '아직 방문한 곳이 없어 기록이 남지 않아요.'
              : '도착을 확인한 장소만 여행 기록에 남아요.',
          '여행 종료',
        )) {
      return;
    }
    if (!mounted) return;
    final keep = trip.checked > 0;
    j.closeTrip();
    Navigator.pop(context, keep ? 'finish' : null);
  }

  Future<void> delete() async {
    if (!await confirm('기록을 삭제할까요?', '이 여행에서만 방문한 장소는 다시 추천받을 수 있어요.', '삭제') ||
        !mounted) {
      return;
    }
    j.history.removeWhere((t) => t.id == trip.id);
    j.persist();
    if (mounted) Navigator.pop(context);
  }

  Future<void> map(Spot s) async {
    final uri = s.tourId == null
        ? Uri.https('map.kakao.com', '/', {'q': s.query})
        : Uri.https(
            'map.kakao.com',
            '/link/map/${s.name},${s.point.lat},${s.point.lon}',
          );
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) toast(context, '지도를 열지 못했어요. 지도에서 “${s.query}”을 검색해 주세요.');
  }

  // A second tap on the same button must not check in at the newly drawn stop.
  Timer? arrivalGuard;
  bool get justArrived => arrivalGuard?.isActive ?? false;

  bool canCheckIn() {
    if (saving || arrived || shared || archive || justArrived) return false;
    if (!active && j.active != null) {
      toast(context, '진행 중인 여행을 먼저 마쳐 주세요.');
      return false;
    }
    return true;
  }

  void arriveNow() {
    if (!canCheckIn()) return;
    final stop = trip.stops[trip.checked];
    recordArrival((
      at: stop.arrival,
      cost: stop.cost,
      fare: stop.fare,
      pos: null,
    ));
  }

  Future<void> checkIn() async {
    if (!canCheckIn()) return;
    final stop = trip.stops[trip.checked];
    final result =
        await showModalBottomSheet<({int at, int cost, int fare, Point? pos})>(
          context: context,
          backgroundColor: Colors.white,
          useSafeArea: true,
          isScrollControlled: true,
          builder: (_) => Arrival(stop, trip),
        );
    if (result == null || !mounted) return;
    recordArrival(result);
  }

  void recordArrival(({int at, int cost, int fare, Point? pos}) result) {
    final stop = trip.stops[trip.checked];
    if (live) {
      arrivalGuard = Timer(
        const Duration(milliseconds: 650),
        () => arrivalGuard = null,
      );
    }
    setState(() {
      if (!active) {
        active = true;
        j.active = trip;
      }
      final delay = result.at - stop.arrival;
      stop.cost = result.cost;
      stop.fare = result.fare;
      for (final s in trip.stops.skip(trip.checked)) {
        s.arrival += delay;
      }
      trip.checked++;
      if (live) {
        final next = j.planner.next(trip, j.visited, current: result.pos);
        if (next != null) trip.stops.add(next);
      }
    });
    j.persist();
    scroll.jumpTo(0);
    if (!arrived) {
      toast(context, live ? '도착 완료! 다음 장소를 새로 뽑았어요.' : '방문 기록을 남겼어요.');
    }
  }

  void replaceNext() {
    final temp = trip.copy();
    final old = temp.stops.removeLast();
    final other = j.planner.next(temp, j.visited, skip: old.spot.id);
    if (other == null) {
      toast(context, '남은 시간과 예산에 맞는 다른 장소가 없어요.');
      return;
    }
    setState(() => trip.stops.last = other);
    j.persist();
  }

  void mission(Stop s) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, refresh) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CustomPaint(
                  size: const Size(66, 54),
                  painter: const TravelArt(true),
                ),
                gap(16),
                title('여행 복불복'),
                gap(12),
                Text(
                  missions[s.mission],
                  textAlign: TextAlign.center,
                  style: style(18),
                ),
                gap(24),
                if (!s.done)
                  Row(
                    children: [
                      Expanded(
                        child: action('다시 뽑기', () {
                          setState(
                            () => s.mission =
                                (s.mission +
                                    1 +
                                    j.planner.random.nextInt(
                                      missions.length - 1,
                                    )) %
                                missions.length,
                          );
                          j.persist();
                          refresh(() {});
                        }, light: true),
                      ),
                      gap(10),
                      Expanded(
                        child: action('미션 성공', () {
                          setState(() => s.done = true);
                          j.persist();
                          Navigator.pop(ctx);
                        }),
                      ),
                    ],
                  )
                else
                  txt('미션 완료!', 17, teal),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void showCosts() {
    Widget entry(String name, int value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(child: txt(name, 14, muted)),
          gap(12),
          txt(won(value), 15),
        ],
      ),
    );
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 500),
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title('왕복 예상 비용 · ${o.people}명'),
              gap(14),
              txt(o.fareLabel(trip.roundTripFare), 16, teal),
              gap(4),
              for (final s in trip.stops) entry(s.spot.name, s.fare),
              entry('귀가', trip.homeRide.cost),
              gap(6),
              txt(o.fareRule, 13, muted, FontWeight.w500),
              const Divider(height: 26),
              txt('장소 비용 : ${won(trip.placeTotal)}', 16, teal),
              gap(4),
              for (final s in trip.stops) entry(s.spot.name, s.placeCost),
              const Divider(height: 26),
              txt('총 ${won(trip.total)}', 20, ink, FontWeight.bold),
              gap(7),
              txt('장소별 비용은 일행 전체의 예상 지출이에요. 숙박비, 통행료, 주차비는 제외해요.', 13, muted),
              if (trip.stops.any((s) => s.estimatedSplit))
                txt('이전 기록은 당시 합계를 유지하고 교통비와 장소 비용을 추정해 나눴어요.', 13, muted),
              gap(20),
              action('확인', () => Navigator.pop(ctx)),
            ],
          ),
        ),
      ),
    );
  }

  Widget hero() {
    final sum = trip.total;
    final over = sum > o.budget || trip.finish > o.end;
    final desc = shared
        ? '공유받은 코스  ·  ${trip.stops.length}곳'
        : archive
        ? '${trip.date}  ·  ${trip.checked}곳 방문'
        : firstStop
        ? '첫 번째 목적지 · 자동 저장됨'
        : active
        ? arrived
              ? '여행을 마칠 시간이에요'
              : '${trip.checked + 1}번째 목적지'
        : live
        ? '첫 번째 목적지'
        : '오늘의 여행 코스';
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: box(color: mint, border: mint, r: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    txt(desc, 14, teal),
                    gap(5),
                    txt(
                      active && !firstStop && !arrived
                          ? trip.stops[trip.checked].spot.name
                          : '${trip.area} 여행',
                      25,
                      ink,
                      FontWeight.bold,
                    ),
                    gap(6),
                    txt(
                      '${o.startLabel} 출발  ·  ${vehicles[o.vehicle]}  ·  ${o.people}명',
                      14,
                      muted,
                    ),
                  ],
                ),
              ),
              gap(6),
              CustomPaint(
                size: const Size(64, 53),
                painter: TravelArt(live && !arrived),
              ),
            ],
          ),
          const Divider(color: Color(0xffc4e5dc), height: 30),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    txt('왕복 예상 비용', 13, muted),
                    gap(3),
                    txt(won(sum), 19, ink, FontWeight.bold),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    txt('예상 귀가', 13, muted),
                    gap(3),
                    txt(clock(trip.finish), 19, ink, FontWeight.bold),
                  ],
                ),
              ),
            ],
          ),
          gap(12),
          Material(
            color: Colors.white.withValues(alpha: .82),
            borderRadius: rounded(12),
            child: InkWell(
              onTap: showCosts,
              borderRadius: rounded(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 16,
                        runSpacing: 4,
                        children: [
                          txt(
                            o.fareLabel(trip.roundTripFare),
                            14,
                            teal,
                            FontWeight.bold,
                          ),
                          txt('장소 비용 : ${won(trip.placeTotal)}', 14),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: teal,
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!archive && !shared) ...[
            gap(11),
            txt('예산 ${won(o.budget)}  ·  ${clock(o.end)}까지 귀가', 13, teal),
          ],
          if (!shared && over) ...[
            gap(8),
            txt('입력한 예산 또는 귀가 시간을 넘겼어요.', 14, const Color(0xffb64918)),
          ],
          if (live && !arrived && !archive) ...[
            gap(8),
            txt('지금까지 뽑은 장소에서 바로 귀가하는 기준이에요.', 12.5, muted, FontWeight.w500),
          ],
        ],
      ),
    );
  }

  Future<void> detail(Spot spot) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PlaceDetail(
          spot,
          address: AddressLine(spot),
          onMap: () => map(spot),
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  Widget timeline(Stop s, int i) {
    final type = s.spot.type;
    final done = i < trip.checked,
        current = active && !firstStop && i == trip.checked;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 51,
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: txt(clock(s.arrival), 14.5, current ? teal : muted),
            ),
          ),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(13, 14, 13, 10),
              decoration: box(
                color: done ? paper : Colors.white,
                border: current ? teal : line,
                width: current ? 1.6 : 1,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => detail(s.spot),
                    borderRadius: rounded(12),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: colors[type].withValues(alpha: .12),
                            borderRadius: rounded(12),
                          ),
                          child: Icon(
                            icons[type],
                            color: colors[type],
                            size: 21,
                          ),
                        ),
                        gap(10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              txt(
                                '${s.spot.city} · ${themes[type]}',
                                12.5,
                                muted,
                              ),
                              gap(2),
                              txt(s.spot.name, 17, ink, FontWeight.bold),
                            ],
                          ),
                        ),
                        if (done)
                          const Icon(
                            Icons.check_circle_rounded,
                            color: teal,
                            size: 21,
                          ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: teal,
                          size: 21,
                        ),
                      ],
                    ),
                  ),
                  gap(12),
                  PlacePhoto(s.spot, key: ValueKey(s.spot.id)),
                  AddressLine(s.spot),
                  if (s.spot.tourId != null)
                    CardPhone(s.spot, key: ValueKey('phone/${s.spot.id}')),
                  gap(8),
                  txt(
                    '${s.spot.activity} · ${duration(s.visitMinutes)}',
                    14,
                    ink,
                    FontWeight.w500,
                  ),
                  gap(7),
                  txt(
                    '${o.legName(s.fare)} ${duration(s.ride)}  ·  구간 합계 ${won(s.cost)}',
                    14,
                    ink,
                  ),
                  gap(4),
                  Wrap(
                    spacing: 12,
                    runSpacing: 3,
                    children: [
                      txt(o.fareLabel(s.fare), 13, teal),
                      txt(
                        '${expenseNames[type]} : ${won(s.placeCost)}',
                        13,
                        muted,
                      ),
                    ],
                  ),
                  gap(9),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      mini(
                        '상세 정보',
                        Icons.info_outline_rounded,
                        () => detail(s.spot),
                      ),
                      mini('지도 보기', Icons.map_outlined, () => map(s.spot)),
                      if (current)
                        mini(
                          s.done ? '미션 완료' : '랜덤 미션',
                          Icons.casino_outlined,
                          () => mission(s),
                        ),
                      if (done && s.done) txt('미션 성공', 13, teal),
                      if (current && live)
                        mini('다른 장소', Icons.refresh_rounded, replaceNext),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget mini(String label, IconData icon, VoidCallback cb) => TextButton.icon(
    onPressed: cb,
    icon: Icon(icon, size: 17),
    label: txt(label, 13, teal),
    style: TextButton.styleFrom(
      backgroundColor: mint,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      minimumSize: const Size(0, 35),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
  );
  void toggleBookmark() {
    setState(() => j.bookmark(trip));
    toast(context, j.bookmarked(trip) ? '보관함에 저장했어요.' : '보관함에서 삭제했어요.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: firstStop ? 0 : null,
        title: title(
          shared
              ? '여행 코스'
              : archive
              ? '여행 기록'
              : active
              ? '여행 중'
              : o.mode,
        ),
        actions: [
          IconButton(
            tooltip: '코스 공유하기',
            icon: const Icon(Icons.share_outlined, color: teal),
            onPressed: () => showShareLink(context, trip: trip),
          ),
          if (preview)
            IconButton(
              tooltip: j.bookmarked(trip) ? '보관함에서 삭제' : '코스 저장',
              onPressed: toggleBookmark,
              icon: Icon(
                j.bookmarked(trip)
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_outline_rounded,
                color: teal,
              ),
            ),
          if (active && !arrived)
            TextButton(onPressed: finish, child: const Text('종료')),
          if (archive)
            IconButton(
              tooltip: '기록 삭제',
              onPressed: delete,
              icon: const Icon(Icons.delete_outline_rounded),
            ),
        ],
      ),
      body: ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(19, 8, 19, 26),
        children: [
          hero(),
          gap(18),
          if (active && !firstStop && !arrived) ...[
            timeline(trip.stops[trip.checked], trip.checked),
            if (live) nextHint(),
          ],
          if (active && arrived) ...[
            txt(
              live
                  ? '남은 시간과 예산에 맞는 다음 장소가 없어요. 귀가 경로를 확인해 주세요.'
                  : '모든 장소에 도착했어요. 여행을 기록으로 남겨 보세요.',
              16,
              teal,
            ),
            gap(18),
          ],
          Row(
            children: [
              Expanded(child: title('${clock(o.start)}  ${o.startLabel} 출발')),
              if (preview)
                TextButton(
                  onPressed: () => Navigator.pop(context, 'edit'),
                  child: const Text('조건 변경'),
                ),
            ],
          ),
          gap(13),
          for (int i = 0; i < trip.stops.length; i++)
            if (!active || firstStop || i != trip.checked)
              timeline(trip.stops[i], i)
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: txt(
                  '${clock(trip.stops[i].arrival)}  ${trip.stops[i].spot.name} 방문 예정',
                  14,
                  teal,
                ),
              ),
          if (live && preview) nextHint(),
          gap(6),
          txt('${clock(trip.finish)}  ${o.startLabel} 귀가 예정', 15),
          gap(5),
          txt(
            '${o.legName(trip.homeRide.cost)} ${duration(trip.homeRide.time)}  ·  ${o.fareLabel(trip.homeRide.cost)}',
            14,
            teal,
          ),
          gap(10),
          txt(
            '비용은 일행 전체 기준이며 숙박비, 주차비, 통행료는 제외해요. 이동 시간과 비용은 추정치예요. 영업 여부와 실제 경로를 확인해 주세요.',
            13,
            muted,
            FontWeight.w500,
          ),
        ],
      ),
      bottomNavigationBar: saving
          ? footer(const LinearProgressIndicator())
          : shared
          ? footer(
              Row(
                children: [
                  Expanded(
                    child: action(
                      Navigator.canPop(context) ? '목록' : '홈으로',
                      () {
                        if (Navigator.canPop(context)) {
                          Navigator.pop(context);
                        } else {
                          openAppHome();
                        }
                      },
                      light: true,
                      icon: Icons.home_outlined,
                    ),
                  ),
                  gap(10),
                  Expanded(
                    flex: 2,
                    child: action(
                      j.bookmarked(trip) ? '보관함에서 삭제' : '보관함에 저장',
                      toggleBookmark,
                      icon: j.bookmarked(trip)
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_outline_rounded,
                    ),
                  ),
                ],
              ),
            )
          : archive
          ? null
          : live && !arrived
          ? liveFooter()
          : footer(
              active
                  ? action(
                      arrived ? '여행 마치기' : '도착 확인',
                      arrived ? finish : checkIn,
                      icon: arrived
                          ? Icons.flag_rounded
                          : Icons.gps_fixed_rounded,
                    )
                  : Row(
                      children: [
                        Expanded(
                          flex: 4,
                          child: action(
                            '다시 뽑기',
                            reroll,
                            icon: Icons.refresh_rounded,
                            light: true,
                          ),
                        ),
                        gap(10),
                        Expanded(
                          flex: 5,
                          child: action(
                            '여행 시작',
                            start,
                            icon: Icons.near_me_rounded,
                          ),
                        ),
                      ],
                    ),
            ),
    );
  }

  Widget liveFooter() {
    final stop = trip.stops[trip.checked];
    return footer(
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              if (preview)
                TextButton.icon(
                  onPressed: reroll,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('다시 뽑기'),
                )
              else
                Expanded(
                  flex: 2,
                  child: txt(
                    '도착 ${clock(stop.arrival)} · ${won(stop.cost)}',
                    14,
                    muted,
                  ),
                ),
              TextButton(onPressed: checkIn, child: const Text('시간·비용 수정')),
            ],
          ),
          action(
            '도착 완료 · 다음 장소 뽑기',
            arriveNow,
            icon: Icons.check_circle_outline_rounded,
          ),
        ],
      ),
    );
  }

  Widget nextHint() => Container(
    margin: const EdgeInsets.only(bottom: 14),
    padding: const EdgeInsets.all(15),
    decoration: box(color: paper, border: paper),
    child: Row(
      children: [
        const Icon(Icons.auto_awesome_rounded, color: orange),
        gap(12),
        Expanded(
          child: txt(
            '도착 완료를 누르면 예정 시각과 예상 비용으로 기록하고 다음 장소를 뽑아요. 실제와 다르면 시간·비용 수정을 눌러 주세요.',
            14,
            muted,
          ),
        ),
      ],
    ),
  );
}

class Arrival extends StatefulWidget {
  final Stop stop;
  final Trip trip;
  const Arrival(this.stop, this.trip, {super.key});
  @override
  State<Arrival> createState() => _ArrivalState();
}

class _ArrivalState extends State<Arrival> {
  late int placeCost = widget.stop.placeCost;
  late int fare = widget.stop.fare;
  int get cost => placeCost + fare;
  late int at = widget.stop.arrival;
  bool busy = false;
  Point? gps;
  String? info;
  int get minimum => widget.trip.checked == 0
      ? widget.trip.options.start
      : widget.trip.stops[widget.trip.checked - 1].leave;
  Future<void> verify() async {
    setState(() => busy = true);
    final p = await locate(context);
    if (!mounted) return;
    setState(() {
      busy = false;
      if (p != null) {
        final distance = km(p, widget.stop.spot.point);
        if (distance <= 1) {
          gps = p;
          info = '목적지 반경 1km 이내예요.';
          final now = TimeOfDay.now();
          final minutes = now.hour * 60 + now.minute;
          if (minutes >= minimum) at = minutes;
        } else {
          info = '목적지까지 약 ${distance.toStringAsFixed(1)}km 남았어요.';
        }
      }
    });
  }

  void submit() {
    if (at < minimum) {
      setState(() => info = '${clock(minimum)} 이후로 입력해 주세요.');
      return;
    }
    Navigator.pop(context, (at: at, cost: cost, fare: fare, pos: gps));
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          title('${widget.stop.spot.name} 도착 확인'),
          gap(8),
          AddressLine(widget.stop.spot),
          gap(10),
          txt('도착 시간과 일행 전체의 지출을 확인해 주세요.', 14, muted),
          gap(15),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: txt('도착 시간'),
            trailing: txt('${clock(at)}  변경', 16, teal),
            onTap: () async {
              final time = await timeInput(context, at);
              if (mounted && time != null) setState(() => at = time);
            },
          ),
          if (widget.trip.options.vehicle != 2)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: txt(widget.trip.options.fareLabel(fare)),
              trailing: txt('변경', 16, teal),
              onTap: () async {
                final v = await moneyInput(
                  context,
                  widget.trip.options.fareName,
                  fare,
                );
                if (mounted && v != null) setState(() => fare = v);
              },
            ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: txt('장소 비용 : ${won(placeCost)}'),
            trailing: txt('변경', 16, teal),
            onTap: () async {
              final v = await moneyInput(context, '이번 장소 지출', placeCost);
              if (mounted && v != null) setState(() => placeCost = v);
            },
          ),
          txt('구간 합계 ${won(cost)}', 16, teal),
          gap(10),
          if (info != null) ...[txt(info!, 14, teal), gap(10)],
          if (gps == null) ...[
            action(
              busy ? '위치 확인 중' : 'GPS로 도착 확인',
              busy ? null : verify,
              icon: Icons.my_location_rounded,
              light: true,
            ),
            gap(10),
          ],
          action(
            widget.trip.options.live
                ? '도착 완료 · 다음 장소 뽑기'
                : gps != null
                ? '도착 기록하기'
                : '직접 도착 확인',
            busy ? null : submit,
          ),
        ],
      ),
    ),
  );
}

class AddressLine extends StatelessWidget {
  final Spot spot;
  const AddressLine(this.spot, {super.key});
  @override
  Widget build(BuildContext context) => Tooltip(
    message: '주소 복사',
    child: InkWell(
      borderRadius: rounded(8),
      onTap: () async {
        try {
          await Clipboard.setData(ClipboardData(text: spot.address));
          if (context.mounted) toast(context, '주소를 복사했어요.');
        } catch (_) {
          if (context.mounted) toast(context, '주소를 복사할 수 없어요.');
        }
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.location_on_outlined, color: teal, size: 17),
            gap(5),
            Expanded(child: txt(spot.address, 13.5, muted, FontWeight.w500)),
            gap(6),
            const Icon(Icons.copy_rounded, color: teal, size: 16),
          ],
        ),
      ),
    ),
  );
}
