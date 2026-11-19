#include "bsp_i2c.h"
#include "cmsis_os.h"

/*=====================================================================================
 *  软件 I2C 实现
 *
 *  关键点：PB6/PB7 配置为"开漏输出"。开漏输出时引脚内部仍然连着输入触发器，
 *  所以写 1（释放）之后用 HAL_GPIO_ReadPin 就能读到从机拉低的状态，
 *  这样只靠一组 GPIO 就能完成 START/ACK/读数据，和 OLED 驱动的引脚配置完全一致。
 *===================================================================================*/

#define SCL_H()     HAL_GPIO_WritePin(APP_I2C_SCL_PORT, APP_I2C_SCL_PIN, GPIO_PIN_SET)
#define SCL_L()     HAL_GPIO_WritePin(APP_I2C_SCL_PORT, APP_I2C_SCL_PIN, GPIO_PIN_RESET)
#define SDA_H()     HAL_GPIO_WritePin(APP_I2C_SDA_PORT, APP_I2C_SDA_PIN, GPIO_PIN_SET)
#define SDA_L()     HAL_GPIO_WritePin(APP_I2C_SDA_PORT, APP_I2C_SDA_PIN, GPIO_PIN_RESET)
#define SDA_READ()  HAL_GPIO_ReadPin(APP_I2C_SDA_PORT, APP_I2C_SDA_PIN)

static osMutexId_t s_i2c_mutex = NULL;

/* 约 1~2 微秒的位延时，和 OLED 驱动的节奏接近（总线约 100~200kHz） */
static void i2c_delay(void)
{
    uint32_t i = 12;
    while (i--)
    {
    }
}

void BSP_I2C_Init(void)
{
    GPIO_InitTypeDef GPIO_InitStruct;

    __HAL_RCC_GPIOB_CLK_ENABLE();

    GPIO_InitStruct.Pin   = APP_I2C_SCL_PIN | APP_I2C_SDA_PIN;
    GPIO_InitStruct.Mode  = GPIO_MODE_OUTPUT_OD;   /* 开漏 + 外部上拉 */
    GPIO_InitStruct.Pull  = GPIO_NOPULL;
    GPIO_InitStruct.Speed = GPIO_SPEED_FREQ_HIGH;
    HAL_GPIO_Init(APP_I2C_SCL_PORT, &GPIO_InitStruct);

    SCL_H();
    SDA_H();
    BSP_I2C_BusRecover();
}

/* 如果上一次通信被打断（比如复位时机不对），从机可能把 SDA 拉住不放。
   这里补 9 个时钟 + 一个 STOP，把总线恢复到空闲状态。 */
void BSP_I2C_BusRecover(void)
{
    uint8_t i;

    SDA_H();
    for (i = 0; i < 9; i++)
    {
        SCL_H();
        i2c_delay();
        SCL_L();
        i2c_delay();
    }
    BSP_I2C_Stop();
}

void BSP_I2C_LockInit(void)
{
    if (s_i2c_mutex == NULL)
    {
        s_i2c_mutex = osMutexNew(NULL);
    }
}

void BSP_I2C_Lock(void)
{
    if (s_i2c_mutex != NULL)
    {
        (void)osMutexAcquire(s_i2c_mutex, osWaitForever);
    }
}

void BSP_I2C_Unlock(void)
{
    if (s_i2c_mutex != NULL)
    {
        (void)osMutexRelease(s_i2c_mutex);
    }
}

void BSP_I2C_Start(void)
{
    SDA_H();
    SCL_H();
    i2c_delay();
    SDA_L();        /* SCL 高电平期间 SDA 下降沿 = 起始信号 */
    i2c_delay();
    SCL_L();
    i2c_delay();
}

void BSP_I2C_Stop(void)
{
    SDA_L();
    i2c_delay();
    SCL_H();
    i2c_delay();
    SDA_H();        /* SCL 高电平期间 SDA 上升沿 = 停止信号 */
    i2c_delay();
}

