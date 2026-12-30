import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'design.dart';
import 'store.dart';

/// Only installed on the Android root route. Pushed pages handle their own back events.
class AndroidLaunch extends StatefulWidget {
  final Future<Journal> Function() load;
  final Widget Function(Journal) home;
  const AndroidLaunch({super.key, required this.load, required this.home});

  @override
  State<AndroidLaunch> createState() => _AndroidLaunchState();
}

class _AndroidLaunchState extends State<AndroidLaunch>
    with WidgetsBindingObserver {
  late Future<Journal> ready = _start();
  Timer? exitWindow;

  Future<Journal> _start() async {
    // Load the local catalogue while the first screen is visible.
    await WidgetsBinding.instance.endOfFrame;
    final (journal, _) = await (
      widget.load(),
      Future<void>.delayed(const Duration(seconds: 2)),
    ).wait;
    return journal;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    exitWindow?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) resetExit();
  }

  void resetExit() {
    if (exitWindow == null) return;
    exitWindow!.cancel();
    setState(() => exitWindow = null);
  }

  void onBack(bool didPop, Object? result) {
    if (didPop) return;
    if (exitWindow?.isActive == true) {
      resetExit();
      SystemNavigator.pop();
      return;
    }
    setState(() {
      exitWindow = Timer(const Duration(seconds: 2), resetExit);
    });
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: onBack,
      child: Listener(
        onPointerUp: (_) => resetExit(),
        child: Stack(
          fit: StackFit.expand,
          children: [
            FutureBuilder<Journal>(
              future: ready,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Scaffold(
                    body: Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          txt('여행 정보를 불러오지 못했어요.'),
                          gap(12),
                          FilledButton(
                            onPressed: () => setState(() => ready = _start()),
                            child: const Text('다시 시도'),
                          ),
                        ],
                      ),
                    ),
                  );
                }
                if (!snapshot.hasData) return const TripIntro();
                return widget.home(snapshot.requireData);
              },
            ),
            if (exitWindow != null)
              IgnorePointer(
                child: SafeArea(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        16,
                        0,
                        16,
                        math.min(148, MediaQuery.sizeOf(context).height * .18),
                      ),
                      child: Semantics(
                        liveRegion: true,
                        child: Material(
                          color: const Color(0xf023343b),
                          borderRadius: BorderRadius.circular(28),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 12,
                            ),
                            child: Text(
                              '뒤로 가기를 한 번 더 누르면 종료돼요.',
                              textAlign: TextAlign.center,
                              style: style(14, FontWeight.w500, Colors.white),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class TripIntro extends StatelessWidget {
  const TripIntro({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Material(
      color: const Color(0xffe5faff),
      child: LayoutBuilder(
        builder: (context, bounds) {
          final wide = bounds.maxWidth > bounds.maxHeight * 1.25;
          final height = wide
              ? bounds.maxHeight
              : math.min(bounds.maxHeight * .56, bounds.maxWidth * 1.46);
          final skyEnd = 1 - height / bounds.maxHeight;
          // Keep the camper in view on tall screens and the coast visible on tablets.
          final overflow = height * (1796 / 876) - bounds.maxWidth;
          final x = overflow > 0
              ? (.41 * height * (1796 / 876) / overflow).clamp(0.0, 1.0)
              : 0.0;
          return Stack(
            fit: StackFit.expand,
            children: [
              Align(
                alignment: Alignment.bottomCenter,
                child: Image.asset(
                  'tool/artwork/coast-3d.png',
                  height: height,
                  width: bounds.maxWidth,
                  fit: BoxFit.cover,
                  alignment: Alignment(wide ? 0.45 : x, 0),
                  excludeFromSemantics: true,
                ),
              ),
              if (!wide)
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: const [
                        Color(0xffe4faff),
                        Color(0xffa6ecff),
                        Color(0x00a6ecff),
                      ],
                      stops: [0, skyEnd + .005, skyEnd + .18],
                    ),
                  ),
                ),
              SafeArea(
                child: Align(
                  alignment: wide
                      ? const Alignment(-.82, -.38)
                      : const Alignment(0, -.41),
                  child: FractionallySizedBox(
                    widthFactor: wide ? .41 : .78,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.location_on_rounded,
                                size: 56,
                                color: teal,
                              ),
                              Text(
                                '놀러가자',
                                style: TextStyle(
                                  fontFamily: 'Jua',
                                  fontSize: 66,
                                  height: 1.12,
                                  letterSpacing: -2.4,
                                  color: ink,
                                ),
                              ),
                            ],
                          ),
                          gap(12),
                          txt(
                            '오늘은 어디로 떠나볼까요?',
                            20,
                            const Color(0xff10645e),
                            FontWeight.w600,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    ),
  );
}
