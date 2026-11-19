#include "bsp_uart1.h"
#include <stdarg.h>
#include <stdio.h>
#include <string.h>

/*=====================================================================================
 *  USART1：PA9 = TX，115200 8N1
 *
 *  APB2 = 72MHz，BRR = (72e6 + 57600) / 115200 = 625 = 0x271，
 *  即 USARTDIV = 39.0625，波特率正好 115200。
 *===================================================================================*/

static uint8_t s_enabled = 0;

void BSP_UART1_Init(uint32_t baud)
{
    GPIO_InitTypeDef GPIO_InitStruct;
    uint32_t pclk2;
    uint32_t brr;

    __HAL_RCC_GPIOA_CLK_ENABLE();
    __HAL_RCC_USART1_CLK_ENABLE();

    /* PA9 = USART1_TX，复用推挽 */
    GPIO_InitStruct.Pin   = GPIO_PIN_9;
    GPIO_InitStruct.Mode  = GPIO_MODE_AF_PP;
    GPIO_InitStruct.Speed = GPIO_SPEED_FREQ_HIGH;
    HAL_GPIO_Init(GPIOA, &GPIO_InitStruct);

    USART1->CR1 = 0;
    USART1->CR2 = 0;
    USART1->CR3 = 0;

    pclk2 = HAL_RCC_GetPCLK2Freq();
    brr   = (pclk2 + (baud / 2u)) / baud;
    USART1->BRR = (uint16_t)brr;

    USART1->CR1 = USART_CR1_UE | USART_CR1_TE;

    s_enabled = 1;
}

/* 单字节发送：用固定次数上限而不是 tick 超时，保证调度器启动前也能安全调用 */
static void u1_putc(char c)
{
    uint32_t guard = 200000u;

    while (((USART1->SR & USART_SR_TXE) == 0u) && (guard != 0u))
    {
        guard--;
    }

    USART1->DR = (uint16_t)(uint8_t)c;
}

void BSP_UART1_WriteString(const char *str)
{
    if ((s_enabled == 0u) || (str == NULL))
    {
        return;
    }

    while (*str != '\0')
    {
        u1_putc(*str);
        str++;
    }
}

void BSP_UART1_Printf(const char *fmt, ...)
{
    char    buf[160];
    va_list args;

    if (s_enabled == 0u)
    {
        return;
    }

    va_start(args, fmt);
    (void)vsnprintf(buf, sizeof(buf), fmt, args);
    va_end(args);

    buf[sizeof(buf) - 1u] = '\0';
    BSP_UART1_WriteString(buf);
}
