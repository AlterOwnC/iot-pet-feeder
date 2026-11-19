#ifndef __APP_DATA_H
#define __APP_DATA_H

#include "app_config.h"

/*=====================================================================================
 *  app_data.h  --  传感器数据的"黑板"
 *
 *  采集任务写入，显示任务读取。为保证一次读到的 5 个值属于同一时刻，读写都用
 *  临界区保护（只有几个字节的拷贝，关闭中断时间约 1us，不影响系统实时性）。
 *===================================================================================*/

/* status 位定义：1 = 该传感器本次读取成功 */
#define APP_ST_ENV_OK       0x01u
#define APP_ST_PRESS_OK     0x02u
#define APP_ST_WEIGHT_OK    0x04u
#define APP_ST_WATER_OK     0x08u

typedef struct
{
    int16_t  temp_x10;      /* 温度，单位 0.1℃ */
    uint16_t hum_x10;       /* 湿度，单位 0.1%RH */
    uint32_t press_pa;      /* 大气压，单位 Pa */
    int32_t  weight_g;      /* 重量，单位 g（已去皮、已滤波） */
    int32_t  weight_raw;    /* HX711 原始计数（标定时看这个） */
    uint16_t water_raw;     /* 水位 ADC 原始值 */
    uint8_t  water_pct;     /* 水位百分比 0~100 */
    uint8_t  status;        /* APP_ST_xxx 位或 */
} app_measure_t;

void AppData_Init(void);
void AppData_Get(app_measure_t *out);

void AppData_SetEnv(int16_t temp_x10, uint16_t hum_x10);
void AppData_SetPress(uint32_t press_pa);
void AppData_SetWeight(int32_t weight_g, int32_t weight_raw);
void AppData_SetWater(uint16_t water_raw, uint8_t water_pct);

void AppData_SetStatus(uint8_t mask);       /* 置位：本次读取成功 */
void AppData_ClearStatus(uint8_t mask);     /* 清位：本次读取失败 */

#endif /* __APP_DATA_H */
