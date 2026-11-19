#include "bsp_water.h"

/*=====================================================================================
 *  水位传感器 + ADC1_IN0（PA0）
 *
 *  ADCCLK = PCLK2 / 6 = 72MHz / 6 = 12MHz（F103 的 ADC 时钟上限 14MHz）
 *  采样时间 55.5 个周期 + 转换 12.5 个周期 = 68 个周期 ≈ 5.7us
 *  16 次采样 ≈ 100us，对 300ms 的周期来说开销可以忽略。
 *===================================================================================*/

#define ADC_CH0_SAMPLING_55C5   0x00000004u     /* SMPR2 的 SMP0[2:0] = 100 */

static uint16_t water_adc_once(void);

void Water_Init(void)
{
    GPIO_InitTypeDef GPIO_InitStruct;
    volatile uint32_t guard;

    /* 1. 时钟：GPIOA + ADC1，ADC 预分频 6 分频（必须在 ADC 使能之前设置） */
    __HAL_RCC_GPIOA_CLK_ENABLE();
    __HAL_RCC_ADC1_CLK_ENABLE();

    RCC->CFGR &= ~RCC_CFGR_ADCPRE;
    RCC->CFGR |= RCC_CFGR_ADCPRE_DIV6;

    /* 2. PA0 配成模拟输入（模拟模式下上下拉自动断开） */
    GPIO_InitStruct.Pin  = APP_WATER_GPIO_PIN;
    GPIO_InitStruct.Mode = GPIO_MODE_ANALOG;
    GPIO_InitStruct.Pull = GPIO_NOPULL;
    HAL_GPIO_Init(APP_WATER_GPIO_PORT, &GPIO_InitStruct);

    /* 3. ADC1：独立模式、单通道、软件触发、右对齐、不用扫描 */
    ADC1->CR1  = 0;
    ADC1->CR2  = 0;
    ADC1->SMPR1 = 0;
    ADC1->SMPR2 = ADC_CH0_SAMPLING_55C5;    /* 通道 0 = 55.5 周期 */
    ADC1->SQR1 = 0;                          /* 规则序列长度 = 1 */
    ADC1->SQR2 = 0;
    ADC1->SQR3 = 0;                          /* 第 1 个转换 = 通道 0 */

    /* 4. 使能 ADC，等待稳定 */
    ADC1->CR2 |= ADC_CR2_ADON;
    for (guard = 0; guard < 1000u; guard++)
    {
        __NOP();
    }

    /* 5. 复位校准 + 启动校准（否则读数会偏差几十个 LSB） */
    ADC1->CR2 |= ADC_CR2_RSTCAL;
    while (ADC1->CR2 & ADC_CR2_RSTCAL)
    {
    }
    ADC1->CR2 |= ADC_CR2_CAL;
    while (ADC1->CR2 & ADC_CR2_CAL)
    {
    }

    /* 6. 触发源选 SWSTART + 允许外部触发，后面写 SWSTART 就能启动一次转换 */
    ADC1->CR2 |= (ADC_CR2_EXTSEL | ADC_CR2_EXTTRIG | ADC_CR2_SWSTART);

    /* 7. 丢掉上电后的第一次转换结果（F103 的 ADC 首次转换精度较差），
          顺便把 EOC 标志清掉，避免第一次采样读到旧值 */
    (void)water_adc_once();
    (void)water_adc_once();
}

static uint16_t water_adc_once(void)
{
    uint32_t guard = 0;

    ADC1->CR2 |= ADC_CR2_SWSTART;

    while ((ADC1->SR & ADC_SR_EOC) == 0)
    {
        guard++;
        if (guard > 100000u)
        {
            return 0;       /* 转换超时，返回 0，避免死等 */
        }
    }

    return (uint16_t)(ADC1->DR & 0x0FFFu);   /* 读 DR 会自动清 EOC */
}

uint16_t Water_ReadRaw(void)
{
    uint32_t sum = 0;
    uint16_t value;
    uint16_t vmin = 0xFFFFu;
    uint16_t vmax = 0;
    uint16_t i;

    if (APP_WATER_ADC_SAMPLES <= 2u)
    {
        return water_adc_once();
    }

    for (i = 0; i < APP_WATER_ADC_SAMPLES; i++)
    {
        value = water_adc_once();
        sum += value;
        if (value < vmin)
        {
            vmin = value;
        }
        if (value > vmax)
        {
            vmax = value;
        }
    }

    /* 去掉一个最大值和一个最小值，抑制毛刺 */
    sum -= (uint32_t)vmin;
    sum -= (uint32_t)vmax;

    return (uint16_t)(sum / (uint32_t)(APP_WATER_ADC_SAMPLES - 2u));
}

uint8_t Water_RawToPercent(uint16_t raw)
{
    int32_t span;
    int32_t percent;

    span = (int32_t)APP_WATER_ADC_WET - (int32_t)APP_WATER_ADC_DRY;
    if (span == 0)
    {
        return 0;
    }

    percent = ((int32_t)raw - (int32_t)APP_WATER_ADC_DRY) * 100 / span;

    if (percent < 0)
    {
        percent = 0;
    }
    if (percent > 100)
    {
        percent = 100;
    }

    return (uint8_t)percent;
}
