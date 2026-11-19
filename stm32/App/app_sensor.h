#ifndef __APP_SENSOR_H
#define __APP_SENSOR_H

#include "app_config.h"

/*=====================================================================================
 *  app_sensor.h  --  两个采集任务
 *
 *  App_EnvTask   ：温湿度（APP_PERIOD_ENV_MS）+ 大气压（APP_PERIOD_PRESS_MS）
 *  App_FastTask  ：重量（APP_PERIOD_WEIGHT_MS）+ 水位（APP_PERIOD_WATER_MS）
 *
 *  为什么分成两个任务：AHT20 每次要等 80ms、HX711 等数据最多 150ms，
 *  放在同一个任务里会互相拖累；分开后互不影响，0.3 秒的周期才稳。
 *  I2C 总线由互斥量保护，不会冲突。
 *===================================================================================*/

void AppSensor_CreateTasks(void);

#endif /* __APP_SENSOR_H */
