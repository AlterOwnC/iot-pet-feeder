#ifndef __APP_NET_H
#define __APP_NET_H

#include "app_config.h"

/*=====================================================================================
 *  app_net.h  --  ESP8266-01S（AT 固件）+ UDP 上传
 *
 *  数据帧（CSV，一包一帧，\r\n 结尾）：
 *      <序号>,<温度>,<湿度>,<大气压>,<重量>,<水位>\r\n
 *      例：12,25.3,60.2,1013.2,0,62
 *  未接的传感器（重量/水位读不到）用 nan 表示，Python 端 float('nan') 可直接解析。
 *
 *  连接流程（全部由 netTask 驱动，失败自动重试，不阻塞其它任务）：
 *      AT → ATE0 → AT+CWMODE=1 → AT+CWJAP → AT+CIPMUX=0 → AT+CIPSTART(UDP)
 *      → 每 1 秒：AT+CIPSEND=<len> → 等 '>' → 发数据 → 等 SEND OK
 *===================================================================================*/

void    AppNet_CreateTask(void);
uint8_t AppNet_IsOnline(void);      /* 1 = 上一条数据 SEND OK；0 = 离线/重连中 */

#endif /* __APP_NET_H */
