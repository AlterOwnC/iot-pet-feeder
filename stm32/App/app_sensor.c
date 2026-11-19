#include "app_sensor.h"
#include "app_data.h"
#include "bsp_aht20.h"
#include "bsp_bmp280.h"
#include "bsp_hx711.h"
#include "bsp_water.h"
#include "cmsis_os.h"
#include "FreeRTOS.h"
#include "task.h"

/* 调度轮询间隔：5ms 一次，足够 300ms 周期的精度，CPU 占用可以忽略 */
#define APP_SCHED_POLL_MS       5u

/*------------------------- 周期调度小工具 ---------------------------------------*/

typedef struct
{
    uint32_t next_tick;
    uint32_t period;
} app_sched_t;

static void sched_start(app_sched_t *s, uint32_t period_ms)
{
    s->period    = period_ms;
    s->next_tick = osKernelGetTickCount() + period_ms;
}

/* 到点返回 1，并自动算出下一次的时间点（用绝对时刻累加，不会累积漂移） */
static uint8_t sched_due(app_sched_t *s, uint32_t now)
{
    if ((int32_t)(now - s->next_tick) >= 0)
    {
        s->next_tick += s->period;
        if ((int32_t)(now - s->next_tick) >= 0)
        {
            s->next_tick = now + s->period;     /* 落后太多（比如被长时间阻塞）就重新对齐 */
        }
        return 1u;
    }
    return 0u;
}

/*------------------------- 静态任务栈 -------------------------------------------*/

static uint64_t       s_env_stack[APP_STACK_ENV_BYTES / 8u];
static StaticTask_t   s_env_tcb;

static uint64_t       s_fast_stack[APP_STACK_FAST_BYTES / 8u];
static StaticTask_t   s_fast_tcb;

static const osThreadAttr_t s_env_attr =
{
    .name       = "envTask",
    .cb_mem     = &s_env_tcb,
    .cb_size    = sizeof(s_env_tcb),
    .stack_mem  = s_env_stack,
    .stack_size = sizeof(s_env_stack),
    .priority   = (osPriority_t)osPriorityAboveNormal,
};

static const osThreadAttr_t s_fast_attr =
{
    .name       = "fastTask",
    .cb_mem     = &s_fast_tcb,
    .cb_size    = sizeof(s_fast_tcb),
    .stack_mem  = s_fast_stack,
    .stack_size = sizeof(s_fast_stack),
    .priority   = (osPriority_t)osPriorityAboveNormal,
};

/*------------------------- 温湿度 + 大气压 ---------------------------------------*/

static void app_env_task(void *argument)
{
    app_sched_t sch_env;
    app_sched_t sch_press;
    int16_t  temp_x10;
    uint16_t hum_x10;
    uint32_t press_pa;
    int16_t  bmp_temp_x10;
    uint32_t now;

    (void)argument;

    sched_start(&sch_env,   APP_PERIOD_ENV_MS);
    sched_start(&sch_press, APP_PERIOD_PRESS_MS);

    for (;;)
    {
        now = osKernelGetTickCount();

        if (sched_due(&sch_env, now))
        {
            if (AHT20_Read(&temp_x10, &hum_x10) == 0)
            {
                AppData_SetEnv(temp_x10, hum_x10);
            }
            else
            {
                AppData_ClearStatus(APP_ST_ENV_OK);
            }
        }

        now = osKernelGetTickCount();

        if (sched_due(&sch_press, now))
        {
            /* 合理范围 300~1100 hPa，超出说明读到了脏数据 */
            if ((BMP280_Read(&press_pa, &bmp_temp_x10) == 0) &&
                (press_pa >= 30000u) && (press_pa <= 110000u))
            {
                AppData_SetPress(press_pa);
            }
            else
            {
                AppData_ClearStatus(APP_ST_PRESS_OK);
            }
        }

        osDelay(APP_SCHED_POLL_MS);
    }
}

/*------------------------- 重量 + 水位 -------------------------------------------*/

static void app_fast_task(void *argument)
{
    app_sched_t sch_weight;
    app_sched_t sch_water;
    int32_t  raw;
    int32_t  gram;
    uint16_t water_raw;
    uint8_t  water_pct;
    uint32_t now;

    (void)argument;

    /* 上电去皮：以当前秤盘重量为零点，之后显示的是"装了多少猫粮" */
#if (APP_HX711_TARE_ON_BOOT != 0)
    HX711_Tare();
#endif

    sched_start(&sch_weight, APP_PERIOD_WEIGHT_MS);
    sched_start(&sch_water,  APP_PERIOD_WATER_MS);

    for (;;)
    {
        now = osKernelGetTickCount();

        if (sched_due(&sch_weight, now))
        {
            if (HX711_ReadRaw(&raw) == 0)
            {
                gram = HX711_RawToGram(raw);
                AppData_SetWeight(gram, raw);
            }
            else
            {
                HX711_ResetFilter();
                AppData_ClearStatus(APP_ST_WEIGHT_OK);
            }
        }

        now = osKernelGetTickCount();

        if (sched_due(&sch_water, now))
        {
            water_raw = Water_ReadRaw();
            water_pct = Water_RawToPercent(water_raw);
            AppData_SetWater(water_raw, water_pct);
        }

        osDelay(APP_SCHED_POLL_MS);
    }
}

/*------------------------- 创建任务 ---------------------------------------------*/

void AppSensor_CreateTasks(void)
{
    (void)osThreadNew(app_env_task,  NULL, &s_env_attr);
    (void)osThreadNew(app_fast_task, NULL, &s_fast_attr);
}
