import 'package:material_ui/material_ui.dart';

/// 设计令牌：颜色、间距、圆角、字阶、动效。
///
/// 视觉方向为 Apple Human Interface Guidelines 原生体系：
/// 单一主强调色（System Blue）、System Grouped Background + 白色分组卡片、
/// 连续超椭圆圆角、克制的分隔线、iOS 字阶与弹簧动效。
///
/// 旧版「暖橙治愈系」的公开常量名全部保留为兼容别名，
/// 但已重定向到 iOS 语义色，避免尚未重构的页面出现编译错误或暖色残留。
class AppPalette {
  AppPalette._();

  // ---------------------------------------------------------------- 品牌色
  // 海湾蓝：比系统蓝更沉、更"水"，落在奶油底上不发紫。
  // 深色模式换成亮一档的同一色相，纯黑上仍有 8.5:1。

  /// 海湾蓝 —— 白天唯一的主强调色
  static const Color bayLight = Color(0xFF0092DD);

  /// 海湾蓝的小字安全前景：白底 5.7:1、奶油底 5.5:1
  static const Color bayInkLight = Color(0xFF006CA3);

  /// 亮海湾蓝 —— 深色模式主强调色
  static const Color bayDark = Color(0xFF2EB0F2);

  /// 深色模式下的小字海湾蓝
  static const Color bayInkDark = Color(0xFF2EB0F2);

  // ---------------------------------------------------------------- 奶油点缀
  // 奶油色只做"温度"，不做底色：头像底、环后的暖光、提示浅底。
  // 任何一屏里奶油色占的面积都应远小于白色卡片。

  /// 极淡奶油白 —— 白天页面分组底色
  static const Color creamCanvas = Color(0xFFFCFBF2);

  /// 奶油黄 —— 局部温暖点缀
  static const Color creamAccent = Color(0xFFFFFCB9);

  /// 奶油底上的安全前景（6.9:1）
  static const Color creamInkLight = Color(0xFF6B5200);

  /// 深色模式的奶油点缀：压成深琥珀，避免在纯黑上发光刺眼
  static const Color creamAccentDark = Color(0xFF3A3410);

  // ---------------------------------------------------------------- iOS 系统色
  // 同一颜色两种外观：Light / Dark，取值来自 Apple 官方 System Colors。

  /// 兼容旧名：主强调色已升级为海湾蓝
  static const Color blueLight = bayLight;
  static const Color blueDark = bayDark;

  static const Color greenLight = Color(0xFF34C759);
  static const Color greenDark = Color(0xFF30D158);

  static const Color orangeLight = Color(0xFFFF9500);
  static const Color orangeDark = Color(0xFFFF9F0A);

  static const Color redLight = Color(0xFFFF3B30);
  static const Color redDark = Color(0xFFFF453A);

  static const Color tealLight = Color(0xFF32ADE6);
  static const Color tealDark = Color(0xFF64D2FF);

  static const Color indigoLight = Color(0xFF5856D6);
  static const Color indigoDark = Color(0xFF5E5CE6);

  static const Color purpleLight = Color(0xFFAF52DE);
  static const Color purpleDark = Color(0xFFBF5AF2);

  static const Color pinkLight = Color(0xFFFF2D55);
  static const Color pinkDark = Color(0xFFFF375F);

  static const Color yellowLight = Color(0xFFFFCC00);
  static const Color yellowDark = Color(0xFFFFD60A);

  static const Color grayLight = Color(0xFF8E8E93);
  static const Color grayDark = Color(0xFF8E8E93);

  // ---------------------------------------------------------------- 文字专用色
  // System Blue / Green / Orange 作为小字前景时对比度不足 4.5:1，
  // 下面这几个是「同色系但压暗一档」的文本安全值（白底 ≥ 4.5:1）。

  /// 文本用蓝：海湾蓝压暗一档，白底 5.7:1
  static const Color blueInkLight = bayInkLight;

  /// 文本用绿：5.4:1（白底）
  static const Color greenInkLight = Color(0xFF217A33);

  /// 文本用橙：5.0:1（白底）
  static const Color orangeInkLight = Color(0xFFA85500);

  /// 文本用红：5.4:1（白底）
  static const Color redInkLight = Color(0xFFD70015);

  /// 深色下的小字蓝：亮海湾蓝在 #1C1C1E 上 7:1、纯黑上 8.5:1。
  static const Color blueInkDark = bayInkDark;
  static const Color greenInkDark = greenDark;
  static const Color orangeInkDark = orangeDark;
  static const Color redInkDark = redDark;

  // ---------------------------------------------------------------- 语义底色

  /// 白天分组底色：极淡奶油白（不是灰）
  static const Color groupedLight = creamCanvas;
  static const Color groupedDark = Color(0xFF000000);

  /// 分组卡片：奶油底上仍是纯白，靠暖色发丝线分层
  static const Color cardLight = Color(0xFFFFFFFF);
  static const Color cardDark = Color(0xFF1C1C1E);

