# 宠物喂食机 App · UI 设计交接文档

> 归档时间：2026-12-01
> 适用工程：`C:\Users\brainco\Desktop\pet_feeder\pet_feeder_flutter_app`
> 对应仓库：https://github.com/AlterOwnC/iot-pet-feeder （子目录 `flutter_app/`）
> 本文目的：后续任何一次 UI 迭代，读这一篇就能接手，不必重新做设计决策。

---

## 0. 一页速览

| 项目 | 结论 |
|---|---|
| 视觉方向 | 温暖治愈系：奶油白底 + 暖橙主色 + 水绿辅助色，大圆角、暖色极淡投影 |
| 信息架构 | 四 Tab：首页（余量双环）/ 喂食（手动+定时+干燥）/ 记录（曲线+时间线）/ 我的（设备+宠物+设置） |
| 数据策略 | 演示数据为默认数据源，真实 IoTDA 可切换；两者同一接口 |
| 主题 | 浅色 + 深色双主题，跟随系统 |
| 字体 | Noto Sans SC 子集化，4 字重，共 9.3 MB |
| 代码规模 | `lib/` 41 个 Dart 文件，7079 行 |
| 静态检查 | `flutter analyze` 零问题 |
| 编译状态 | `flutter build apk --debug` 通过（107 秒，219 MB） |
| 运行验证 | 真机运行中，逐页校对待用户反馈 |

---

## 1. 背景与范围

仓库是毕业设计项目，三个子项目协同：

```
STM32F103（采集/执行） --UDP--> RK2206（UDP↔MQTT 桥） --MQTT--> 华为云 IoTDA --HTTPS--> Flutter App
```

本次只处理 **App 侧 UI**，且明确不动以下内容：

- `lib/config.dart`（产品模型字段定义）
- `lib/services/`（IAM 鉴权、IoTDA 接口、Keystore 读写）
- `lib/models/credentials.dart`、`device_status.dart`、`shadow_snapshot.dart`
- `rk2206/`、`stm32/` 全部代码

改造前的 App 只有一页：AppBar + 4 张指标卡（温度/湿度/气压/上报时间）+ 一个风扇开关 + 请求日志。属于"功能验证级"，看不出是喂食机。

---

## 2. 设计决策记录

这一节记录"为什么这么做"以及"为什么不那么做"，后续改动前先读。

### 2.1 主视觉为什么是余量双环

料桶余量是这个产品的核心信息——用户最焦虑的是"猫会不会饿"。环形进度能在第一屏用最大面积表达一个百分比，且外环（料桶）+ 内环（水位）可以在同一视觉重心里承载两个量。

被否方案：宠物头像卡 + 一键喂食按钮（情感强但数据弱，答辩时无法体现"感知"能力）。

### 2.2 为什么用暖橙而不是继续用墨绿

原种子色是 `#2E7D6B` 墨绿，偏冷、偏工业。喂食机是陪伴型消费品，暖橙（`#C8612F` 主色）在浅色底上更亲和，也更容易与"粮"建立联想。

主色取 `#C8612F` 而非更亮的 `#E8834A`，是因为**白字压在按钮上需要 4.5:1 对比度**。`#E8834A` 对白字只有约 3.0:1，不达标；`#C8612F` 约 4.6:1。亮色 `#E0703C` 保留给图标与描边等不承载文字的位置。

### 2.3 风扇为什么改造成「料仓干燥」

原代码里 `FAN` 只是一个手动开关，UI 上叫"风扇"，没有任何业务含义。改为「料仓干燥」后：

- 与已有的 AHT20 湿度传感器形成闭环：湿度 > 阈值 → 自动开启 → 回落到阈值-5% → 自动停止。回差 5% 是为了避免在阈值附近反复启停。
- 答辩时可以讲完整的**感知—决策—执行**链路，而不是"我做了个开关"。
- **协议层零改动**：云端仍是 `CMD` 服务的 `FAN` 参数，RK2206 与 STM32 一行不改。这纯粹是 App 侧语义重命名。

### 2.4 为什么默认走演示数据

真实产品模型只有 `temp` / `humi` / `bmp` 三个属性，没有料桶重量、没有水位、没有喂食份数。如果只接真实数据，第一屏全是 `--` 和报错，UI 无法验证也无法答辩。

