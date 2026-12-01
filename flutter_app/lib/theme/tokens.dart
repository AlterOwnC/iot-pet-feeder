import 'package:material_ui/material_ui.dart';

/// 设计令牌：颜色、间距、圆角、动效时长。
///
/// 视觉方向为「温暖治愈系」——奶油白底、暖橙主色、水绿辅助色，
/// 大圆角、极浅的暖色阴影，避免任何冷灰与硬边。
class AppPalette {
  AppPalette._();

  // ---------- 暖橙主色 ----------
  static const Color ember900 = Color(0xFF6B3113);
  static const Color ember700 = Color(0xFFA34C22);
  static const Color ember600 = Color(0xFFC8612F);
  static const Color ember500 = Color(0xFFE0703C);
  static const Color ember300 = Color(0xFFF2A47C);
  static const Color ember200 = Color(0xFFF8C6AA);
  static const Color ember100 = Color(0xFFFBE3D4);
  static const Color ember50 = Color(0xFFFDF2EA);

  // ---------- 水绿辅助色 ----------
  static const Color sage700 = Color(0xFF3F6650);
  static const Color sage600 = Color(0xFF5B8C6E);
  static const Color sage500 = Color(0xFF7BA98C);
  static const Color sage200 = Color(0xFFC9DED1);
  static const Color sage100 = Color(0xFFE4EFE7);
  static const Color sage50 = Color(0xFFF1F7F3);

  // ---------- 蜂蜜黄 ----------
  static const Color honey600 = Color(0xFFB5822B);
  static const Color honey500 = Color(0xFFD6A044);
  static const Color honey100 = Color(0xFFFAEDD2);

  // ---------- 中性暖色 ----------
  static const Color cream = Color(0xFFFDF8F3);
  static const Color creamDeep = Color(0xFFF7EEE4);
  static const Color paper = Color(0xFFFFFDFB);
  static const Color ink = Color(0xFF2E2620);
  static const Color inkSoft = Color(0xFF5C4E44);
  static const Color inkMuted = Color(0xFF8B796C);
  static const Color inkFaint = Color(0xFFB6A597);
  static const Color hairline = Color(0xFFEDE0D2);

  // ---------- 语义色 ----------
  static const Color danger = Color(0xFFB3452F);
  static const Color dangerBg = Color(0xFFFBE6E1);
  static const Color warning = Color(0xFF9A6A16);
  static const Color warningBg = Color(0xFFFBEFD6);
  static const Color success = Color(0xFF3F6650);
  static const Color successBg = Color(0xFFE4EFE7);

  // ---------- 深色主题 ----------
  static const Color nightCanvas = Color(0xFF15100D);
  static const Color nightSurface = Color(0xFF1D1613);
  static const Color nightCard = Color(0xFF241C17);
  static const Color nightCardHigh = Color(0xFF2C231D);
  static const Color nightHairline = Color(0xFF3A2E26);
  static const Color nightInk = Color(0xFFF4EBE3);
  static const Color nightInkSoft = Color(0xFFCFC0B3);
  static const Color nightInkMuted = Color(0xFF9C8B7D);
  static const Color nightEmber = Color(0xFFF0A070);
  static const Color nightSage = Color(0xFF8FBFA3);
}

/// 间距阶梯，全部 4 的倍数，避免出现奇数间隙。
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

  /// 页面左右安全边距
  static const double page = 20;
}

/// 圆角：卡片大、按钮胶囊、输入框中。
class AppRadius {
  AppRadius._();

  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 26;
  static const double pill = 999;

  static const BorderRadius card = BorderRadius.all(Radius.circular(lg));
  static const BorderRadius sheet =
      BorderRadius.vertical(top: Radius.circular(xl));
}

/// 动效时长。整体偏慢，营造柔和感。
class AppMotion {
  AppMotion._();

  static const Duration fast = Duration(milliseconds: 160);
  static const Duration base = Duration(milliseconds: 260);
  static const Duration slow = Duration(milliseconds: 420);
  static const Duration ring = Duration(milliseconds: 900);

  static const Curve ease = Curves.easeOutCubic;
  static const Curve spring = Curves.easeOutBack;
}

/// 字体族名，与 pubspec.yaml 里声明的保持一致。
class AppFont {
  AppFont._();

  static const String sans = 'NotoSansSC';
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

  static int portionsFromGram(double gram) =>
      (gram / gramPerPortion).floor();
}
