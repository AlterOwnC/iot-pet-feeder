#ifndef __APP_INIT_H
#define __APP_INIT_H

#include "app_config.h"

/*=====================================================================================
 *  app_init.h  --  应用层初始化入口
 *
 *  调用位置（都在 USER CODE 区内，CubeMX 重新生成不会丢）：
 *    App_Init()      -> main.c 的 USER CODE BEGIN 2 区（在 OLED_Init() 之后）
 *    App_RtosInit()  -> freertos.c 的 USER CODE BEGIN RTOS_THREADS 区
 *
 *  之所以分两步：任务必须在调度器启动前创建，但互斥量属于 RTOS 对象，
 *  放在 MX_FREERTOS_Init() 里创建最稳妥。
 *===================================================================================*/

void App_Init(void);        /* 硬件初始化：I2C / ADC / 三个传感器 + 开机自检画面 */
void App_RtosInit(void);    /* 创建 I2C 互斥量和三个任务 */

#endif /* __APP_INIT_H */