所以做了 `PetFeederRepository` 抽象，两个实现：

- `DemoRepository`：本地模拟，可切换 4 种场景（正常 / 余粮不足 / 水位偏低 / 设备离线），喂食会真实扣减余量，开干燥会让湿度下降。
- `CloudRepository`：包装现有 `IamAuth` + `IotdaApi`，只做适配。

真实模式下，重量与水位显式为 `null`，界面显示「未接入」而不是假数字。**这是刻意的诚实设计**——答辩被追问"这个 68% 哪来的"时不会露馅。

### 2.5 为什么定时计划是"本地执行"

云端产品模型没有"定时"服务，设备端也不存计划。App 用一个 20 秒周期的前台定时器匹配计划时间并下发，界面上明确标注「计划由 App 本地执行，需要保持 App 在后台运行」。

不虚构设备能力，是这条的底线。

### 2.6 真实模式下喂食按钮为什么是禁用状态

`CloudRepository.feed()` 直接抛 `UnsupportedAction`，界面显示：

> 云端产品模型只定义了 CMD 的 FAN 参数，没有喂食份数参数。在控制台为 CMD 增加 n（份数）参数后，把 CloudRepository.feed 指向该参数即可启用。

没有把喂食偷偷映射到 `FAN` 参数，因为那会导致"点干燥 → 猫粮掉出来"这种真实事故。

---

## 3. 设计系统

全部 token 定义在 `lib/theme/tokens.dart`，主题组装在 `lib/theme/app_theme.dart`。**页面里不允许出现硬编码颜色**，一律从 `Theme.of(context).colorScheme` 取。

### 3.1 色板

**暖橙（主色）**

| Token | 值 | 用途 |
|---|---|---|
| `ember900` | `#6B3113` | 深色文字/投影基色 |
| `ember700` | `#A34C22` | 强调文字 |
| `ember600` | `#C8612F` | **主色**，按钮底、进度环 |
| `ember500` | `#E0703C` | 图标、次级强调 |
| `ember300` | `#F2A47C` | 装饰 |
| `ember200` | `#F8C6AA` | 装饰 |
| `ember100` | `#FBE3D4` | 主色容器 |
| `ember50` | `#FDF2EA` | 渐变起点 |

**水绿（辅助色，用于水位/湿度/干燥）**

| Token | 值 |
|---|---|
| `sage700` | `#3F6650` |
| `sage600` | `#5B8C6E` |
| `sage500` | `#7BA98C` |
| `sage200` | `#C9DED1` |
| `sage100` | `#E4EFE7` |
| `sage50` | `#F1F7F3` |

**蜂蜜黄（气压/告警）**：`honey600 #B5822B`、`honey500 #D6A044`、`honey100 #FAEDD2`

**中性暖色**

| Token | 值 | 用途 |
|---|---|---|
| `cream` | `#FDF8F3` | 页面底色 |
| `creamDeep` | `#F7EEE4` | 输入框底色 |
| `paper` | `#FFFDFB` | 卡片 |
| `ink` | `#2E2620` | 主文字 |
| `inkSoft` | `#5C4E44` | 次级文字 |
| `inkMuted` | `#8B796C` | 辅助文字 |
| `inkFaint` | `#B6A597` | 占位 |
| `hairline` | `#EDE0D2` | 分隔线 |

**语义色**：`danger #B3452F` / `dangerBg #FBE6E1`；`warning #9A6A16` / `warningBg #FBEFD6`；`success #3F6650` / `successBg #E4EFE7`

**深色主题**

| Token | 值 |
|---|---|
| `nightCanvas` | `#15100D` |
| `nightSurface` | `#1D1613` |
| `nightCard` | `#241C17` |
| `nightCardHigh` | `#2C231D` |
| `nightHairline` | `#3A2E26` |
| `nightInk` | `#F4EBE3` |
| `nightInkMuted` | `#9C8B7D` |
| `nightEmber` | `#F0A070` |
| `nightSage` | `#8FBFA3` |

深色不是纯黑，是深咖偏暖；主色提亮到 `#F0A070` 以在暗底上保持可读。

### 3.2 字阶

字体族 `NotoSansSC`，数值统一带 `FontFeature.tabularFigures()`（等宽数字），刷新时不左右抖动。

