#include "bsp_uart3.h"
#include "cmsis_os.h"
#include <stddef.h>
#include <string.h>

/*=====================================================================================
 *  USART3：115200 8N1，只做透传
 *
 *  APB1 = 36MHz，115200 的 BRR = (36e6 + 115200/2) / 115200 = 312 = 0x138
 *  即 USARTDIV = 19.5，实际波特率 115384（误差 +0.16%，远小于 3% 容限）
 *===================================================================================*/

#define U3_RX_BUF_SIZE      512u

static uint8_t           s_rx_buf[U3_RX_BUF_SIZE];
static volatile uint16_t s_rx_head = 0;     /* 中断写 */
static volatile uint16_t s_rx_tail = 0;     /* 任务读 */

static void u3_push(uint8_t byte)
{
    uint16_t next = (uint16_t)((s_rx_head + 1u) % U3_RX_BUF_SIZE);

    if (next != s_rx_tail)                  /* 满了就丢新数据，不覆盖未读的 */
    {
        s_rx_buf[s_rx_head] = byte;
        s_rx_head = next;
    }
}

void BSP_UART3_Init(uint32_t baud)
{
    GPIO_InitTypeDef GPIO_InitStruct;
    uint32_t pclk1;
    uint32_t brr;

    __HAL_RCC_GPIOB_CLK_ENABLE();
    __HAL_RCC_USART3_CLK_ENABLE();

    /* PB10 = USART3_TX，复用推挽输出 */
    GPIO_InitStruct.Pin   = GPIO_PIN_10;
    GPIO_InitStruct.Mode  = GPIO_MODE_AF_PP;
    GPIO_InitStruct.Speed = GPIO_SPEED_FREQ_HIGH;
    HAL_GPIO_Init(GPIOB, &GPIO_InitStruct);

    /* PB11 = USART3_RX，上拉输入（ESP 没接时不会读到随机噪声） */
    GPIO_InitStruct.Pin  = GPIO_PIN_11;
    GPIO_InitStruct.Mode = GPIO_MODE_INPUT;
    GPIO_InitStruct.Pull = GPIO_PULLUP;
    HAL_GPIO_Init(GPIOB, &GPIO_InitStruct);

    s_rx_head = 0;
    s_rx_tail = 0;

    USART3->CR1 = 0;
    USART3->CR2 = 0;
    USART3->CR3 = 0;

    pclk1 = HAL_RCC_GetPCLK1Freq();
    brr   = (pclk1 + (baud / 2u)) / baud;
    USART3->BRR = (uint16_t)brr;

    USART3->CR1 = USART_CR1_UE | USART_CR1_TE | USART_CR1_RE | USART_CR1_RXNEIE;

    HAL_NVIC_SetPriority(USART3_IRQn, 6, 0);
    HAL_NVIC_EnableIRQ(USART3_IRQn);
}

void USART3_IRQHandler(void)
{
    uint32_t sr = USART3->SR;

    if ((sr & (USART_SR_RXNE | USART_SR_ORE)) != 0u)
    {
        /* 读 DR 同时清 RXNE 和 ORE（溢出）标志 */
        uint8_t byte = (uint8_t)(USART3->DR & 0xFFu);

        if ((sr & USART_SR_RXNE) != 0u)
        {
            u3_push(byte);
        }
    }
}

uint8_t BSP_UART3_Write(const uint8_t *data, uint16_t len, uint32_t timeout_ms)
{
    uint32_t start;
    uint16_t i;

    if ((data == NULL) || (len == 0u))
    {
        return 0;
    }

    start = osKernelGetTickCount();

    for (i = 0; i < len; i++)
    {
        while ((USART3->SR & USART_SR_TXE) == 0u)
        {
            if ((osKernelGetTickCount() - start) >= timeout_ms)
            {
                return 1;
            }
        }
        USART3->DR = data[i];
    }

    /* 等最后一位移出，避免下一条指令紧跟时被拼接到一起 */
    while ((USART3->SR & USART_SR_TC) == 0u)
    {
        if ((osKernelGetTickCount() - start) >= timeout_ms)
        {
            return 1;
        }
    }

    return 0;
}

void BSP_UART3_WriteString(const char *str)
{
    if (str == NULL)
    {
        return;
    }

    (void)BSP_UART3_Write((const uint8_t *)str, (uint16_t)strlen(str), 500u);
}

uint8_t BSP_UART3_ReadByte(uint8_t *byte, uint32_t timeout_ms)
{
    uint32_t start = osKernelGetTickCount();

    if (byte == NULL)
    {
        return 1;
    }

    for (;;)
    {
        if (s_rx_tail != s_rx_head)
        {
            *byte = s_rx_buf[s_rx_tail];
            s_rx_tail = (uint16_t)((s_rx_tail + 1u) % U3_RX_BUF_SIZE);
            return 0;
        }

        if ((osKernelGetTickCount() - start) >= timeout_ms)
        {
            return 1;
        }

        osDelay(1);     /* 没数据就让出 CPU，别空转 */
    }
}

uint16_t BSP_UART3_Available(void)
{
    uint16_t head = s_rx_head;
    uint16_t tail = s_rx_tail;

    if (head >= tail)
    {
        return (uint16_t)(head - tail);
    }

    return (uint16_t)(U3_RX_BUF_SIZE - tail + head);
}

void BSP_UART3_Flush(void)
{
    s_rx_tail = s_rx_head;
}
