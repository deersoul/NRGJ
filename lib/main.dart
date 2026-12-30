import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'course_link.dart';
import 'share_link.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'catalog.dart';
import 'design.dart';
import 'options.dart';
import 'planner.dart';
import 'store.dart';
import 'trip_page.dart';
import 'tour_details.dart';
import 'android_launch.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['Jua', 'Pretendard']) {
      final license = await rootBundle.loadString('assets/fonts/OFL-$font.txt');
      yield LicenseEntryWithLineBreaks([font], license);
    }
  });
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    runApp(TravelApp.android());
    return;
  }
  runApp(TravelApp(await _loadJournal(), launchUri: kIsWeb ? Uri.base : null));
}

Future<Journal> _loadJournal() async {
  loadCatalog(await rootBundle.loadString('assets/tour.json'));
  final journal = Journal(await SharedPreferences.getInstance(), Planner());
  await TourDetails.init(journal.prefs);
  return journal;
}

class TravelApp extends StatelessWidget {
  final Widget home;
  TravelApp(Journal journal, {super.key, Uri? launchUri})
    : home = _entry(journal, launchUri);
  TravelApp.android({super.key, Future<Journal> Function() load = _loadJournal})
    : home = AndroidLaunch(load: load, home: (journal) => Home(journal));
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '놀러가자',
    debugShowCheckedModeBanner: false,
    locale: const Locale('ko', 'KR'),
    supportedLocales: const [Locale('ko', 'KR')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: teal,
        primary: teal,
        surface: Colors.white,
        secondaryContainer: mint,
      ),
      fontFamily: 'Pretendard',
      scaffoldBackgroundColor: Colors.white,
      dividerColor: line,
      chipTheme: ChipThemeData(
        selectedColor: mint,
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: rounded(12)),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      ),
      appBarTheme: const AppBarTheme(
        scrolledUnderElevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: ink,
        centerTitle: true,
      ),
      fontFamilyFallback: const ['Pretendard', 'Jua'],
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(textStyle: style(15)),
      ),
    ),
    builder: (context, child) => ColoredBox(
      color: const Color(0xffe8f2f1),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 500),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [BoxShadow(color: Color(0x120e4b45), blurRadius: 35)],
          ),
          child: child,
        ),
      ),
    ),
    home: home,
  );

  static Widget _entry(Journal journal, Uri? launchUri) {
    final token = CourseLink.tokenFrom(launchUri);
    if (token == null) return Home(journal);
    final trip = CourseLink.decode(token);
    if (trip != null) {
      return TripPage(journal, trip, archive: false, active: false);
    }
    return Scaffold(
      appBar: AppBar(title: title('공유받은 코스')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.link_off_rounded, size: 50, color: teal),
              gap(18),
              title('코스를 열 수 없어요'),
              gap(10),
              txt(
                '링크가 잘렸거나 현재 목록에 없는 장소가 있어요. 보낸 분에게 새 링크를 요청해 주세요.',
                15,
                muted,
              ),
              gap(24),
              action('놀러가자 홈으로', openAppHome),
            ],
          ),
        ),
      ),
    );
  }
}

