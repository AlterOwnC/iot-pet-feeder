#ifndef __APP_NET_H
#define __APP_NET_H

#include "app_config.h"

/*=====================================================================================
 *  app_net.h  --  板间通信任务（ESP8266 + UDP / 有线 USART3 + UART 行帧）
 *
 *  由 APP_LINK_MODE 选择具体实现，对外接口保持不变：
 *
 *  1) APP_LINK_ESP8266（原方案，完整保留）
 *     ESP8266-01S（AT 固件）通过 USART3 以 115200 8N1 连接，UDP 上报紧凑 JSON：
 *       {"v":1,"seq":12,"temp":253,"humi":602,"press":10132,"weight":1234,"water":62}
 *     连接流程：AT -> ATE0 -> AT+CWMODE=1 -> AT+CWJAP -> AT+CIPMUX=0
 *               -> AT+CIPSTART(UDP) -> 每 1 秒 CIPSEND -> 等 '>' -> 发数据 -> 等 SEND OK
 *     下行通过 +IPD 帧解析后交给 AppCmd_Parse。
 *
 *  2) APP_LINK_UART（有线方案）
 *     STM32 USART3（PB10=TX，PB11=RX）直连 RK2206 EUART0_M0（PB6=RX，PB7=TX），
 *     38400 8N1，无流控。
 *     帧格式：<JSON>*<HH>\n
 *       - <JSON> 为单行无空格紧凑 JSON，不含 '*'、'\r'、'\n'
 *       - <HH> 为 2 位大写十六进制 CRC-8（多项式 0x07，初值 0x00，MSB-first，仅覆盖 JSON）
 *       - 接收端忽略 '\r'，以 '\n' 作为行结束
 *     上行周期 1000ms；收到 RK2206 的 CRC 合法心跳或命令帧会刷新在线状态，
 *     超过 APP_LINK_UART_OFFLINE_MS（5000ms）未收到则判定离线。
 *===================================================================================*/

void    AppNet_CreateTask(void);

/* 1 = 链路在线；0 = 离线/重连中。
 * ESP8266 模式：上一条数据 SEND OK 后在线，发送失败即离线；
 * 有线 UART 模式：在 APP_LINK_UART_OFFLINE_MS 内收到 RK2206 合法帧/心跳时在线。 */
uint8_t AppNet_IsOnline(void);

#endif /* __APP_NET_H */