| 样式 | 字号 | 字重 | 行高 |
|---|---|---|---|
| displayLarge | 46 | 600 | 1.05 |
| displayMedium | 36 | 600 | 1.08 |
| displaySmall | 30 | 600 | 1.1 |
| headlineLarge | 26 | 600 | 1.2 |
| headlineMedium | 22 | 600 | 1.25 |
| headlineSmall | 20 | 600 | 1.3 |
| titleLarge | 17 | 600 | 1.35 |
| titleMedium | 15 | 600 | 1.4 |
| titleSmall | 13.5 | 600 | 1.4 |
| bodyLarge | 15 | 400 | 1.6 |
| bodyMedium | 14 | 400 | 1.6 |
| bodySmall | 12.5 | 400 | 1.55 |
| labelLarge | 14.5 | 600 | 1.3 |
| labelMedium | 12.5 | 500 | 1.3 |
| labelSmall | 11.5 | 500 | 1.3 |

### 3.3 间距 / 圆角 / 动效

- 间距阶梯：`2 / 4 / 8 / 12 / 16 / 20 / 24 / 32`，页面左右边距 `20`
- 圆角：`sm 10`、`md 14`、`lg 20`（卡片）、`xl 26`（主视觉卡、弹窗）、`pill 999`
- 动效：`fast 160ms`、`base 260ms`、`slow 420ms`、`ring 900ms`；主曲线 `easeOutCubic`

### 3.4 业务常量（`FeedSpec`）

| 常量 | 值 | 说明 |
|---|---|---|
| 每份重量 | 10 g | 份数 → 克数换算 |
| 满仓容量 | 2000 g | 进度环刻度基准 |
| 单次份数 | 1 ~ 10 份 | 步进器边界 |
| 低料阈值 | 15% | 触发「余粮不足」提示 |
| 低水阈值 | 20% | 触发「水位偏低」提示 |
| 干燥阈值 | 默认 60%，可调 45%~80% | 自动干燥启动点 |

---

## 4. 信息架构

```
ShellPage（悬浮胶囊导航）
├── 首页 HomePage
│   ├── 问候头（时段问候 + 宠物名 + 今日已喂次数/克数 + 在线徽标）
│   ├── 主视觉卡：余量双环（外环料桶 / 内环水位 / 中心百分比+克数+可喂份数）
│   ├── 环境指标 2×2（温度 / 湿度 / 气压 / 今日喂食）
│   ├── 下次喂食卡（时间 + 份数 + 倒计时，点击跳喂食页）
│   └── 料仓干燥卡（状态 + 开关）
├── 喂食 FeedPage
│   ├── 手动投喂（份数步进器 + 立即喂食 + 下发结果说明）
│   ├── 定时计划（列表 + 新建/编辑底部弹窗 + 开关）
│   └── 设备控制（料仓干燥开关 + 自动模式 + 阈值滑杆）
├── 记录 RecordsPage
│   ├── 温湿度趋势（fl_chart 双线，可拖动查看数值）
│   ├── 筛选（全部 / 喂食 / 告警）
│   └── 事件时间线（按天分组）
└── 我的 ProfilePage
    ├── 设备卡（名称/型号/固件/在线/最后上报/数据源/计划数）
    ├── 宠物卡 → PetProfilePage
    ├── 本周概览（喂食次数 / 消耗克数 / 告警次数）
    └── 设置组（接入设置 / 演示模式 / 演示场景 / 诊断日志）
```

二级页面：`SettingsPage`（接入设置）、`PetProfilePage`（宠物档案）、`DiagnosticsPage`（诊断）。

---

## 5. 代码结构

