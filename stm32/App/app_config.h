#ifndef __APP_CONFIG_H
#define __APP_CONFIG_H

#include "stm32f1xx_hal.h"

/*=====================================================================================
 *  app_config.h  --  所有可以调的参数都在这里
 *
 *  说明：
 *   1) 本文件全部是可调宏，改完直接重新编译即可，不需要动其他文件；
 *   2) 标注为"软件自初始化"的引脚，即使 CubeMX 里没有配置，初始化代码也会自己设置，
 *      用 CubeMX 重新生成代码不影响功能（详见 README）；
 *   3) WiFi 与 UDP 目标地址属于本机私有参数，不写在本文件里，
 *      请放到同目录的 app_net_local.h（已被 .gitignore 忽略）。
 *===================================================================================*/

/*--------------------------- 1. 采集周期（毫秒） -----------------------------------*/

/* 温湿度 AHT20：默认 2 秒 */
#define APP_PERIOD_ENV_MS               2000u

/* 大气压 BMP280：默认 2 秒。
   它与温湿度挂在同一根 I2C 总线上，同步采集更省事；若想让屏幕上的气压 10 秒才变一次，
   把这里改成 10000u 即可（显示仍按 APP_PERIOD_DISPLAY_MS 刷新）。 */
#define APP_PERIOD_PRESS_MS             2000u

/* 称重 HX711：0.3 秒 = 300 毫秒（改这个值即可改采样率） */
#define APP_PERIOD_WEIGHT_MS            300u

/* 水位：0.3 秒 = 300 毫秒 */
#define APP_PERIOD_WATER_MS             300u

/* OLED 刷新周期：250 毫秒（只刷新数值有变化的行，避免整屏闪烁） */
#define APP_PERIOD_DISPLAY_MS           250u

/*--------------------------- 2. 引脚分配 ------------------------------------------*/

/* I2C：与 OLED 共用同一组 I2C 引脚，PB6 = SCL，PB7 = SDA */
#define APP_I2C_SCL_PORT                GPIOB
#define APP_I2C_SCL_PIN                 GPIO_PIN_6
#define APP_I2C_SDA_PORT                GPIOB
#define APP_I2C_SDA_PIN                 GPIO_PIN_7

/* HX711：SCK 推挽输出，DOUT 上拉输入。
   PB12 / PB13 在 STM32F103 上是 5V 兼容（FT）引脚，HX711 用 5V 供电时 DOUT 输出 0~5V
   也能安全接入；PA0~PA7 / PB0 / PB1 这几个脚不兼容 5V。
   注意：原位是 PB10/PB11，已被 USART3（ESP8266）占用，所以挪到这里。 */
#define APP_HX711_SCK_PORT              GPIOB
#define APP_HX711_SCK_PIN               GPIO_PIN_12
#define APP_HX711_DOUT_PORT             GPIOB
#define APP_HX711_DOUT_PIN              GPIO_PIN_13

/* 水位传感器 AO -> PA0 = ADC1_IN0，模拟输入，只能 3.3V（水位模块用 3.3V 供电） */
#define APP_WATER_ADC                   ADC1
#define APP_WATER_ADC_CHANNEL           ADC_CHANNEL_0
#define APP_WATER_GPIO_PORT             GPIOA
#define APP_WATER_GPIO_PIN              GPIO_PIN_0

/*--------------------------- 3. HX711 标定 ----------------------------------------*/

/* 标定系数：1 克对应多少个 ADC 计数（counts per gram）。
   默认 430 是按"5kg 量程、1mV/V 灵敏度、5V 供电、增益 128"算出来的经验值；
   没有砝码时的标定办法（不影响编译，关键是改这个数）：
      1. 拿已知重量的东西放上去，比如一袋 500g 的米、1L 水 = 1000g；
      2. 记下 OLED 显示的克数 G_show；
      3. 新系数 = 原系数 * G_show / G_real；
         例：实际 1000g，显示 630g，则新系数 = 430 * 630 / 1000 = 271；
      4. 改这一行，重新编译。
   记忆口诀：新系数 = 原系数 * 显示值 / 真实值。 */
#define APP_HX711_COUNTS_PER_GRAM       430.0f

/* 上电自动去皮：1 = 启动时以当前重量为零点（猫碗空着时上电），0 = 不去皮 */
#define APP_HX711_TARE_ON_BOOT          1

/* 去皮采样次数：HX711 每秒约 10 个数据，10 次约 1 秒 */
#define APP_HX711_TARE_SAMPLES          10

/* 一阶低通滤波系数（0.0~1.0）：越小越平滑、响应越迟钝；1.0 表示不做滤波 */
#define APP_HX711_FILTER_ALPHA          0.35f

/* 直接显示原始 ADC 计数（调试用）：1 = 显示原始值，0 = 显示克数 */
#define APP_HX711_SHOW_RAW              0

/* 等待 HX711 数据就绪的超时（毫秒），超时判为传感器故障 */
#define APP_HX711_TIMEOUT_MS            150u

/* 重量上限（克）：超过该值视为异常（未接传感器/超量程），显示时不再更新 */
#define APP_HX711_MAX_GRAM              20000

/*--------------------------- 4. 水位标定 ------------------------------------------*/

/* 空水位：探头完全离开水面时的 ADC 平均值（对应 0%） */
#define APP_WATER_ADC_DRY               300

