#include "app_data.h"
#include "FreeRTOS.h"
#include "task.h"

static app_measure_t s_measure;

void AppData_Init(void)
{
    s_measure.temp_x10  = 0;
    s_measure.hum_x10   = 0;
    s_measure.press_pa  = 0;
    s_measure.weight_g  = 0;
    s_measure.weight_raw = 0;
    s_measure.water_raw = 0;
    s_measure.water_pct = 0;
    s_measure.status    = 0;
}

void AppData_Get(app_measure_t *out)
{
    if (out == NULL)
    {
        return;
    }

    taskENTER_CRITICAL();
    *out = s_measure;
    taskEXIT_CRITICAL();
}

void AppData_SetEnv(int16_t temp_x10, uint16_t hum_x10)
{
    taskENTER_CRITICAL();
    s_measure.temp_x10 = temp_x10;
    s_measure.hum_x10  = hum_x10;
    s_measure.status  |= APP_ST_ENV_OK;
    taskEXIT_CRITICAL();
}

void AppData_SetPress(uint32_t press_pa)
{
    taskENTER_CRITICAL();
    s_measure.press_pa = press_pa;
    s_measure.status  |= APP_ST_PRESS_OK;
    taskEXIT_CRITICAL();
}

void AppData_SetWeight(int32_t weight_g, int32_t weight_raw)
{
    taskENTER_CRITICAL();
    s_measure.weight_g   = weight_g;
    s_measure.weight_raw = weight_raw;
    s_measure.status    |= APP_ST_WEIGHT_OK;
    taskEXIT_CRITICAL();
}

void AppData_SetWater(uint16_t water_raw, uint8_t water_pct)
{
    taskENTER_CRITICAL();
    s_measure.water_raw = water_raw;
    s_measure.water_pct = water_pct;
    s_measure.status   |= APP_ST_WATER_OK;
    taskEXIT_CRITICAL();
}

void AppData_SetStatus(uint8_t mask)
{
    taskENTER_CRITICAL();
    s_measure.status |= mask;
    taskEXIT_CRITICAL();
}

void AppData_ClearStatus(uint8_t mask)
{
    taskENTER_CRITICAL();
    s_measure.status &= (uint8_t)(~mask);
    taskEXIT_CRITICAL();
}
