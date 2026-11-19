#ifndef __BSP_WATER_H
#define __BSP_WATER_H

#include "app_config.h"

/*=====================================================================================
 *  bsp_water.h  --  水位传感器（模拟输出型，电阻式/电容式都适用）
 *
 *  接线：水位模块 VCC -> 3.3V（注意：PA0 不耐 5V，水位模块必须用 3.3V 供电）
 *        GND -> GND
 *        AO  -> PA0（ADC1_IN0）
 *
 *  为什么用寄存器而不是 HAL_ADC：
 *  本工程的 HAL 只开了 gpio/i2c/tim 等模块，没有 stm32f1xx_hal_adc.c，
 *  要启用得改 stm32f1xx_hal_conf.h（在 USER CODE 区外面，CubeMX 一生成就还原）。
 *  单通道软件触发采样用寄存器只要十几行，而且完全不受 CubeMX 影响，更稳。
 *===================================================================================*/

void     Water_Init(void);              /* 配置 PA0 为模拟输入 + ADC1 单通道 */
uint16_t Water_ReadRaw(void);           /* 采样 APP_WATER_ADC_SAMPLES 次并去掉最大最小值求平均 */
uint8_t  Water_RawToPercent(uint16_t raw);  /* 按 DRY/WET 两个标定值换算成 0~100% */

#endif /* __BSP_WATER_H */
