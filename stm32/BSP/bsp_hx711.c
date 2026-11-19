#include "bsp_hx711.h"
#include "cmsis_os.h"
#include <stddef.h>

/*=====================================================================================
 *  HX711 驱动
 *
 *  SCK 空闲必须是低电平；每个脉冲高电平 0.2~50us。
 *  这里用空循环做约 1us 的延时，72MHz 下足够满足时序。
 *===================================================================================*/

#define HX711_SCK_H()   HAL_GPIO_WritePin(APP_HX711_SCK_PORT, APP_HX711_SCK_PIN, GPIO_PIN_SET)
#define HX711_SCK_L()   HAL_GPIO_WritePin(APP_HX711_SCK_PORT, APP_HX711_SCK_PIN, GPIO_PIN_RESET)
#define HX711_DOUT_READ()  HAL_GPIO_ReadPin(APP_HX711_DOUT_PORT, APP_HX711_DOUT_PIN)

static int32_t s_offset   = 0;      /* 去皮时的原始值 */
static float   s_filtered = 0.0f;   /* 滑动平均后的克数 */
static uint8_t s_filter_init = 0;
static uint8_t s_online   = 0;

/* 约 1us 延时 */
static void hx711_delay(void)
{
    uint32_t i = 24;
    while (i--)
    {
    }
}

uint8_t HX711_Init(void)
{
    GPIO_InitTypeDef GPIO_InitStruct;

    __HAL_RCC_GPIOB_CLK_ENABLE();

    /* SCK：推挽输出，初始低电平 */
    HX711_SCK_L();
    GPIO_InitStruct.Pin   = APP_HX711_SCK_PIN;
    GPIO_InitStruct.Mode  = GPIO_MODE_OUTPUT_PP;
    GPIO_InitStruct.Pull  = GPIO_NOPULL;
    GPIO_InitStruct.Speed = GPIO_SPEED_FREQ_HIGH;
    HAL_GPIO_Init(APP_HX711_SCK_PORT, &GPIO_InitStruct);

    /* DOUT：上拉输入（HX711 内部是推挽输出，上拉只是防止悬空时误判） */
    GPIO_InitStruct.Pin  = APP_HX711_DOUT_PIN;
    GPIO_InitStruct.Mode = GPIO_MODE_INPUT;
    GPIO_InitStruct.Pull = GPIO_PULLUP;
    HAL_GPIO_Init(APP_HX711_DOUT_PORT, &GPIO_InitStruct);

    /* 上电后芯片需要约 400ms 稳定 */
    HAL_Delay(400);

    s_offset      = 0;
    s_filtered    = 0.0f;
    s_filter_init = 0;
    s_online      = 0;

    return 0;
}

/* 等待 DOUT 变低（数据就绪），带超时 */
static uint8_t hx711_wait_ready(void)
{
    uint32_t start = osKernelGetTickCount();

    while (HX711_DOUT_READ() == GPIO_PIN_SET)
    {
        if ((osKernelGetTickCount() - start) >= APP_HX711_TIMEOUT_MS)
        {
            s_online = 0;
            return 1;
        }
        osDelay(1);         /* 让出 CPU，不霸占同优先级的其它任务 */
    }

    s_online = 1;
    return 0;
}

uint8_t HX711_ReadRaw(int32_t *raw)
{
    uint32_t value = 0;
    uint8_t i;

    if (raw == NULL)
    {
        return 1;
    }

    if (hx711_wait_ready() != 0)
    {
        return 1;
    }

    /* 24 个时钟，高位在前 */
    for (i = 0; i < 24u; i++)
    {
        HX711_SCK_H();
        hx711_delay();
        value <<= 1;
        if (HX711_DOUT_READ() == GPIO_PIN_SET)
        {
            value |= 0x01u;
        }
        HX711_SCK_L();
        hx711_delay();
    }

    /* 第 25 个脉冲：通道 A、增益 128（决定下一次转换） */
    HX711_SCK_H();
    hx711_delay();
    HX711_SCK_L();
    hx711_delay();

    /* 24 位补码 -> 32 位有符号数 */
    if (value & 0x00800000u)
    {
        value |= 0xFF000000u;
    }

    *raw = (int32_t)value;
    return 0;
}

int32_t HX711_RawToGram(int32_t raw)
{
    float gram;

    gram = ((float)(raw - s_offset)) / APP_HX711_COUNTS_PER_GRAM;

    if (APP_HX711_FILTER_ALPHA < 0.999f)
    {
        if (s_filter_init == 0)
        {
            s_filtered = gram;
            s_filter_init = 1;
        }
        else
        {
            s_filtered = s_filtered + (gram - s_filtered) * APP_HX711_FILTER_ALPHA;
        }
        gram = s_filtered;
    }

    if (gram > (float)APP_HX711_MAX_GRAM)
    {
        gram = (float)APP_HX711_MAX_GRAM;
    }
    if (gram < -(float)APP_HX711_MAX_GRAM)
    {
        gram = -(float)APP_HX711_MAX_GRAM;
    }

    return (int32_t)gram;
}

void HX711_Tare(void)
{
    int32_t raw = 0;
    int64_t sum = 0;
    uint16_t got = 0;
    uint16_t i;

    for (i = 0; i < APP_HX711_TARE_SAMPLES; i++)
    {
        if (HX711_ReadRaw(&raw) == 0)
        {
            sum += raw;
            got++;
        }
    }

    if (got > 0u)
    {
        s_offset = (int32_t)(sum / (int64_t)got);
    }

    s_filtered    = 0.0f;
    s_filter_init = 0;
}

void HX711_ResetFilter(void)
{
    s_filtered    = 0.0f;
    s_filter_init = 0;
}

uint8_t HX711_IsOnline(void)
{
    return s_online;
}
