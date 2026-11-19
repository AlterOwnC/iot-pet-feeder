#include "app_display.h"
#include "app_data.h"
#include "app_net.h"
#include "app_cmd.h"
#include "bsp_i2c.h"
#include "bsp_aht20.h"
#include "bsp_bmp280.h"
#include "OLED.h"
#include "cmsis_os.h"
#include "FreeRTOS.h"
#include "task.h"
#include <stdio.h>
#include <string.h>

/*=====================================================================================
 *  OLED ����ˢ��
 *
 *  OLED ������"˫����"������ Show ����ֻ���ڴ棬�����ٵ� OLED_Update/UpdateArea
 *  �Ż�������ʾ�����ﰴ�оֲ�ˢ�£�һֻ֡ˢ�б仯���У���Ļ������
 *
 *  ע�⣺OLED �� AHT20/BMP280 ���� PB6/PB7������"��-д-ˢ"����Ҫ����������ס��
 *===================================================================================*/

#define DISP_LINES      4u
#define DISP_LINE_H     16u

static const uint8_t s_line_y[DISP_LINES] = { 0u, 16u, 32u, 48u };
static char    s_last_text[DISP_LINES][24];
static uint8_t s_last_valid[DISP_LINES];
static char    s_net_mark;      /* ���Ͻ��������ַ� */
static uint8_t s_net_valid;     /* ����Ƿ��ѻ��� */

static uint64_t     s_disp_stack[APP_STACK_DISPLAY_BYTES / 8u];
static StaticTask_t s_disp_tcb;

static const osThreadAttr_t s_disp_attr =
{
    .name       = "dispTask",
    .cb_mem     = &s_disp_tcb,
    .cb_size    = sizeof(s_disp_tcb),
    .stack_mem  = s_disp_stack,
    .stack_size = sizeof(s_disp_stack),
    .priority   = (osPriority_t)osPriorityNormal,
};

/*------------------------- ����ˢ�� ---------------------------------------------*/

static void display_draw_line(uint8_t index, const char *text)
{
    if (index >= DISP_LINES)
    {
        return;
    }

    if ((s_last_valid[index] != 0u) && (strcmp(s_last_text[index], text) == 0))
    {
        return;                     /* ����û�䣬��ˢ */
    }

    strncpy(s_last_text[index], text, sizeof(s_last_text[index]) - 1u);
    s_last_text[index][sizeof(s_last_text[index]) - 1u] = '\0';
    s_last_valid[index] = 1u;

    BSP_I2C_Lock();
    OLED_ClearArea(0, (int16_t)s_line_y[index], 128, DISP_LINE_H);
    OLED_ShowString(0, (int16_t)s_line_y[index], (char *)text, OLED_8X16);
    OLED_UpdateArea(0, (int16_t)s_line_y[index], 128, DISP_LINE_H);
    BSP_I2C_Unlock();
}

/* ��ѹ�� + ���Ͻ������ǡ�
   ���߹���ͬһ�� 128x16 ���򣬱���һ���ػ������򵥶�ˢ����ѹʱ��ѱ�ǲ�����
   ��ǣ�'N' = ����������һ�����ݷ��ͳɹ���'-' = ����/�����С� */
static void display_draw_net_line(const char *text, char mark)
{
    uint8_t need = 0u;

    if ((s_last_valid[1] == 0u) || (strcmp(s_last_text[1], text) != 0))
    {
        need = 1u;
    }
    if ((s_net_valid == 0u) || (s_net_mark != mark))
    {
        need = 1u;
    }
    if (need == 0u)
    {
        return;
    }

    (void)strncpy(s_last_text[1], text, sizeof(s_last_text[1]) - 1u);
    s_last_text[1][sizeof(s_last_text[1]) - 1u] = '\0';
    s_last_valid[1] = 1u;
    s_net_mark      = mark;
    s_net_valid     = 1u;

    BSP_I2C_Lock();
    OLED_ClearArea(0, 16, 128, DISP_LINE_H);
    OLED_ShowString(0, 16, (char *)text, OLED_8X16);
    if (mark != '\0')
    {
        OLED_ShowChar(120, 16, mark, OLED_8X16);
    }
    OLED_UpdateArea(0, 16, 128, DISP_LINE_H);
    BSP_I2C_Unlock();
}

/*------------------------- �������� ---------------------------------------------*/