```
lib/
├── main.dart                 165  入口、启动引导、AppScope（InheritedNotifier）、启动页
├── config.dart                42  产品模型字段（未改动）
├── dev_defaults.dart          51  默认凭据模板（未改动）
├── theme/
│   ├── tokens.dart           140  色板 / 间距 / 圆角 / 动效 / 字族 / FeedSpec
│   └── app_theme.dart        304  浅色+深色 ThemeData 组装
├── models/
│   ├── credentials.dart      107  （未改动）
│   ├── device_status.dart     51  （未改动）
│   ├── shadow_snapshot.dart  111  （未改动）
│   ├── device_snapshot.dart   83  界面用快照，区分"有值/无能力"
│   ├── feeding_plan.dart     108  定时计划 + JSON 序列化
│   ├── feed_event.dart       116  事件 + EventKind 枚举
│   └── sensor_sample.dart     12  温湿度采样点
├── data/
│   ├── repository.dart        31  抽象接口 + UnsupportedAction
│   ├── demo_repository.dart  152  演示数据源（4 场景 + 24h 历史生成）
│   ├── cloud_repository.dart 103  真实数据源（适配 IamAuth/IotdaApi）
│   └── local_store.dart      102  shared_preferences 持久化
├── state/
│   └── app_state.dart        551  ChangeNotifier：状态、动作、自动干燥、计划调度
├── utils/
│   └── format.dart            90  数值/时间/问候语/月龄格式化
├── widgets/
│   ├── ring_gauge.dart       209  余量双环（CustomPainter + 刻度 + 动画）
│   ├── trend_chart.dart      203  fl_chart 双线趋势图
│   ├── soft_card.dart        144  SoftCard / PressScale / SectionHeader
│   ├── portion_stepper.dart  141  份数步进器
│   ├── status_pill.dart      125  状态徽标（含呼吸点）
│   ├── timeline_tile.dart    121  时间线节点
│   ├── setting_tile.dart     112  设置行 + 分组
│   ├── metric_tile.dart      111  环境指标卡
│   ├── plan_tile.dart         90  定时计划行
│   └── empty_state.dart       70  空状态
└── pages/
    ├── shell_page.dart       199  底部悬浮胶囊导航
    ├── home_page.dart        598
    ├── feed_page.dart        603
    ├── records_page.dart     277
    ├── profile_page.dart     469
    ├── settings_page.dart    445  接入设置（逻辑沿用，版式重做）
    ├── pet_profile_page.dart 210
    └── diagnostics_page.dart 178
```

### 5.1 状态流转

```
main.dart
  └─ _Bootstrap：LocalStore.open() → CredentialStore().load() → AppState(store, credentials) → init()
       └─ AppScope(InheritedNotifier<AppState>)
            └─ ShellPage → 四个页面
                 ├─ AppScope.of(context)    建立依赖，状态变化自动重建
                 └─ AppScope.read(context)  回调里调用方法，不建立依赖
```

`AppState` 关键方法：

| 方法 | 作用 |
|---|---|
| `refresh()` | 拉一次快照，追加历史采样，触发自动干燥判定与告警检查 |
| `feed(portions)` | 下发投喂，写事件，刷新快照 |
| `setDry(bool)` / `setAutoDry(bool)` / `setDryThreshold(double)` | 干燥控制 |
| `addPlan / updatePlan / deletePlan / togglePlan` | 计划增删改，落盘 |
| `setDemoMode(bool)` / `setScenario(DemoScenario)` | 数据源切换 |
| `upcoming` | 计算下一次计划喂食时间（未来 7 天内最近一条） |
| `todayFeedCount` / `weeklyStats` | 统计派生值 |

自动干燥判定（`_evaluateAutoDry`）：`humi > threshold` 且未开启 → 开；`humi < threshold - 5` 且已开启 → 关。

---

## 6. 依赖与素材来源

### 6.1 依赖清单（锁定版本）

| 包 | 版本 | 用途 |
|---|---|---|
| `material_ui` | 1.11.1 | **注意**：本工程用 `package:material_ui/material_ui.dart`，不是 `flutter/material.dart` |
| `fl_chart` | 1.3.2 | 记录页趋势图 |
| `shared_preferences` | 2.5.6 | 计划/记录/偏好持久化 |
| `flutter_secure_storage` | 11.2.0 | 华为云凭据加密存储（原有） |
| `http` | 1.6.0 | IoTDA 接口（原有） |
| `cupertino_icons` | 1.0.9 | 模板自带 |
| `flutter_lints` | 6.0.0 | 静态检查规则 |

### 6.2 字体

