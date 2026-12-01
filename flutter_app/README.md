# flutter_app — 手机端 App

Flutter 客户端，直接调华为云 IoTDA 的应用侧 API（IAM 鉴权 → X-Auth-Token），
读取设备属性并展示，同时可以下发命令远程控制喂食机执行器，不经过 RK2206 中转。

## 功能

四个 Tab：

| Tab | 内容 |
|---|---|
| 首页 | 余量双环（外环料桶 / 内环水位）、环境指标（温度/湿度/气压/今日喂食）、下次喂食倒计时、料仓干燥状态 |
| 喂食 | 份数步进器 + 立即喂食、定时计划增删改与开关、料仓干燥控制（手动 + 自动阈值） |
| 记录 | 24 小时温湿度趋势曲线（可拖动查看）、事件时间线（按天分组、可筛选） |
| 我的 | 设备信息、宠物档案、本周概览、接入设置、演示模式、诊断日志 |

其他能力：

- **料仓干燥自动化**：湿度高于阈值自动开启，低于阈值 5 个百分点自动停止（回差避免反复启停）
- **接入设置**：填写华为云 IAM 账号、设备 ID、实例域名，保存后加密存进系统 Keystore
- **凭据自动续期**：Token 距过期不足 10 分钟时主动重新鉴权
- **演示模式**：默认开启，用本地模拟数据展示全部界面状态（正常 / 余粮不足 / 水位偏低 / 设备离线），无需配置凭据即可运行
- **本地持久化**：定时计划、喂食记录、宠物档案、偏好设置存本机

## 环境

- Flutter 3.50（`environment: sdk ^3.14.0`）
- 依赖：`material_ui`、`http`、`flutter_secure_storage`、`shared_preferences`、`fl_chart`

```bash
flutter pub get
flutter run
```

首次启动进入演示模式，可以直接看到完整界面。要用真实设备，在「我的 → 接入设置」填：

| 字段 | 取值位置 |
|---|---|
| IAM 域名 / 用户名 / 密码 | 华为云「我的凭证 → API 凭证」 |
| 设备 ID | IoTDA 控制台 → 设备详情 |
| 应用侧域名 | 独立实例为 `{实例ID}.st1.iotda-app.{region}.myhuaweicloud.com` |

密码只存在本机 Keystore，不写进代码，也不随仓库分发。

## 产品模型

App 里的字段名必须和云平台产品模型完全一致，定义集中在 `lib/config.dart`：

- 服务 ID：`data`
- 属性：`humi`、`temp`、`bmp`
- 命令：`CMD`，参数 `FAN`

改产品模型时同步改 `config.dart` 即可。

### 真实模式的已知限制

云端产品模型目前只有上面三个属性，**没有料桶重量、水位、喂食份数**。因此：

- 余量环与水位在真实模式下显示「未接入」，不显示假数据
- 「立即喂食」按钮在真实模式下禁用，提示需在控制台为 `CMD` 增加 `n`（份数）参数
- 定时计划由 App 前台定时器执行，App 被杀后不生效（设备端暂不存计划）

`FAN` 参数在 App 侧语义为「料仓干燥」，协议层未做任何改动。

## 代码结构

```
lib/
├── main.dart                 入口、启动引导、AppScope 状态注入
├── config.dart               云平台参数与产品模型字段名（非敏感）
├── dev_defaults.dart         默认凭据模板（只有占位符）
├── theme/
│   ├── tokens.dart           色板 / 间距 / 圆角 / 动效 / 份量常量
│   └── app_theme.dart        浅色 + 深色 ThemeData
├── models/                   credentials / device_status / shadow_snapshot
│                             device_snapshot / feeding_plan / feed_event / sensor_sample
├── data/
│   ├── repository.dart       数据源抽象接口
│   ├── demo_repository.dart  演示数据源（4 场景）
│   ├── cloud_repository.dart 真实数据源（适配 services/）
│   └── local_store.dart      shared_preferences 持久化
├── state/
│   └── app_state.dart        全局状态、自动干燥、计划调度
├── utils/
│   └── format.dart           数值与时间格式化
├── widgets/                  双环 / 趋势图 / 卡片 / 步进器 / 时间线 等 10 个组件
├── pages/                    shell / home / feed / records / profile
│                             settings / pet_profile / diagnostics
└── services/
    ├── iam_auth.dart          IAM 换 Token
    ├── iotda_api.dart         属性查询与命令下发
    ├── credential_store.dart  Keystore 读写
    ├── endpoint_resolver.dart 域名推导
    └── api_exception.dart     错误封装
```

UI 设计决策、色板、字阶、素材来源与后续修改入口见 [`docs/UI-HANDOFF.md`](docs/UI-HANDOFF.md)。

## 构建注意

`android/gradle.properties` 里设置了 `kotlin.incremental=false`。
原因是 pub 缓存与工程不在同一盘符时，Kotlin 增量编译计算相对路径会抛
`IllegalArgumentException: this and base files have different roots`，导致
`:xxx:compileDebugKotlin` 失败。代价是 Kotlin 侧编译慢十几秒，Dart 热重载不受影响。

字体 `assets/fonts/` 为 Noto Sans SC 子集化产物（4 字重，共约 9.3 MB）。

## 备注

- 命令超时设为 35 秒：平台同步命令实测约 20 秒才返回，客户端先超时会把"设备未回执"误报成网络异常。
- 独立实例需要 `Instance-Id` 请求头，共享实例不要带（带了会返回 403 IOTDA.000021）。