static void display_format_env(char *buf, uint32_t len, const app_measure_t *m)
{
    int32_t  temp;
    uint16_t hum;

    if ((m->status & APP_ST_ENV_OK) == 0u)
    {
        (void)snprintf(buf, len, "T:--.-C H:--.-%%");
        return;
    }

    temp = m->temp_x10;
    hum  = m->hum_x10;

    if (temp < 0)
    {
        temp = -temp;
        (void)snprintf(buf, len, "T:-%d.%dC H:%u.%u%%",
                       (int)(temp / 10), (int)(temp % 10),
                       (unsigned)(hum / 10u), (unsigned)(hum % 10u));
    }
    else
    {
        (void)snprintf(buf, len, "T:%d.%dC H:%u.%u%%",
                       (int)(temp / 10), (int)(temp % 10),
                       (unsigned)(hum / 10u), (unsigned)(hum % 10u));
    }
}

static void display_format_press(char *buf, uint32_t len, const app_measure_t *m)
{
    uint32_t press_01hpa;

    if ((m->status & APP_ST_PRESS_OK) == 0u)
    {
        (void)snprintf(buf, len, "P:----.-hPa");
        return;
    }

    /* ע�ⲻ���� %f ��ӡ���㣨Ĭ�ϲ����Ӹ��� printf����ͳһ������ƴС�� */
    press_01hpa = m->press_pa / 10u;        /* 0.1 hPa Ϊ��λ���� 10132 */
    (void)snprintf(buf, len, "P:%u.%uhPa",
                   (unsigned)(press_01hpa / 10u), (unsigned)(press_01hpa % 10u));
}

static void display_format_weight(char *buf, uint32_t len, const app_measure_t *m)
{
    if ((m->status & APP_ST_WEIGHT_OK) == 0u)
    {
        (void)snprintf(buf, len, "Wt:----g");
        return;
    }

#if (APP_HX711_SHOW_RAW != 0)
    (void)snprintf(buf, len, "Wt:%d raw", (int)m->weight_raw);
#else
    (void)snprintf(buf, len, "Wt:%dg", (int)m->weight_g);
#endif
}

static void display_format_water(char *buf, uint32_t len, const app_measure_t *m)
{
    if ((m->status & APP_ST_WATER_OK) == 0u)
    {
        (void)snprintf(buf, len, "Lv:--%%");
        return;
    }

#if (APP_WATER_SHOW_RAW != 0)
    (void)snprintf(buf, len, "Lv:%u%% %u",
                   (unsigned)m->water_pct, (unsigned)m->water_raw);
#else
    (void)snprintf(buf, len, "Lv:%u%%", (unsigned)m->water_pct);
#endif
}

/*------------------------- ��֡ˢ�� ---------------------------------------------*/

static void display_refresh(void)
{
    app_measure_t m;
    char line[24];

    AppData_Get(&m);

    display_format_env(line, sizeof(line), &m);
    display_draw_line(0u, line);

    display_format_press(line, sizeof(line), &m);
#if (APP_NET_ENABLE != 0)
    display_draw_net_line(line, (AppNet_IsOnline() != 0u) ? 'N' : '-');
#else
    display_draw_line(1u, line);
#endif

    display_format_weight(line, sizeof(line), &m);
    display_draw_line(2u, line);

    display_format_water(line, sizeof(line), &m);
    if (AppCmd_LinkActive() != 0u)
    {
        (void)strncat(line, " L:", sizeof(line) - strlen(line) - 1u);
    }
    display_draw_line(3u, line);
}

/*------------------------- �����Լ컭�� -----------------------------------------*/

void AppDisplay_BootScreen(void)
{
    BSP_I2C_Lock();

    OLED_Clear();
    OLED_ShowString(24, 0, "CAT FEEDER", OLED_8X16);

    if (AHT20_IsPresent())
    {
        OLED_ShowString(0, 16, "AHT20 : OK", OLED_8X16);
    }
    else
    {
        OLED_ShowString(0, 16, "AHT20 : --", OLED_8X16);
    }

    if (BMP280_IsPresent())
    {
        OLED_ShowString(0, 32, "BMP280: OK", OLED_8X16);
    }
    else
    {
        OLED_ShowString(0, 32, "BMP280: --", OLED_8X16);
    }

    OLED_ShowString(0, 48, "Water : OK", OLED_8X16);
    OLED_Update();

    BSP_I2C_Unlock();

    /* ���Լ컭��ͣ��һ�£����㿴���ĸ�������û�ϵ� */
    HAL_Delay(1200);
}

/*------------------------- ��ʾ���� ---------------------------------------------*/

static void app_display_task(void *argument)
{
    uint8_t i;

    (void)argument;

    for (i = 0; i < DISP_LINES; i++)
    {
        s_last_valid[i] = 0u;
        s_last_text[i][0] = '\0';
        s_net_valid = 0u;
    }

    for (;;)
    {
        display_refresh();
        osDelay(APP_PERIOD_DISPLAY_MS);
    }
}

void AppDisplay_CreateTask(void)
{
    (void)osThreadNew(app_display_task, NULL, &s_disp_attr);
}
