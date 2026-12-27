# rk2206 — 宠物喂食机主控（OpenHarmony / 通晓开发板）

跑在 RK2206 通晓开发板（OpenHarmony 3.0 LTS，liteos_m 内核）上的应用，承担三件事：

1. 通过 WiFi **UDP** 接收 STM32 上报的传感器数据帧；
2. 通过 **MQTT** 把数据上报华为云 IoTDA（周期 6 秒）；
3. 订阅云端命令，转成 UDP 指令下发给 STM32 驱动执行器。

另外负责在线判定：5 秒收不到 STM32 的数据帧就把设备标为离线。

## 目录结构

```
rk2206/
├── v1_pet_feeder/        应用源码，同步到 SDK 的 vendor/isoftstone/rk2206/samples/ 下
│   ├── BUILD.gn          静态库定义（pet_feeder）
│   ├── pet_feeder_main.c 入口：建任务、起 WiFi / UDP / MQTT
│   ├── include/
│   │   ├── pet_config.h  所有可调参数（端口、周期、栈大小、优先级）
│   │   ├── pet_secrets.h WiFi 与云凭据（占位符，真值放 pet_secrets_local.h）
│   │   ├── app_state.h   采集状态与互斥锁
│   │   ├── link_udp.h    UDP 收发
│   │   ├── cloud_mqtt.h  MQTT 上报与命令
│   │   └── net_wifi.h    WiFi 连接
│   └── src/              对应的 .c 实现
├── sdk_overlay/          必须同步改动的两个 SDK 文件，按真实路径镜像，直接覆盖即可
│   ├── device/rockchip/rk2206/sdk_liteos/Makefile
│   └── vendor/isoftstone/rk2206/samples/BUILD.gn
├── sync_to_sdk.ps1       一键把源码与 overlay 同步到本地 ../rk2206_sdk/（支持 -Pull 拉回）
└── build_docker.ps1      先同步源码，再启动 Docker 容器执行 python build.py
```

## 接入本地 SDK 与一键编译

将 OpenHarmony 3.0 LTS 完整 SDK 放在仓库根目录的 `rk2206_sdk/` 下（已在 `.gitignore` 中排除，不会上传 GitHub）。

日常开发只需修改 `rk2206/v1_pet_feeder/`，然后执行：

```powershell
# 仅同步代码 + sdk_overlay（以及本地 pet_secrets_local.h）到 ../rk2206_sdk
.\rk2206\sync_to_sdk.ps1

# 同步并直接通过 Docker 增量编译固件（传入 -Full 执行全量 hb build -f）
.\rk2206\build_docker.ps1
.\rk2206\build_docker.ps1 -Full

# 如需进入容器交互式终端手动操作
.\rk2206\build_docker.ps1 -Shell
```

> 如果直接在 `rk2206_sdk` 内改动了代码，可执行 `.\rk2206\sync_to_sdk.ps1 -Pull` 拉回到 `rk2206/` 再提交 Git。

如需手动接入其他路径的 SDK，核心仍是三步：

1. 把 `v1_pet_feeder/` 整个目录拷到 `<SDK>/vendor/isoftstone/rk2206/samples/`；
2. 用 `sdk_overlay/` 下的两个文件按相对路径覆盖 SDK 同名文件：
   - `Makefile`：`hardware_LIBS` 里把 `-liot_smart_home_example` 换成 `-lpet_feeder`（链接入口，漏了就编不进固件）；
   - `samples/BUILD.gn`：`features` 列表里启用 `./v1_pet_feeder:pet_feeder`；
3. 在 `v1_pet_feeder/include/` 下新建 `pet_secrets_local.h` 填写 WiFi 与华为云凭据。
   模板见 `pet_secrets.h` 顶部注释；不建这个文件也能编译通过，只是连不上热点和云平台。

## 手动 Docker 编译命令

SDK 的构建脚本把仓库路径写死为 `/home/openharmony`，建议在 Docker 里编：

```bash
docker run -it -v <SDK 路径>:/home/openharmony pet-feeder-rk2206:3.0

cd /home/openharmony
hb build -f
```

> 若在全新机器上使用原始官方镜像 `swr.cn-south-1.myhuaweicloud.com/openharmony-docker/docker_oh_mini:3.2`，首次需在容器内执行 `pip3 install build/lite` 安装 OpenHarmony 3.0 的 `hb` 工具。

产物：`out/rk2206/isoftstone-rk2206/images/Firmware.img`，用 RKDevTool 烧到开发板。

## 通信协议

**UDP 上行**（STM32 → RK2206:6666，单包不超过 256 字节）

```json
{"v":1,"seq":123,"temp":256,"humi":58,"press":1008,"weight":320,"water":64}
```

`v` 必须为 1；至少要有 3 个有效字段才算一帧，否则计入坏帧。

**UDP 下行**（RK2206 → STM32:8888）

```json
{"cmd":"feed","n":1,"id":7}
```

**MQTT**（华为云 IoTDA，1883 明文）

| 方向 | 主题 |
|---|---|
| 属性上报 | `$oc/devices/{device_id}/sys/properties/report` |
| 命令订阅 | `$oc/devices/{device_id}/sys/commands/#` |
| 命令响应 | `$oc/devices/{device_id}/sys/commands/response/request_id={id}` |

云侧下发命令的服务 ID 为 `CMD`，参数 `FAN`（沿用初版风扇项目的命名，实际驱动喂食机执行器）。

## 可调参数

全部集中在 `include/pet_config.h`：UDP 监听端口、离线判定阈值、上报周期、各任务栈大小与优先级、看门狗时长等。

> 注意 `CFG_CLOUD_STACK_SIZE` 不能小于 8KB —— paho 的调用栈较深，给小了会栈溢出。