- **来源**：Google Fonts 官方仓库 `google/fonts` → `ofl/notosanssc/NotoSansSC[wght].ttf`（可变字体，17.7 MB 原始文件）
- **授权**：SIL Open Font License 1.1，可商用、可再分发
- **处理**：用 `fonttools` 的 `varLib.instancer` 拆出 400/500/600/700 四个静态字重，再用 `pyftsubset` 子集化
- **子集范围**：GB2312 全字符集（6763 汉字）+ ASCII + 中文标点 + 单位符号（℃ % hPa g 等）+ 圈码数字，共 **7549 字符**
- **产物**：`assets/fonts/NotoSansSC-{400,500,600,700}.ttf`，每个 2.32 MB，合计 **9.3 MB**
- **子集脚本**：`D:\dev\_fontbuild\subset_font.py`（如需增字，改脚本重跑，再覆盖 assets）

### 6.3 图标

- 当前使用 **Material Symbols / Material Icons Rounded**（Flutter 内置，Apache-2.0），全部取 `_rounded` 变体保持笔画一致。
- **为什么没引入第三方图标集**：评估过 Lucide（`lucide_icons_flutter` 4.0.5，ISC）与 Phosphor（`phosphor_flutter` 2.1.0，MIT），它们的笔画更硬、几何感更强，与"温暖圆润"的方向不一致；混用两套图标反而破坏一致性。Material Rounded 的圆头笔画更贴合本设计。
- **如需换成 Lucide**：`flutter pub add lucide_icons_flutter`，然后把各页 `Icons.xxx_rounded` 替换为 `LucideIcons.xxx`，其余不动。约 40 处替换。

### 6.4 参考过的开源项目与 skill 仓库

以下是设计阶段的调研对象，**只做了阅读参考，未安装、未引入依赖**：

| 地址 | 类型 | 参考点 |
|---|---|---|
| https://github.com/flutter/agent-plugins | Flutter 官方 agent skills 集合 | 其中 `flutter-build-responsive-layout`（响应式布局）、`flutter-fix-layout-issues`（溢出修复）、`flutter-add-widget-preview`（组件预览）三个 skill 的方法论 |
| https://github.com/bingal/iconify-skill | AI agent skill | 从 Iconify 32K+ 图标库检索 SVG 的思路，用于选型比对 |
| https://github.com/fluttergems/awesome-open-source-flutter-apps | 开源 Flutter App 索引 | 找同类型设备控制类 App 的信息架构参照 |
| https://pub.dev/packages/shadcn_ui | Flutter 设计系统 | 参考其"token 集中定义 + 组件只取 token"的组织方式 |
| https://pub.dev/packages/lucide_icons_flutter | 图标包 | 备选图标集 |
| https://pub.dev/packages/phosphor_flutter | 图标包 | 备选图标集 |
| https://github.com/google/fonts | 字体仓库 | Noto Sans SC 来源 |
| https://fonts.google.com/noto/specimen/Noto+Sans+SC | 字体样张 | 字重搭配参考 |

同类产品设计参照（非开源，仅作视觉参考）：小佩 PETKIT、小米米家、涂鸦智能的设备详情页。

---

## 7. 环境与构建

### 7.1 本机环境

| 项 | 值 |
|---|---|
| Flutter | 3.50.0 stable（`D:\dev\flutter`） |
| Dart | 3.14.0 |
| JDK | Temurin 21.0.13（`D:\dev\jdk21`） |
| Android SDK | `D:\dev\android-sdk` |
| Gradle | 9.5.0，`GRADLE_USER_HOME=D:\dev\gradle-home` |
| pub 缓存 | `D:\dev\pub-cache` |
| 真机 | 23049RAD8C（1080×2400，adb 序列号 `64cf92b0`） |

### 7.2 已踩过的坑：Kotlin 增量编译跨盘符崩溃

**现象**：

```
Execution failed for task ':shared_preferences_android:compileDebugKotlin'
Could not close incremental caches ...
Caused by: IllegalArgumentException: this and base files have different roots:
D:\dev\pub-cache\...\LegacySharedPreferencesPlugin.kt
and C:\Users\brainco\Desktop\pet_feeder\pet_feeder_flutter_app\android
```

**根因**：Kotlin 增量编译要为每个源文件计算"相对项目根的路径"，pub 缓存在 D 盘、工程在 C 盘，`File.relativeTo` 跨盘符无法计算。

**已采用的修复**：`android/gradle.properties` 中加 `kotlin.incremental=false`（已附注释说明）。代价是 Kotlin 侧编译慢十几秒，Dart 热重载不受影响。