  /// 次级填充：开关轨道、步进器底、进度轨道（跟着底色调暖）
  static const Color fillLight = Color(0xFFEDE9DD);
  static const Color fillDark = Color(0xFF2C2C2E);

  /// 三级填充：输入框、分段控件底
  static const Color fillTertiaryLight = Color(0xFFF5F2E8);
  static const Color fillTertiaryDark = Color(0xFF2C2C2E);

  /// 暖中性细线：白卡片 / 奶油底上都不刺眼
  static const Color separatorWarmLight = Color(0xFFE8E4D8);
  static const Color separatorSoftWarmLight = Color(0xFFEFEBE0);

  /// 分隔线（0.5pt hairline）
  static const Color separatorLight = separatorWarmLight;
  static const Color separatorDark = Color(0xFF38383A);

  /// 更浅的分隔线，用于卡片内细分割
  static const Color separatorSoftLight = separatorSoftWarmLight;
  static const Color separatorSoftDark = Color(0xFF2E2E30);

  // ---------------------------------------------------------------- 文字标签

  static const Color labelLight = Color(0xFF000000);
  static const Color labelDark = Color(0xFFFFFFFF);

  /// 次级文字：Apple 的 secondaryLabel 为 60% 不透明，
  /// 直接合成会掉到 3:1 以下，这里换成实心值保证 5.2:1。
  static const Color secondaryLabelLight = Color(0xFF6C6C70);
  static const Color secondaryLabelDark = Color(0xFFA1A1A6);

  /// 三级文字：只用于图标、占位符等不承载正文的位置
  static const Color tertiaryLabelLight = Color(0xFF8E8E93);
  static const Color tertiaryLabelDark = Color(0xFF8E8E93);

  // ---------------------------------------------------------------- 兼容别名
  // 旧版暖橙 / 水绿 / 蜂蜜色板 → 重定向到 iOS 语义色。
  // 目的是让本阶段未重构的页面继续编译，并且不再残留暖色。

  /// 旧「暖橙 900」：唯一用途是投影，重定向为中性近黑，去掉暖色投影
  static const Color ember900 = Color(0xFF1C1C1E);
  static const Color ember700 = blueInkLight;
  static const Color ember600 = blueLight;
  static const Color ember500 = blueDark;
  static const Color ember300 = Color(0xFF4DA2FF);
  static const Color ember200 = Color(0xFF9CC8FF);
  static const Color ember100 = Color(0xFFD9E9FF);
  static const Color ember50 = Color(0xFFEAF3FF);

  static const Color sage700 = greenInkLight;
  static const Color sage600 = greenInkLight;
  static const Color sage500 = greenLight;
  static const Color sage200 = Color(0xFFB9EBC6);
  static const Color sage100 = Color(0xFFE4F8E9);
  static const Color sage50 = Color(0xFFF2FBF4);

  static const Color honey600 = orangeInkLight;
  static const Color honey500 = orangeLight;
  static const Color honey100 = Color(0xFFFFEBD1);

  static const Color cream = groupedLight;
  static const Color creamDeep = fillLight;
  static const Color paper = cardLight;
  static const Color ink = labelLight;
  static const Color inkSoft = Color(0xFF3C3C43);
  static const Color inkMuted = secondaryLabelLight;
  static const Color inkFaint = tertiaryLabelLight;
  static const Color hairline = separatorSoftLight;

  static const Color danger = redInkLight;
  static const Color dangerBg = Color(0xFFFFE8E6);
  static const Color warning = orangeInkLight;
  static const Color warningBg = Color(0xFFFFF1DC);
  static const Color success = greenInkLight;
  static const Color successBg = Color(0xFFE4F8E9);

  static const Color nightCanvas = groupedDark;
  static const Color nightSurface = cardDark;
  static const Color nightCard = cardDark;
  static const Color nightCardHigh = fillDark;
  static const Color nightHairline = separatorDark;
  static const Color nightInk = labelDark;
  static const Color nightInkSoft = Color(0xFFD1D1D6);
  static const Color nightInkMuted = secondaryLabelDark;
  static const Color nightEmber = blueDark;
  static const Color nightSage = greenDark;
}

/// 间距阶梯：4 的倍数，避免奇数间隙。
class AppGap {
  AppGap._();

  static const double xxs = 2;
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double huge = 32;

  /// 页面左右安全边距（iOS 分组列表的标准 inset）
  static const double page = 16;

  /// 最小触控热区，HIG 要求 ≥ 44×44pt
  static const double touchTarget = 44;

  /// 发丝线宽度
  static const double hairline = 0.5;
}

/// 圆角：全部走连续超椭圆（ContinuousRectangleBorder），
/// 不再出现 Material 的圆形倒角。
class AppRadius {
  AppRadius._();

  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double pill = 999;

  /// 主卡片 / 分组容器：更大的连续圆角，整块更柔和不割手
  static const double cardRadius = 26;

  /// 指标小卡：比主卡片略收一点，视觉上仍明显圆润
  static const double tileRadius = 24;

