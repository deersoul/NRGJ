import 'package:flutter/material.dart';
import 'planner.dart';
import 'catalog.dart';

const ink = Color(0xff172e3b),
    teal = Color(0xff008677),
    mint = Color(0xffe8f8f3),
    muted = Color(0xff627582),
    line = Color(0xffe2e9eb),
    orange = Color(0xffef702e),
    sky = Color(0xffd6f5fe);
const paper = Color(0xfff5f8f8);
const icons = [
  Icons.forest_rounded,
  Icons.restaurant_rounded,
  Icons.coffee_rounded,
  Icons.museum_rounded,
  Icons.photo_camera_rounded,
  Icons.shopping_bag_rounded,
];
const colors = [
  Color(0xff229667),
  Color(0xffe7692e),
  Color(0xff9a654b),
  Color(0xff7766c1),
  Color(0xff3386cc),
  Color(0xffdb6380),
];
const vehicleIcons = [
  Icons.directions_car_rounded,
  Icons.directions_transit_rounded,
  Icons.directions_walk_rounded,
];
TextStyle style(
  double size, [
  FontWeight weight = FontWeight.w600,
  Color color = ink,
]) => TextStyle(
  fontFamily: 'Pretendard',
  fontSize: size,
  fontWeight: weight,
  color: color,
  letterSpacing: -size * .025,
  height: 1.32,
);
Text txt(
  String s, [
  double size = 15,
  Color color = ink,
  FontWeight weight = FontWeight.w600,
]) => Text(s, style: style(size, weight, color));
Widget title(String s) => txt(s, 20, ink, FontWeight.bold);
Widget gap(double h) => SizedBox(height: h, width: h);
BorderRadius rounded(double n) => BorderRadius.circular(n);
BoxDecoration box({
  Color color = Colors.white,
  Color border = line,
  double r = 18,
  double width = 1,
}) => BoxDecoration(
  color: color,
  borderRadius: rounded(r),
  border: Border.all(color: border, width: width),
);
void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
}

Widget action(
  String text,
  VoidCallback? tap, {
  IconData? icon,
  bool light = false,
}) => SizedBox(
  width: double.infinity,
  height: 54,
  child: FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: light ? mint : teal,
      foregroundColor: light ? teal : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: rounded(16)),
      padding: const EdgeInsets.symmetric(horizontal: 12),
    ),
    onPressed: tap,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 23), gap(9)],
        Flexible(
          child: Text(
            text,
            style: style(17, FontWeight.bold, light ? teal : Colors.white),
          ),
        ),
      ],
    ),
  ),
);
Widget footer(Widget child) => Material(
  color: Colors.white,
  child: SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
      child: child,
    ),
  ),
);

class Logo extends StatelessWidget {
  const Logo({super.key});
  @override
  Widget build(BuildContext context) => const Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(Icons.location_on_rounded, color: teal, size: 27),
      Text(
        '놀러가자',
        style: TextStyle(
          fontFamily: 'Jua',
          fontSize: 24,
          color: ink,
          letterSpacing: -1.1,
        ),
      ),
    ],
  );
}

class Landscape extends StatelessWidget {
  final Widget child;
  final double height;
  const Landscape(this.child, {super.key, required this.height});
  @override
  Widget build(BuildContext context) => Container(
    height: height,
    width: double.infinity,
    decoration: const BoxDecoration(
      color: sky,
      image: DecorationImage(
        image: AssetImage('assets/coast.png'),
        fit: BoxFit.fill,
      ),
    ),
    child: child,
  );
}

