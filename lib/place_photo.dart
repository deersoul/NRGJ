import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'catalog.dart';
import 'design.dart';
import 'tour_details.dart';

class PlacePhoto extends StatefulWidget {
  final Spot spot;
  final int initial;
  final List<TourPhoto>? fullScreen;
  const PlacePhoto(this.spot, {super.key, this.initial = 0, this.fullScreen});
  @override
  State<PlacePhoto> createState() => _PlacePhotoState();
}

class _PlacePhotoState extends State<PlacePhoto> {
  late int index = widget.initial;
  late final controller = PageController(initialPage: index);
  late List<TourPhoto> photos = widget.fullScreen ?? gallery(widget.spot, []);
  bool get full => widget.fullScreen != null;
  bool zoomed = false;
  bool failed = false;
  int revision = TourDetails.revision;
  @override
  void didUpdateWidget(PlacePhoto oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!full && revision != TourDetails.revision) {
      revision = TourDetails.revision;
      load();
    }
  }

  int attempts = 0;
  @override
  void initState() {
    super.initState();
    if (!full && widget.spot.tourId != null && TourDetails.enabled) load();
  }

  Future<void> load() async {
    try {
      final result = await TourDetails.photos(widget.spot);
      if (mounted) {
        setState(() {
          photos = result;
          failed = false;
        });
      }
    } catch (_) {
      if (mounted && !TourDetails.needsKey) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void go(int i) {
    if (controller.hasClients && i >= 0 && i < photos.length) {
      controller.animateToPage(
        i,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> open() async {
    final last = await Navigator.push<int>(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            PlacePhoto(widget.spot, fullScreen: photos, initial: index),
      ),
    );
    if (mounted && last != null && controller.hasClients) {
      controller.jumpToPage(last);
    }
  }

  Future<void> source(String url) async {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
    if (mounted) toast(context, '링크를 열지 못했어요.');
  }

  Widget picture(TourPhoto photo, int i) {
    Widget card(String url) => Image.network(
      url,
      key: ValueKey((url, attempts)),
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      fit: BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      semanticLabel: '${widget.spot.name} 사진 ${i + 1}',
      errorBuilder: (_, error, stack) => url != photo.thumbnail
          ? card(photo.thumbnail)
          : Center(
              child: TextButton.icon(
                onPressed: () => setState(() => attempts++),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: txt('사진 다시 불러오기', 14, full ? Colors.white : teal),
              ),
            ),
      frameBuilder: (_, child, frame, sync) => frame == null
          ? const Center(
              child: Icon(Icons.image_outlined, size: 32, color: muted),
            )
          : child,
    );
    if (!full) return InkWell(onTap: open, child: card(photo.original));
    return _Zoomable(
      key: ValueKey(i),
      onZoom: (v) {
        if (i == index && zoomed != v) setState(() => zoomed = v);
      },
      child: card(photo.original),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (photos.isEmpty && !failed) return const SizedBox.shrink();
    final retry = TextButton.icon(
      onPressed: () {
        setState(() => failed = false);
        load();
      },
      icon: const Icon(Icons.refresh_rounded, size: 16),
      label: const Text('추가 사진 다시 불러오기'),
    );
    if (photos.isEmpty) return retry;
    final current = photos[index];
    final color = full ? Colors.white : teal;
    final pager = PageView.builder(
      controller: controller,
      itemCount: photos.length,
      physics: zoomed ? const NeverScrollableScrollPhysics() : null,
      onPageChanged: (i) => setState(() {
        index = i;
        zoomed = false;
      }),
      itemBuilder: (_, i) => picture(photos[i], i),
    );
    final nav = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: '이전 사진',
          visualDensity: VisualDensity.compact,
          color: color,
          disabledColor: muted.withValues(alpha: .35),
          onPressed: index > 0 ? () => go(index - 1) : null,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        txt('${index + 1} / ${photos.length}', 13, color),
        IconButton(
          tooltip: '다음 사진',
          visualDensity: VisualDensity.compact,
          color: color,
          disabledColor: muted.withValues(alpha: .35),
          onPressed: index + 1 < photos.length ? () => go(index + 1) : null,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
    if (full) {
      return Scaffold(
        backgroundColor: ink,
        appBar: AppBar(
          backgroundColor: ink,
          foregroundColor: Colors.white,
          title: Text(
            widget.spot.name,
            style: style(18, FontWeight.bold, Colors.white),
          ),
          leading: IconButton(
            tooltip: '사진 닫기',
            onPressed: () => Navigator.pop(context, index),
            icon: const Icon(Icons.close_rounded),
          ),
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(child: pager),
              if (photos.length > 1) nav,
              Wrap(
                alignment: WrapAlignment.center,
                children: [
                  TextButton(
                    onPressed: () => source('https://api.visitkorea.or.kr/'),
                    child: txt('사진 제공 · 한국관광공사 TourAPI', 13, Colors.white),
                  ),
                  TextButton(
                    onPressed: () => source(
                      'https://www.kogl.or.kr/info/licenseType${current.license}.do',
                    ),
                    child: txt('공공누리 제${current.license}유형 ↗', 13, mint),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      children: [
        Container(
          height: 186,
          width: double.infinity,
          color: paper,
          child: pager,
        ),
        Row(
          children: [
            Expanded(
              child: txt(
                '한국관광공사\n공공누리 제${current.license}유형',
                11.5,
                muted,
                FontWeight.w500,
              ),
            ),
            if (photos.length > 1) nav,
            IconButton(
              tooltip: '사진 크게 보기',
              onPressed: open,
              visualDensity: VisualDensity.compact,
              icon: const Icon(
                Icons.open_in_full_rounded,
                color: teal,
                size: 18,
              ),
            ),
          ],
        ),
        if (failed) retry,
        gap(3),
      ],
    );
  }
}

class _Zoomable extends StatefulWidget {
  final Widget child;
  final ValueChanged<bool> onZoom;
  const _Zoomable({super.key, required this.child, required this.onZoom});
  @override
  State<_Zoomable> createState() => _ZoomableState();
}

class _ZoomableState extends State<_Zoomable> {
  final transform = TransformationController();
  bool zoomed = false;
  @override
  void dispose() {
    transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => InteractiveViewer(
    transformationController: transform,
    panEnabled: zoomed,
    maxScale: 5,
    onInteractionUpdate: (_) {
      final next = transform.value.getMaxScaleOnAxis() > 1.01;
      if (next != zoomed) {
        setState(() => zoomed = next);
        widget.onZoom(next);
      }
    },
    child: widget.child,
  );
}
