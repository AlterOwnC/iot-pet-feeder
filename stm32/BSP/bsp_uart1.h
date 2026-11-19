#ifndef __BSP_UART1_H
#define __BSP_UART1_H

#include "app_config.h"

/*=====================================================================================
 *  bsp_uart1.h  --  USART1 调试串口（PA9 = TX，只发不收，115200 8N1）
 *
 *  用途：把 ESP8266 的 AT 交互过程和发送结果打到电脑串口助手，方便排查。
 *  只用 TX：PA9 接 USB-TTL 的 RX，GND 共地即可，不需要接 PA10。
 *
 *  和 bsp_uart3 一样用寄存器直配 —— 本工程没有编译 HAL 的 UART 模块，
 *  而且调试口必须在调度器启动前就能用，寄存器版最省事。
 *
 *  注意：所有日志字符串都用纯 ASCII。源码文件是 GBK，中文字符串里的某些
 *  字节可能正好是 0x5C（反斜杠），会被编译器当成转义序列，容易出坑。
 *===================================================================================*/

void BSP_UART1_Init(uint32_t baud);
void BSP_UART1_WriteString(const char *str);

/* 格式化输出（内部用 vsnprintf，单次最长 160 字节，超出截断）。
   未调用过 BSP_UART1_Init() 时直接返回，不会卡住调用者。 */
void BSP_UART1_Printf(const char *fmt, ...);

#endif /* __BSP_UART1_H */