  /// 兼容：旧代码直接把它当 BorderRadius 用
  static const BorderRadius card = BorderRadius.all(Radius.circular(cardRadius));
  static const BorderRadius sheet =
      BorderRadius.vertical(top: Radius.circular(xl));

  /// 连续超椭圆圆角形状，卡片、按钮、弹窗统一使用。
  static ContinuousRectangleBorder continuous(
    double radius, {
    BorderSide side = BorderSide.none,
  }) {
    return ContinuousRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: side,
    );
  }

  /// 卡片默认形状
  static ContinuousRectangleBorder get cardShape => continuous(cardRadius);

  /// 按钮默认形状（iOS 按钮圆角约 14）
  static ContinuousRectangleBorder get buttonShape => continuous(14);

  /// 弹窗 / 上滑面板
  static ContinuousRectangleBorder get sheetShape => ContinuousRectangleBorder(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(xl)),
      );

  /// 小尺寸控件：图标方块、徽标
  static ContinuousRectangleBorder get squircleShape => continuous(sm);
}

/// 动效：iOS 弹簧曲线，交互时长一律 ≤ 280ms。
class AppMotion {
  AppMotion._();

  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 140);
  static const Duration base = Duration(milliseconds: 220);
  static const Duration slow = Duration(milliseconds: 280);

  /// 环形仪表的一次性展开
  static const Duration ring = Duration(milliseconds: 280);

  static const Curve ease = Curves.easeOutCubic;
  static const Curve emphasized = Curves.easeOutQuint;

  /// 带轻微过冲的弹簧，用于回弹
  static const Curve spring = Cubic(0.34, 1.28, 0.64, 1);

  /// 兼容旧名：此前是 easeOutBack，现在统一到同一条弹簧曲线
  static const Curve springCurve = spring;

  /// 读取系统「减弱动态效果」，命中时返回零时长。
  static Duration resolve(BuildContext context, Duration duration) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return reduce ? Duration.zero : duration;
  }

  /// 系统是否要求减弱动态效果。
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

/// 字体族名，与 pubspec.yaml 里声明的保持一致。
class AppFont {
  AppFont._();

  static const String sans = 'NotoSansSC';
}

/// iOS 字阶。颜色不写死，交给调用方从主题里取。
class AppText {
  AppText._();

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static const TextStyle largeTitle = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 34,
      fontWeight: FontWeight.w700,
      height: 1.2,
      letterSpacing: 0.37,
      fontFeatures: tabular);
  static const TextStyle title1 = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 28,
      fontWeight: FontWeight.w700,
      height: 1.21,
      letterSpacing: 0.36,
      fontFeatures: tabular);
  static const TextStyle title2 = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 22,
      fontWeight: FontWeight.w700,
      height: 1.27,
      letterSpacing: 0.35,
      fontFeatures: tabular);
  static const TextStyle title3 = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 20,
      fontWeight: FontWeight.w600,
      height: 1.25,
      letterSpacing: -0.45,
      fontFeatures: tabular);
  static const TextStyle headline = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 17,
      fontWeight: FontWeight.w600,
      height: 1.29,
      letterSpacing: -0.41);
  static const TextStyle body = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 17,
      fontWeight: FontWeight.w400,
      height: 1.41,
      letterSpacing: -0.41);
  static const TextStyle callout = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 16,
      fontWeight: FontWeight.w400,
      height: 1.31,
      letterSpacing: -0.32);
  static const TextStyle subhead = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 15,
      fontWeight: FontWeight.w400,
      height: 1.33,
      letterSpacing: -0.24);
  static const TextStyle footnote = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 13,
      fontWeight: FontWeight.w400,
      height: 1.38,
      letterSpacing: -0.08);
  static const TextStyle caption1 = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 12,
      fontWeight: FontWeight.w400,
      height: 1.33,
      letterSpacing: 0);
  static const TextStyle caption2 = TextStyle(
      fontFamily: AppFont.sans,
      fontSize: 11,
      fontWeight: FontWeight.w500,
      height: 1.27,
      letterSpacing: 0.07);

  /// 数字统一等宽，刷新时不会左右抖动。
  static TextStyle number(TextStyle? style) =>
      (style ?? const TextStyle()).copyWith(fontFeatures: tabular);
}

/// 业务常量：份量口径。
///
/// 一份 10g，料桶满仓 2000g，单次最多 10 份。
class FeedSpec {
  FeedSpec._();

  static const double gramPerPortion = 10;
  static const double bowlCapacityGram = 2000;
  static const int maxPortionsPerFeed = 10;
  static const int minPortionsPerFeed = 1;

  /// 低料阈值：低于 15% 提醒补粮
  static const double lowBowlRatio = 0.15;

  /// 低水位阈值
  static const double lowWaterRatio = 0.20;

  /// 自动干燥的湿度阈值默认值与可调区间
  static const double defaultDryThreshold = 60;
  static const double minDryThreshold = 45;
  static const double maxDryThreshold = 80;

  static int portionsFromGram(double gram) => (gram / gramPerPortion).floor();
}
