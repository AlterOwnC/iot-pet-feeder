#ifndef __BSP_UART3_H
#define __BSP_UART3_H

#include "app_config.h"

/*=====================================================================================
 *  bsp_uart3.h  --  USART3 驱动（PB10=TX / PB11=RX，接 ESP8266-01S）
 *
 *  为什么用寄存器而不是 HAL_UART：
 *  本工程没有编译 stm32f1xx_hal_uart.c，HAL_UART_MODULE_ENABLED 也是关的；
 *  打开它要改 stm32f1xx_hal_conf.h（在 USER CODE 区外，CubeMX 一生成就还原）。
 *  USART3 只需要"发字节 + 收字节"，用寄存器二十几行就够，而且不受 CubeMX 影响。
 *
 *  接收采用中断 + 环形缓冲，任务侧按字节取，取不到就 osDelay(1) 让出 CPU。
 *===================================================================================*/

void     BSP_UART3_Init(uint32_t baud);

/* 发送：成功返回 0；超时返回 1。会等到最后一个字节真正移出（TC 置位）才返回，
   这样紧接着发下一条 AT 指令不会被截断。 */
uint8_t  BSP_UART3_Write(const uint8_t *data, uint16_t len, uint32_t timeout_ms);
void     BSP_UART3_WriteString(const char *str);

/* 读一个字节：成功返回 0；超时返回 1 */
uint8_t  BSP_UART3_ReadByte(uint8_t *byte, uint32_t timeout_ms);

uint16_t BSP_UART3_Available(void);
void     BSP_UART3_Flush(void);

#endif /* __BSP_UART3_H */