uint8_t BSP_I2C_WriteByte(uint8_t byte)
{
    uint8_t i;
    uint8_t nack;

    for (i = 0; i < 8; i++)
    {
        if (byte & 0x80)
        {
            SDA_H();
        }
        else
        {
            SDA_L();
        }
        byte <<= 1;
        i2c_delay();
        SCL_H();
        i2c_delay();
        SCL_L();
        i2c_delay();
    }

    /* 第 9 个时钟读应答：从机拉低 = ACK */
    SDA_H();
    i2c_delay();
    SCL_H();
    i2c_delay();
    nack = (SDA_READ() == GPIO_PIN_SET) ? 1u : 0u;
    SCL_L();
    i2c_delay();

    return nack;
}

uint8_t BSP_I2C_ReadByte(uint8_t ack)
{
    uint8_t i;
    uint8_t value = 0;

    SDA_H();                    /* 主机释放 SDA，交给从机驱动 */
    for (i = 0; i < 8; i++)
    {
        value <<= 1;
        SCL_H();
        i2c_delay();
        if (SDA_READ() == GPIO_PIN_SET)
        {
            value |= 0x01;
        }
        SCL_L();
        i2c_delay();
    }

    /* 主机应答：ack=1 拉低表示还要继续读，ack=0 保持高电平表示读完了 */
    if (ack)
    {
        SDA_L();
    }
    else
    {
        SDA_H();
    }
    i2c_delay();
    SCL_H();
    i2c_delay();
    SCL_L();
    i2c_delay();
    SDA_H();

    return value;
}

uint8_t BSP_I2C_WriteBytes(uint8_t addr7, const uint8_t *buf, uint8_t len)
{
    uint8_t i;

    BSP_I2C_Start();
    if (BSP_I2C_WriteByte((uint8_t)(addr7 << 1)) != 0)
    {
        BSP_I2C_Stop();
        return 1;
    }
    for (i = 0; i < len; i++)
    {
        if (BSP_I2C_WriteByte(buf[i]) != 0)
        {
            BSP_I2C_Stop();
            return 1;
        }
    }
    BSP_I2C_Stop();
    return 0;
}

uint8_t BSP_I2C_ReadBytes(uint8_t addr7, uint8_t *buf, uint8_t len)
{
    uint8_t i;

    if (len == 0)
    {
        return 1;
    }

    BSP_I2C_Start();
    if (BSP_I2C_WriteByte((uint8_t)((addr7 << 1) | 0x01)) != 0)
    {
        BSP_I2C_Stop();
        return 1;
    }
    for (i = 0; i < len; i++)
    {
        buf[i] = BSP_I2C_ReadByte((uint8_t)((i + 1u) < len));
    }
    BSP_I2C_Stop();
    return 0;
}

uint8_t BSP_I2C_WriteReg(uint8_t addr7, uint8_t reg, uint8_t value)
{
    uint8_t buf[2];

    buf[0] = reg;
    buf[1] = value;
    return BSP_I2C_WriteBytes(addr7, buf, 2);
}

uint8_t BSP_I2C_ReadRegs(uint8_t addr7, uint8_t reg, uint8_t *buf, uint8_t len)
{
    BSP_I2C_Start();
    if (BSP_I2C_WriteByte((uint8_t)(addr7 << 1)) != 0)
    {
        BSP_I2C_Stop();
        return 1;
    }
    if (BSP_I2C_WriteByte(reg) != 0)
    {
        BSP_I2C_Stop();
        return 1;
    }

    /* Repeated START，然后切读方向 */
    BSP_I2C_Start();
    if (BSP_I2C_WriteByte((uint8_t)((addr7 << 1) | 0x01)) != 0)
    {
        BSP_I2C_Stop();
        return 1;
    }
    {
        uint8_t i;
        for (i = 0; i < len; i++)
        {
            buf[i] = BSP_I2C_ReadByte((uint8_t)((i + 1u) < len));
        }
    }
    BSP_I2C_Stop();
    return 0;
}

uint8_t BSP_I2C_Ping(uint8_t addr7)
{
    uint8_t ret;

    BSP_I2C_Start();
    ret = BSP_I2C_WriteByte((uint8_t)(addr7 << 1));
    BSP_I2C_Stop();

    return ret;
}
