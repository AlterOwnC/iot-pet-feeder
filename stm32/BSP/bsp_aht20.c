#include "bsp_aht20.h"
#include "bsp_i2c.h"
#include "cmsis_os.h"
#include <stddef.h>

/*=====================================================================================
 *  AHT20 驱动
 *
 *  寄存器不多，用到的只有两个"命令"：
 *    0x71        读状态字节
 *    0xBE 0x08 0x00   初始化/校准
 *    0xAC 0x33 0x00   触发一次温湿度转换
 *
 *  数据格式（读 7 字节）：[0]=状态 [1..5]=湿度20位+温度20位 [6]=CRC
 *    湿度 = (b1<<12 | b2<<4 | b3>>4) / 2^20 * 100 %
 *    温度 = ((b3&0x0F)<<16 | b4<<8 | b5) / 2^20 * 200 - 50 ℃
 *===================================================================================*/

#define AHT20_CMD_STATUS        0x71u
#define AHT20_CMD_INIT          0xBEu
#define AHT20_CMD_TRIGGER       0xACu

#define AHT20_STATUS_BUSY       0x80u
#define AHT20_STATUS_CALIBRATED 0x08u

static uint8_t s_aht20_ok = 0;

/* 读状态字节 */
static uint8_t aht20_read_status(uint8_t *status)
{
    if (BSP_I2C_ReadBytes(APP_AHT20_ADDR, status, 1) != 0)
    {
        return 1;
    }
    return 0;
}

uint8_t AHT20_Init(void)
{
    uint8_t status = 0;
    uint8_t cmd[3];
    uint8_t retry;

    s_aht20_ok = 0;

    /* 上电后至少等 40ms 才能通信 */
    HAL_Delay(50);

    if (BSP_I2C_Ping(APP_AHT20_ADDR) != 0)
    {
        return 1;               /* 器件没应答：检查接线/供电 */
    }

    /* 读状态，若 bit3=0 表示未校准，需要发初始化命令 */
    if (aht20_read_status(&status) != 0)
    {
        return 1;
    }

    if ((status & AHT20_STATUS_CALIBRATED) == 0)
    {
        cmd[0] = AHT20_CMD_INIT;
        cmd[1] = 0x08;
        cmd[2] = 0x00;
        if (BSP_I2C_WriteBytes(APP_AHT20_ADDR, cmd, 3) != 0)
        {
            return 1;
        }
        HAL_Delay(10);
    }

    /* 等校准完成，最多重试 5 次 */
    for (retry = 0; retry < 5u; retry++)
    {
        if (aht20_read_status(&status) != 0)
        {
            return 1;
        }
        if ((status & AHT20_STATUS_CALIBRATED) != 0)
        {
            s_aht20_ok = 1;
            return 0;
        }
        HAL_Delay(10);
    }

    return 1;
}

uint8_t AHT20_IsPresent(void)
{
    return s_aht20_ok;
}

uint8_t AHT20_Read(int16_t *temp_x10, uint16_t *hum_x10)
{
    uint8_t cmd[3];
    uint8_t buf[7];
    uint32_t raw_hum;
    uint32_t raw_temp;
    uint32_t hum;
    int32_t temp;

    if (temp_x10 == NULL || hum_x10 == NULL)
    {
        return 1;
    }

    /* 1. 触发转换 */
    cmd[0] = AHT20_CMD_TRIGGER;
    cmd[1] = 0x33;
    cmd[2] = 0x00;

    BSP_I2C_Lock();
    if (BSP_I2C_WriteBytes(APP_AHT20_ADDR, cmd, 3) != 0)
    {
        BSP_I2C_Unlock();
        s_aht20_ok = 0;
        return 1;
    }
    BSP_I2C_Unlock();

    /* 2. 等待转换完成。这里放开总线锁，避免 80ms 内 OLED 刷不了屏。
          注意：等待期间别的任务可以去操作 I2C，但 AHT20 自己不会再碰总线，
          所以下次拿锁读数据是安全的。 */
    osDelay(85);

    /* 3. 读 7 字节结果 */
    BSP_I2C_Lock();
    if (BSP_I2C_ReadBytes(APP_AHT20_ADDR, buf, 7) != 0)
    {
        BSP_I2C_Unlock();
        s_aht20_ok = 0;
        return 1;
    }
    BSP_I2C_Unlock();

    if (buf[0] & AHT20_STATUS_BUSY)
    {
        return 1;               /* 还在忙，本次丢弃 */
    }

    raw_hum  = ((uint32_t)buf[1] << 12) | ((uint32_t)buf[2] << 4) | ((uint32_t)buf[3] >> 4);
    raw_temp = (((uint32_t)buf[3] & 0x0Fu) << 16) | ((uint32_t)buf[4] << 8) | (uint32_t)buf[5];

    /*  humidity_x10 = raw / 2^20 * 1000  (0~1000 对应 0.0~100.0%) */
    hum = (uint32_t)(((uint64_t)raw_hum * 1000u) >> 20);

    /*  temp_x10 = raw / 2^20 * 2000 - 500  (-500~1500 对应 -50.0~150.0℃) */
    temp = (int32_t)(((uint64_t)raw_temp * 2000u) >> 20) - 500;

    if (hum > 1000u)
    {
        hum = 1000u;
    }
    if (temp < -500)
    {
        temp = -500;
    }
    if (temp > 1500)
    {
        temp = 1500;
    }

    *hum_x10  = (uint16_t)hum;
    *temp_x10 = (int16_t)temp;
    s_aht20_ok = 1;

    return 0;
}