**根治方案（未采用）**：把 `PUB_CACHE` 迁到 C 盘，源文件与缓存同盘即可保留增量编译，但需重新下载全部依赖。

### 7.3 常用命令

```bash
export ANDROID_SDK_ROOT=/d/dev/android-sdk
export GRADLE_USER_HOME=/d/dev/gradle-home
export JAVA_HOME=/d/dev/jdk21

flutter analyze                    # 静态检查，当前零问题
flutter run -d 64cf92b0            # 真机调试
flutter build apk --debug          # 调试包，约 219 MB
flutter build apk --release --split-per-abi   # 出包，单架构约 20~25 MB
```

---

## 8. 已知限制

| 限制 | 影响 | 处理方式 |
|---|---|---|
| 云端产品模型只有 `temp/humi/bmp` + `FAN` | 真实模式下无料桶重量、水位、喂食份数 | UI 显示「未接入」，不用假数据 |
| 真实模式喂食按钮禁用 | 无法在真机演示"投喂" | 需在 IoTDA 控制台为 `CMD` 增加 `n` 参数，再改 `CloudRepository.feed` |
| 定时计划由 App 前台定时器执行 | App 被杀后计划不生效 | UI 已明示；长期应下沉到设备端 |
| 字体占 9.3 MB | 增大安装包 | 如需瘦身，可只保留 400/600 两档（约 4.6 MB） |
| 趋势图数据源 | 真实模式下只有 App 运行期间的采样 | 后续可接 IoTDA 历史数据接口 |
| `kotlin.incremental=false` | Kotlin 编译略慢 | 见 7.2 |

---

## 9. 后续待办

按优先级：

1. **真机逐页校对**：重点看首页圆环比例、喂食页步进器、记录页曲线绘制、深色模式对比度。
2. **接真实喂食命令**：控制台加 `n` 参数 → 改 `CloudRepository.feed()` → 打开 `supportsFeeding`。
3. **设备名可编辑**：`AppState.setDeviceName` 已就绪，缺一个编辑入口。
4. **宠物头像**：当前用名字首字做圆形占位，可换成图片选择器。
5. **启动页品牌化**：现为通用图标，可换成喂食机剪影。
6. **字体瘦身**：确认不出现生僻字后，把子集收到 400/600 两档。

---

## 10. 修改入口速查

| 想改什么 | 改哪里 |
|---|---|
| 主色、辅助色、语义色 | `lib/theme/tokens.dart` → `AppPalette` |
| 字号阶梯、字重 | `lib/theme/app_theme.dart` → `_textTheme` |
| 卡片圆角、投影强度 | `lib/widgets/soft_card.dart` + `AppRadius` |
| 全局按钮/输入框样式 | `lib/theme/app_theme.dart` → `_build` |
| 份量口径（多少克一份） | `lib/theme/tokens.dart` → `FeedSpec` |
| 首页布局 | `lib/pages/home_page.dart`（`_HeroCard` 是主视觉） |
| 底部导航项 | `lib/pages/shell_page.dart` → `_items` |
| 演示数据行为 | `lib/data/demo_repository.dart` |
| 自动干燥逻辑 | `lib/state/app_state.dart` → `_evaluateAutoDry` |
| 计划调度周期 | `lib/state/app_state.dart` → `_startTicker`（默认 20 秒） |
| 真实接口适配 | `lib/data/cloud_repository.dart` |

---

## 11. 设计约束（改版时请遵守）

1. **不硬编码颜色**：一律走 `colorScheme` 或 `AppPalette`，否则深色模式必漏。
2. **数字用等宽**：任何会刷新的数值加 `FontFeature.tabularFigures()`。
3. **不虚构数据**：没有数据源就显示「未接入」，不要填假数字。
4. **不虚构能力**：设备做不到的事（离线计划、份数控制）要在 UI 上明说。
5. **间距只用阶梯值**：`2/4/8/12/16/20/24/32`，不要出现 13、17 这类数字。
6. **图标统一 `_rounded`**：不要混入 filled 或 outlined 变体。
7. **底部留白 110**：所有 Tab 页 `ListView` 底部内边距固定 110，避免被悬浮导航遮挡。