/* 满水位：探头完全浸没时的 ADC 平均值（对应 100%）。
   注意自来水约 2000~2600，水质不同、供电波动都会让数值偏移。
   标定方法：探头离开水面一次记下 DRY，完全浸入水中一次记下 WET。 */
#define APP_WATER_ADC_WET               2200

/* 每次取多少个 ADC 值求平均（1~32） */
#define APP_WATER_ADC_SAMPLES           16u

/* 在百分比后面附带原始 ADC 值（便于标定）：1 = 显示 "Lv:62% 1842"，0 = 只显示 "Lv:62%" */
#define APP_WATER_SHOW_RAW              0

/*--------------------------- 5. 传感器地址 ----------------------------------------*/

/* AHT20 固定地址 0x38（7 位地址） */
#define APP_AHT20_ADDR                  0x38

/* BMP280 地址由 SDO 引脚决定：接 GND = 0x76，接 VCC = 0x77。
   代码会自动扫描这两个地址，一般不用改。 */
#define APP_BMP280_ADDR_PRIMARY         0x76
#define APP_BMP280_ADDR_SECONDARY       0x77

/*--------------------------- 6. 任务栈大小（字节） --------------------------------*/

/* 静态分配的栈，占用 FreeRTOS 堆；调大后再看剩余堆是否够用 */
#define APP_STACK_ENV_BYTES             1024u
#define APP_STACK_FAST_BYTES            1024u
#define APP_STACK_DISPLAY_BYTES         1536u
#define APP_STACK_NET_BYTES             2048u

/*--------------------------- 7. 网络（ESP8266-01S + UDP / 有线 UART） ---------------*/

/* 板间通信模式切换：
 *   APP_LINK_ESP8266 = 原 ESP8266-01S（AT 固件）+ UDP 方案
 *   APP_LINK_UART    = STM32 USART3 直连 RK2206 EUART0_M0，JSON + CRC8 行帧 */
#define APP_LINK_ESP8266                1
#define APP_LINK_UART                   2
#define APP_LINK_MODE                   APP_LINK_UART
#define APP_LINK_UART_BAUD              38400u
#define APP_LINK_UART_OFFLINE_MS        5000u

/* 网络功能总开关：0 = 完全不初始化网络任务（回到纯本地采集） */
#define APP_NET_ENABLE                  1

/* ESP8266 挂在 USART3：PB10 = TX（接 ESP 的 RX），PB11 = RX（接 ESP 的 TX） */
#define APP_NET_UART_BAUD               115200u

/* ---- 本机私有参数：WiFi 与 UDP 目标地址 ----
 *
 * 默认直接把下面几行的占位符改成你自己的值即可（改完记得别提交，见 README）。
 *
 * 想保持本文件干净的话，也可以把真值写到同目录的 app_net_local.h
 * （该文件已被 .gitignore 忽略），然后在 Keil 的
 * Options for Target -> C/C++ -> Define 里加上 APP_NET_LOCAL 让它生效。
 *
 * 注意：ARMCC 5 不支持 __has_include，所以这里只能用宏开关判断，
 * 不定义 APP_NET_LOCAL 时一律走下面的占位符，工程照样能编译。
 */
#ifdef APP_NET_LOCAL
#include "app_net_local.h"
#endif

/* 手机热点信息：SSID 区分大小写，密码至少 8 位（WPA2） */
#ifndef APP_WIFI_SSID
#define APP_WIFI_SSID                   "YOUR_WIFI_SSID"
#endif

#ifndef APP_WIFI_PASSWORD
#define APP_WIFI_PASSWORD               "YOUR_WIFI_PASSWORD"
#endif

/* UDP 目标：运行 Python 后台脚本那台机器的 IP + 端口。
   手机热点下通常是 192.168.137.1（Windows 热点）或 192.168.43.x（安卓热点），
   在电脑上执行 ipconfig，看"无线局域网适配器 WLAN"的 IPv4 地址。 */
#ifndef APP_UDP_TARGET_IP
#define APP_UDP_TARGET_IP               "192.168.1.100"
#endif

#ifndef APP_UDP_TARGET_PORT
#define APP_UDP_TARGET_PORT             6666
#endif

/* 本机 UDP 监听端口（接收 RK2206 下发命令用） */
#define APP_UDP_LOCAL_PORT              8888

/* 上传周期（毫秒）：1 秒一帧，与采集周期解耦，取的是"最新值快照" */
#define APP_NET_UPLOAD_MS               1000u

/* ESP 上电后等待就绪的时间（毫秒）：太小会掉第一个 AT 收不到 OK */
#define APP_NET_POWERON_WAIT_MS         1500u

/* 各阶段超时（毫秒）：连热点加入网络给 25 秒 */
#define APP_NET_AT_TIMEOUT_MS           500u
#define APP_NET_JOIN_TIMEOUT_MS         25000u
#define APP_NET_LINK_TIMEOUT_MS         5000u
#define APP_NET_SEND_TIMEOUT_MS         3000u

/*--------------------------- 8. 调试串口（USART1） --------------------------------*/

/* 调试口总开关：1 = 初始化 USART1(PA9)，打印 ESP8266 的工作过程；0 = 完全关闭 */
#define APP_DEBUG_UART_ENABLE           1

/* 调试口波特率：与 USB-TTL 串口助手选择同一个值 */
#define APP_DEBUG_UART_BAUD             115200u

#endif /* __APP_CONFIG_H */