class Home extends StatefulWidget {
  final Journal journal;
  const Home(this.journal, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  AudioPlayer? player;
  late bool music;
  bool foreground = true;
  bool waitingForGesture = false;
  Future<void> pending = Future.value();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (j.needsOrigin) {
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await j.initializeOrigin(detectDepartureCity);
        if (mounted) setState(() {});
      });
    }
    music = j.prefs.getBool('bgm') ?? false;
    waitingForGesture = kIsWeb && music;
    if (music && !waitingForGesture) syncPlayer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    syncPlayer();
  }

  void syncPlayer() {
    pending = pending.then((_) async {
      if (!mounted) return;
      try {
        if (!music || !foreground || waitingForGesture) {
          await player?.pause();
          return;
        }
        final p = player ??= AudioPlayer();
        if (p.source == null) {
          await p.setReleaseMode(ReleaseMode.loop);
          await p.play(AssetSource('coast-drive.mp3'), volume: 0.32);
        } else {
          await p.resume();
        }
      } catch (_) {
        final failed = player;
        player = null;
        if (mounted && music) {
          setState(() => music = false);
          j.prefs.setBool('bgm', false);
          toast(context, '음악을 재생할 수 없어요. 다시 켜 주세요.');
        }
        await failed?.dispose();
      }
    });
  }

  void toggleMusic() {
    setState(() => music = !music);
    j.prefs.setBool('bgm', music);
    syncPlayer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    pending.whenComplete(() async {
      await player?.dispose();
    });
    super.dispose();
  }

  int tab = 0;
  Journal get j => widget.journal;
  Options get o => j.options;
  void change(VoidCallback f) {
    setState(f);
    j.persist();
  }

  Future<void> open(Trip t, {bool archive = false, bool active = false}) async {
    final result = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => TripPage(
          j,
          active ? t : t.copy(),
          archive: archive,
          active: active,
        ),
      ),
    );
    if (!mounted) return;
    setState(() {
      if (result == 'finish') tab = 2;
    });
    if (result == 'edit') edit();
  }

  bool drawing = false;
  Future<void> draw() async {
    if (drawing) return;
    final previous = j.active;
    if (o.live && previous != null) {
      if (!previous.options.live || previous.checked != 0) {
        toast(context, '진행 중인 여행을 먼저 마쳐 주세요.');
        await open(previous, active: true);
        return;
      }
      final replace = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: title('첫 장소를 새로 뽑을까요?'),
          content: txt(
            '새로 뽑으면 자동 저장된 ‘${previous.stops.first.spot.name}’ 대신 새 장소로 이어가요.',
            15,
            muted,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('이어가기'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('새로 뽑기'),
            ),
          ],
        ),
      );
      if (!mounted || replace == null) return;
      if (!replace) {
        await open(previous, active: true);
        return;
      }
    }
    final trip = j.planner.draw(
      o,
      j.visited,
      previous: o.live ? previous : null,
    );
    if (trip != null) {
      if (trip.options.live) {
        setState(() => drawing = true);
        final saved = await j.saveFirst(trip, replacing: previous);
        if (!mounted) return;
        setState(() => drawing = false);
        if (!saved) {
          toast(context, '첫 장소를 저장하지 못했어요. 다시 시도해 주세요.');
          return;
        }
      }
      open(trip, active: trip.options.live);
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: title('조건에 맞는 코스가 없어요'),
        content: txt('여행 시간이나 예산을 늘려 보세요. 방문했던 장소를 다시 포함해도 좋아요.', 15, muted),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('닫기'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              edit();
            },
            child: const Text('조건 수정'),
          ),
        ],
      ),
    );
  }

  Future<void> edit() async {
    if (j.needsOrigin) change(() => j.needsOrigin = false);
    final options = await Navigator.push<Options>(
      context,
      MaterialPageRoute(builder: (_) => EditOptions(o)),
    );
    if (mounted && options != null) change(() => j.options = options);
  }

  void help() => showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 26, 24, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Logo(),
          gap(18),
          title('오늘은 어떻게 떠날까요?'),
          gap(14),
          txt('한 번에 뽑기', 16, teal),
          gap(5),
          txt('최대 네 곳을 미리 정해요. 마음에 들면 저장하고, 출발할 때 여행을 시작하세요.', 15, muted),
          gap(16),
          txt('도착할 때마다', 16, teal),
          gap(5),
          txt(
            '첫 장소부터 자동 저장해요. 앱을 다시 열면 홈의 ‘첫 장소 이어가기’를 누르세요. 첫 장소에 도착하면 아래의 ‘도착 완료 · 다음 장소 뽑기’를 누르세요. 예정 시각과 예상 비용으로 기록해요. 실제 시간과 지출을 입력하거나 GPS를 확인하려면 ‘시간·비용 수정’을 누르세요.',
            15,
            muted,
          ),
          gap(16),
          txt('코스 공유하기', 16, teal),
          gap(5),
          txt(
            '코스 화면 오른쪽 위의 공유 버튼을 누르고 카카오톡을 선택하세요. 상대방은 앱 설치 없이 공유한 시점의 일정과 비용을 볼 수 있어요.',
            15,
            muted,
          ),
          gap(16),
          txt('여행 전 확인해 주세요', 16, teal),
          gap(5),
          txt(
            '전국 ${departures.isEmpty ? cities.length : departures.length}개 지역의 ${spots.length}곳에서 추천해요. 출발지와 장소의 좌표를 기준으로 이동 거리와 왕복 비용을 추정해요. 숙박·통행료·주차비는 제외해요. 교통 상황과 영업시간은 지도에서 확인해 주세요.',
            15,
            muted,
          ),
          gap(18),
          txt(
            hasTourData
                ? '관광정보와 사진 출처 · 한국관광공사 TourAPI (국문 관광정보 서비스)\n사진이 등록된 장소는 인터넷 연결 시 사진을 볼 수 있어요. 사진을 옆으로 넘겨 보세요. 전화번호 옆 ‘전화 걸기’를 누르면 전화 앱이 열려요. 장소 이름을 누르면 설명과 영업시간, 휴무일, 주차 정보를 볼 수 있어요.\n맛집·카페는 등록 업종으로 구분하며, 평점이나 현재 영업 여부는 반영하지 않아요.'
                : '기본 장소 목록을 사용 중이에요. 거리와 공원 등은 대표 주소로 안내해요.',
            13,
            muted,
          ),
          gap(8),
          txt(
            '처음에는 위치 권한을 받아 기기에서 출발 도시를 찾고 도시 이름만 저장해요. 다음부터는 마지막 출발지로 시작해요. 직접 선택한 GPS 좌표와 여행 기록은 이 기기에 저장해요.  v1.6.2',
            13,
            muted,
          ),
          gap(8),
          txt(
            '시·군·구 경계 · 국가공간정보포털(V-World), 공공데이터포털, KnellBalm/kr-admin-geojson (2023년 7월 기준)',
            13,
            muted,
          ),
          gap(8),
          txt('글꼴  Pretendard · Jua   /   음악  Coast Drive', 13, muted),
          TextButton.icon(
            icon: const Icon(Icons.privacy_tip_outlined),
            label: const Text('개인정보처리방침'),
            onPressed: () async {
              final policy = Uri.parse(
                'https://deersoul6662.xyz/NRGJ/privacy/',
              );
              try {
                if (await launchUrl(
                  policy,
                  mode: LaunchMode.externalApplication,
                )) {
                  return;
                }
              } catch (_) {}
              if (ctx.mounted) {
                await showDialog<void>(
                  context: ctx,
                  builder: (dialog) => AlertDialog(
                    title: title('개인정보처리방침'),
                    content: SelectableText(policy.toString()),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dialog),
                        child: const Text('확인'),
                      ),
                    ],
                  ),
                );
              }
            },
          ),
          TextButton(
            onPressed: () => showLicensePage(
              context: ctx,
              applicationName: '놀러가자',
              applicationVersion: '1.6.2',
            ),
            child: const Text('글꼴 및 오픈소스 라이선스'),
          ),
          gap(18),
          action('확인', () => Navigator.pop(ctx)),
        ],
      ),
    ),
  );
  Widget banner() => LayoutBuilder(
    builder: (context, c) {
      final top = MediaQuery.paddingOf(context).top;
      final w = c.maxWidth;
      final size = MediaQuery.textScalerOf(context).scale(1);
      return Landscape(
        Padding(
          padding: EdgeInsets.fromLTRB(20, top + 7, 12, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Logo(),
                  const Spacer(),
                  IconButton(
                    onPressed: toggleMusic,
                    tooltip: music ? '배경음악 끄기' : '배경음악 켜기',
                    icon: Icon(
                      music
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_outlined,
                      color: music ? teal : ink,
                    ),
                  ),
                  IconButton(
                    onPressed: help,
                    tooltip: '이용 안내',
                    icon: const Icon(Icons.help_outline_rounded, color: ink),
                  ),
                ],
              ),
              const Spacer(flex: 1),
              SizedBox(
                width: w * .56,
                child: FittedBox(
                  alignment: Alignment.centerLeft,
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    const TextSpan(
                      text: '오늘은 어디로\n',
                      children: [
                        TextSpan(
                          text: '떠나볼까요?',
                          style: TextStyle(color: teal),
                        ),
                      ],
                    ),
                    style: TextStyle(
                      fontFamily: 'Jua',
                      fontSize: w * .087,
                      color: ink,
                      height: 1.14,
                      letterSpacing: -1.2,
                    ),
                  ),
                ),
              ),
              const Spacer(flex: 5),
            ],
          ),
        ),
        height: w * .566 + top + ((size - 1) * 60).clamp(0, 45),
      );
    },
  );
  Widget form() => ListView(
    key: const PageStorageKey('draw'),
    padding: EdgeInsets.zero,
    children: [
      banner(),
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (j.active != null) ...[resume(), gap(18)],
            if (j.needsOrigin)
              Row(
                children: [
                  Expanded(child: txt('현재 위치로 출발지 확인 중…', 14, muted)),
                  TextButton(
                    onPressed: () => change(() => j.needsOrigin = false),
                    child: const Text('서울로 시작'),
                  ),
                ],
              ),
            title('이동 수단'),
            gap(10),
            vehiclePicker(o, (i) => change(() => o.vehicle = i)),
            gap(19),
            title('코스 뽑는 방식'),
            gap(12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ModeChoice(
                    false,
                    !o.live,
                    () => change(() => o.live = false),
                  ),
                  gap(11),
                  ModeChoice(true, o.live, () => change(() => o.live = true)),
                ],
              ),
            ),
            gap(13),
            Row(
              children: [
                title('여행 조건'),
                const Spacer(),
                TextButton.icon(
                  onPressed: edit,
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: txt('조건 변경', 15, teal),
                  style: TextButton.styleFrom(padding: EdgeInsets.zero),
                ),
              ],
            ),
            gap(3),
            summary(o, edit),
            gap(21),
            Row(
              children: [
                title('여행 취향'),
                gap(8),
                txt('여러 개 선택 가능', 12.5, muted, FontWeight.w500),
              ],
            ),
            gap(11),
            LayoutBuilder(
              builder: (context, c) => Wrap(
                spacing: 9,
                runSpacing: 9,
                children: [
                  for (int i = 0; i < themes.length; i++)
                    SizedBox(
                      width: (c.maxWidth - 18) / 3,
                      child: chip(
                        i,
                        o.likes.contains(i),
                        () => change(() => toggle(o, i)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ],
  );
  Widget resume() => action(
    j.active!.options.live && j.active!.checked == 0
        ? '첫 장소 이어가기'
        : '진행 중인 여행 이어가기',
    () => open(j.active!, active: true),
    icon: Icons.near_me_rounded,
    light: true,
  );
  Widget library(bool archive) {
    final list = archive ? j.history : j.saved;
    final areas = j.history
        .expand((t) => t.stops)
        .map((s) => s.spot.city)
        .toSet();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          gap(16),
          txt(archive ? '여행 기록' : '보관함', 26, ink, FontWeight.bold),
          gap(20),
          if (j.active != null) ...[resume(), gap(16)],
          if (archive) ...[
            Container(
              decoration: box(color: mint, border: mint),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  txt('다녀온 지역  ${areas.length} / ${cities.length}', 18, teal),
                  gap(12),
                  ClipRRect(
                    borderRadius: rounded(6),
                    child: LinearProgressIndicator(
                      value: areas.length / cities.length,
                      color: teal,
                      backgroundColor: Colors.white,
                      minHeight: 7,
                    ),
                  ),
                  if (areas.isNotEmpty) ...[
                    gap(12),
                    txt(areas.join('  ·  '), 14, teal),
                  ],
                ],
              ),
            ),
            gap(20),
          ],
          if (list.isEmpty) ...[
            gap(62),
            Center(
              child: CustomPaint(
                size: const Size(88, 76),
                painter: TravelArt(!archive),
              ),
            ),
            gap(20),
            Center(child: title(archive ? '첫 여행을 떠나볼까요?' : '아직 저장한 코스가 없어요')),
            gap(9),
            Center(
              child: txt(
                archive ? '여행을 마치면 방문한 장소가 남아요.' : '코스에서 북마크를 눌러 보세요.',
                15,
                muted,
              ),
            ),
            gap(26),
            action('여행 뽑으러 가기', () => setState(() => tab = 0), light: true),
          ],
          for (final t in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: InkWell(
                borderRadius: rounded(18),
                onTap: () => open(t, archive: archive),
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: box(),
                  child: Row(
                    children: [
                      CustomPaint(
                        size: const Size(46, 41),
                        painter: TravelArt(t.options.live),
                      ),
                      gap(14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            txt(
                              archive
                                  ? t.date
                                  : t.shared
                                  ? '공유받은 코스'
                                  : t.options.mode,
                              13,
                              teal,
                            ),
                            gap(4),
                            txt('${t.area} 여행', 18),
                            gap(4),
                            txt(
                              '${t.stops.length}곳  ·  ${vehicles[t.options.vehicle]}  ·  ${t.options.people}명  ·  약 ${won(t.total)}',
                              14,
                              muted,
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded, color: muted),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      body: Listener(
        onPointerDown: (_) {
          if (waitingForGesture) {
            waitingForGesture = false;
            syncPlayer();
          }
        },
        child: tab == 0 ? form() : library(tab == 2),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (tab == 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 9, 20, 12),
              child: action(
                '오늘의 여행 뽑기',
                j.needsOrigin || drawing ? null : draw,
                icon: Icons.casino_rounded,
              ),
            ),
          DecoratedBox(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: line)),
            ),
            child: BottomNavigationBar(
              currentIndex: tab,
              onTap: (i) => setState(() => tab = i),
              backgroundColor: Colors.white,
              selectedItemColor: teal,
              unselectedItemColor: const Color(0xff7b8e96),
              elevation: 0,
              selectedFontSize: 12,
              unselectedFontSize: 12,
              selectedLabelStyle: style(12, FontWeight.bold),
              unselectedLabelStyle: style(12),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.home_outlined),
                  activeIcon: Icon(Icons.home_rounded),
                  label: '홈',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.bookmark_outline_rounded),
                  activeIcon: Icon(Icons.bookmark_rounded),
                  label: '보관함',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.map_outlined),
                  activeIcon: Icon(Icons.map_rounded),
                  label: '여행 기록',
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