class ModeChoice extends StatelessWidget {
  final bool live, selected;
  final VoidCallback tap;
  const ModeChoice(this.live, this.selected, this.tap, {super.key});
  @override
  Widget build(BuildContext context) => Expanded(
    child: Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: tap,
        borderRadius: rounded(18),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          decoration: box(
            color: selected ? mint : Colors.white,
            border: selected ? teal : line,
            width: selected ? 1.7 : 1.2,
          ),
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CustomPaint(
                    size: const Size(52, 42),
                    painter: TravelArt(live),
                  ),
                  Icon(
                    selected
                        ? Icons.check_circle_rounded
                        : Icons.circle_outlined,
                    color: selected ? teal : const Color(0xffcbd6da),
                    size: 22,
                  ),
                ],
              ),
              gap(7),
              txt(
                modes[live ? 1 : 0],
                17,
                selected ? teal : ink,
                FontWeight.bold,
              ),
              gap(2),
              txt(
                live ? '그때그때 다음 장소 추천' : '전체 코스를 미리 확인',
                12.5,
                muted,
                FontWeight.w500,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

// Small folded map and mystery box illustrations for the two planning modes.
class TravelArt extends CustomPainter {
  final bool live;
  const TravelArt(this.live);
  @override
  void paint(Canvas c, Size size) {
    c.scale(size.width / 54, size.height / 44);
    void poly(List<double> a, int color) {
      final path = Path()..moveTo(a[0], a[1]);
      for (int i = 2; i < a.length; i += 2) {
        path.lineTo(a[i], a[i + 1]);
      }
      c.drawPath(path..close(), Paint()..color = Color(color));
    }

    void dot(double x, double y, double r, int color) =>
        c.drawCircle(Offset(x, y), r, Paint()..color = Color(color));
    if (!live) {
      poly([
        1,
        38,
        6,
        14,
        20,
        9,
        34,
        14,
        48,
        10,
        53,
        34,
        36,
        40,
        19,
        34,
      ], 0xff58c8ac);
      poly([19, 34, 20, 9, 34, 14, 36, 40], 0xff2da89f);
      poly([
        3,
        29,
        19,
        23,
        35,
        29,
        51,
        23,
        52,
        29,
        35,
        35,
        19,
        29,
        2,
        35,
      ], 0xfffff6c9);
      poly([7, 37, 13, 12, 17, 10, 12, 35], 0xfffff6c9);
      poly([36, 40, 35, 35, 52, 29, 53, 34], 0xff65bdf5);
      final pin = Path()
        ..moveTo(32, 27)
        ..cubicTo(27, 21, 21, 16, 21, 11)
        ..arcToPoint(const Offset(43, 11), radius: const Radius.circular(11))
        ..cubicTo(43, 16, 37, 21, 32, 27);
      c.drawPath(pin, Paint()..color = const Color(0xffff6949));
      dot(32, 11, 4, 0xffffffff);
    } else {
      poly([7, 15, 24, 8, 45, 14, 46, 34, 28, 43, 8, 36], 0xffffb02f);
      poly([27, 22, 46, 15, 46, 34, 28, 43], 0xfff28525);
      poly([7, 15, 24, 8, 45, 14, 27, 22], 0xffffd46a);
      poly([7, 15, 24, 8, 45, 14, 27, 21], 0xffac541f);
      poly([7, 15, 27, 21, 20, 27, 0, 20], 0xffffcb51);
      poly([27, 21, 45, 14, 53, 19, 34, 27], 0xffffdb74);
      poly([24, 8, 30, 4, 50, 9, 45, 14], 0xffffc042);
      final t = TextPainter(
        text: const TextSpan(
          text: '?',
          style: TextStyle(
            fontFamily: 'Jua',
            fontSize: 25,
            color: Color(0xffff673c),
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      c.save();
      c.translate(16, -2);
      c.rotate(-0.14);
      t.paint(c, Offset.zero);
      c.restore();
      dot(7, 7, 2, 0xff67c6b1);
      dot(50, 31, 1.6, 0xffffac24);
    }
  }

  @override
  bool shouldRepaint(TravelArt old) => old.live != live;
}

Widget chip(int i, bool selected, VoidCallback onTap) => InkWell(
  onTap: onTap,
  borderRadius: rounded(22),
  child: Container(
    decoration: box(
      color: selected ? mint : Colors.white,
      border: selected ? const Color(0xff91d4c8) : line,
      r: 22,
    ),
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 9),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icons[i], size: 17, color: selected ? colors[i] : muted),
        gap(5),
        Flexible(child: txt(themes[i], 14, selected ? teal : muted)),
      ],
    ),
  ),
);

Widget vehiclePicker(Options o, ValueChanged<int> select) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Container(
      decoration: box(color: paper, border: line, r: 15),
      padding: const EdgeInsets.all(4),
      child: Row(
        children: [
          for (var i = 0; i < vehicles.length; i++)
            Expanded(
              flex: i == 1 ? 12 : 9,
              child: Semantics(
                selected: o.vehicle == i,
                button: true,
                child: Material(
                  color: o.vehicle == i ? teal : Colors.transparent,
                  borderRadius: rounded(11),
                  child: InkWell(
                    onTap: () => select(i),
                    borderRadius: rounded(11),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 11,
                        horizontal: 3,
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          children: [
                            Icon(
                              vehicleIcons[i],
                              size: 20,
                              color: o.vehicle == i ? Colors.white : muted,
                            ),
                            gap(5),
                            txt(
                              vehicles[i],
                              15,
                              o.vehicle == i ? Colors.white : ink,
                            ),
                          ],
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
    gap(7),
    txt(o.fareHint, 13, muted, FontWeight.w500),
  ],
);

Widget summary(Options o, VoidCallback edit) {
  Widget item(IconData icon, String text) => Expanded(
    child: Row(
      children: [
        Icon(icon, color: teal, size: 19),
        gap(7),
        Flexible(child: txt(text, 14.5)),
      ],
    ),
  );
  return InkWell(
    onTap: edit,
    borderRadius: rounded(18),
    child: Container(
      padding: const EdgeInsets.all(16),
      decoration: box(color: paper, border: paper),
      child: Column(
        children: [
          Row(
            children: [
              item(Icons.place_outlined, '${o.startLabel} 출발'),
              item(Icons.people_alt_outlined, '일행 ${o.people}명'),
            ],
          ),
          gap(14),
          Row(
            children: [
              item(
                Icons.schedule_rounded,
                '${clock(o.start)} ~ ${clock(o.end)}',
              ),
              item(Icons.account_balance_wallet_outlined, '총 ${o.budgetLabel}'),
            ],
          ),
          if (o.target != null) ...[
            gap(13),
            Row(children: [item(Icons.flag_outlined, o.destination)]),
          ],
        ],
      ),
    ),
  );
}
