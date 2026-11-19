#include "bsp_bmp280.h"
#include "bsp_i2c.h"
#include <stddef.h>

/*=====================================================================================
 *  BMP280 驱动
 *
 *  气压的换算必须用芯片出厂标定参数（0x88~0xA1 共 26 字节），
 *  下面是 Bosch 数据手册给的整数补偿算法，结果单位 Pa。
 *  注意：int64 运算在 M3 上是软件模拟，但一次只要几十微秒，2 秒一次完全无压力。
 *===================================================================================*/

#define BMP280_REG_CALIB        0x88u
#define BMP280_REG_CHIPID       0xD0u
#define BMP280_REG_CTRL_MEAS    0xF4u
#define BMP280_REG_CONFIG       0xF5u
#define BMP280_REG_PRESS_MSB    0xF7u

#define BMP280_CHIPID_BMP280    0x58u
#define BMP280_CHIPID_BME280    0x60u
#define BMP280_CHIPID_SAMPLE    0x56u

typedef struct
{
    uint16_t dig_T1;
    int16_t  dig_T2;
    int16_t  dig_T3;
    uint16_t dig_P1;
    int16_t  dig_P2;
    int16_t  dig_P3;
    int16_t  dig_P4;
    int16_t  dig_P5;
    int16_t  dig_P6;
    int16_t  dig_P7;
    int16_t  dig_P8;
    int16_t  dig_P9;
} bmp280_calib_t;

static uint8_t        s_bmp280_addr = 0;
static bmp280_calib_t s_calib;
static int32_t        s_t_fine = 0;

static int16_t be16_to_s16(const uint8_t *p)
{
    return (int16_t)(((uint16_t)p[0] << 8) | (uint16_t)p[1]);
}

static uint16_t be16_to_u16(const uint8_t *p)
{
    return (uint16_t)(((uint16_t)p[0] << 8) | (uint16_t)p[1]);
}

/* 温度补偿，返回 0.01℃；同时算出 s_t_fine 供气压补偿使用 */
static int32_t bmp280_compensate_t(int32_t adc_t)
{
    int32_t var1;
    int32_t var2;

    var1 = ((((adc_t >> 3) - ((int32_t)s_calib.dig_T1 << 1))) * ((int32_t)s_calib.dig_T2)) >> 11;
    var2 = (((((adc_t >> 4) - ((int32_t)s_calib.dig_T1)) *
              ((adc_t >> 4) - ((int32_t)s_calib.dig_T1))) >> 12) *
            ((int32_t)s_calib.dig_T3)) >> 14;

    s_t_fine = var1 + var2;

    return (s_t_fine * 5 + 128) >> 8;
}

/* 气压补偿，返回 Pa */
static uint32_t bmp280_compensate_p(int32_t adc_p)
{
    int64_t var1;
    int64_t var2;
    int64_t p;

    var1 = ((int64_t)s_t_fine) - 128000;
    var2 = var1 * var1 * (int64_t)s_calib.dig_P6;
    var2 = var2 + ((var1 * (int64_t)s_calib.dig_P5) << 17);
    var2 = var2 + (((int64_t)s_calib.dig_P4) << 35);
    var1 = ((var1 * var1 * (int64_t)s_calib.dig_P3) >> 8) + ((var1 * (int64_t)s_calib.dig_P2) << 12);
    var1 = (((((int64_t)1) << 47) + var1)) * ((int64_t)s_calib.dig_P1) >> 33;

    if (var1 == 0)
    {
        return 0;               /* 避免除零 */
    }

    p = 1048576 - adc_p;
    p = (((p << 31) - var2) * 3125) / var1;
    var1 = (((int64_t)s_calib.dig_P9) * (p >> 13) * (p >> 13)) >> 25;
    var2 = (((int64_t)s_calib.dig_P8) * p) >> 19;
    p = ((p + var1 + var2) >> 8) + (((int64_t)s_calib.dig_P7) << 4);

    /* 【关键修复】数据手册的 64 位版本返回的是 Q24.8 定点数，注释原文：
       "Output value of 24674867 represents 24674867/256 = 96386.2 Pa"
       也就是说返回值是 Pa 的 256 倍，必须再右移 8 位才是真正的 Pa。
       之前直接把它当 Pa 用，算出来是 25 万 Pa 量级，被上层 30000~110000Pa
       的合理范围检查全部丢弃，所以气压行一直显示 ----。 */
    p = (p + 128) >> 8;

    return (uint32_t)p;
}

static uint8_t bmp280_read_calib(void)
{
    uint8_t buf[26];

    if (BSP_I2C_ReadRegs(s_bmp280_addr, BMP280_REG_CALIB, buf, 26) != 0)
    {
        return 1;
    }

    s_calib.dig_T1 = be16_to_u16(&buf[0]);
    s_calib.dig_T2 = be16_to_s16(&buf[2]);
    s_calib.dig_T3 = be16_to_s16(&buf[4]);
    s_calib.dig_P1 = be16_to_u16(&buf[6]);
    s_calib.dig_P2 = be16_to_s16(&buf[8]);
    s_calib.dig_P3 = be16_to_s16(&buf[10]);
    s_calib.dig_P4 = be16_to_s16(&buf[12]);
    s_calib.dig_P5 = be16_to_s16(&buf[14]);
    s_calib.dig_P6 = be16_to_s16(&buf[16]);
    s_calib.dig_P7 = be16_to_s16(&buf[18]);
    s_calib.dig_P8 = be16_to_s16(&buf[20]);
    s_calib.dig_P9 = be16_to_s16(&buf[22]);

    /* 标定参数健全性检查：真芯片 dig_T1 约 2.7 万、dig_P1 约 3.6 万。
       总线读失败时最常见的是"全 0x00"或"全 0xFF"，这两种必须判失败，
       否则 0xFFFF 能骗过 !=0 判断，最后算出一个看似合理的错值（约 604hPa）。 */
    if (s_calib.dig_T1 == 0 || s_calib.dig_P1 == 0)
    {
        return 1;
    }

    {
        uint8_t all_zero = 1;
        uint8_t all_ff = 1;
        uint8_t k;

        for (k = 0; k < 26u; k++)
        {
            if (buf[k] != 0x00)
            {
                all_zero = 0;
            }
            if (buf[k] != 0xFF)
            {
                all_ff = 0;
            }
        }

        if ((all_zero != 0) || (all_ff != 0))
        {
            return 1;
        }
    }

    return 0;
}

uint8_t BMP280_Init(void)
{
    uint8_t chip_id = 0;
    uint8_t addr_list[2];
    uint8_t i;

    s_bmp280_addr = 0;
    addr_list[0] = APP_BMP280_ADDR_PRIMARY;
    addr_list[1] = APP_BMP280_ADDR_SECONDARY;

    /* 1. 扫描两个可能的地址 */
    for (i = 0; i < 2u; i++)
    {
        if (BSP_I2C_Ping(addr_list[i]) == 0)
        {
            if (BSP_I2C_ReadRegs(addr_list[i], BMP280_REG_CHIPID, &chip_id, 1) == 0)
            {
                if (chip_id == BMP280_CHIPID_BMP280 ||
                    chip_id == BMP280_CHIPID_BME280 ||
                    chip_id == BMP280_CHIPID_SAMPLE)
                {
                    s_bmp280_addr = addr_list[i];
                    break;
                }
            }
        }
    }

    if (s_bmp280_addr == 0)
    {
        return 1;
    }

    /* 2. 读标定参数 */
    if (bmp280_read_calib() != 0)
    {
        s_bmp280_addr = 0;
        return 1;
    }

    /* 3. 配置：待机 500ms + IIR 滤波 x4 */
    if (BSP_I2C_WriteReg(s_bmp280_addr, BMP280_REG_CONFIG, 0x88) != 0)
    {
        s_bmp280_addr = 0;
        return 1;
    }

    /* 4. 温度 x2 / 压力 x16 过采样，正常模式连续转换 */
    if (BSP_I2C_WriteReg(s_bmp280_addr, BMP280_REG_CTRL_MEAS, 0x57) != 0)
    {
        s_bmp280_addr = 0;
        return 1;
    }

    /* 第一次转换要等一会儿 */
    HAL_Delay(50);

    return 0;
}

uint8_t BMP280_IsPresent(void)
{
    return (s_bmp280_addr != 0) ? 1u : 0u;
}

uint8_t BMP280_GetAddress(void)
{
    return s_bmp280_addr;
}

uint8_t BMP280_Read(uint32_t *press_pa, int16_t *temp_x10)
{
    uint8_t buf[6];
    int32_t adc_p;
    int32_t adc_t;
    int32_t t001;
    uint32_t p_pa;

    if (s_bmp280_addr == 0)
    {
        return 1;
    }

    BSP_I2C_Lock();
    if (BSP_I2C_ReadRegs(s_bmp280_addr, BMP280_REG_PRESS_MSB, buf, 6) != 0)
    {
        BSP_I2C_Unlock();
        return 1;
    }
    BSP_I2C_Unlock();

    adc_p = ((int32_t)buf[0] << 12) | ((int32_t)buf[1] << 4) | ((int32_t)buf[2] >> 4);
    adc_t = ((int32_t)buf[3] << 12) | ((int32_t)buf[4] << 4) | ((int32_t)buf[5] >> 4);

    t001 = bmp280_compensate_t(adc_t);
    p_pa = bmp280_compensate_p(adc_p);

    if (press_pa != NULL)
    {
        *press_pa = p_pa;
    }
    if (temp_x10 != NULL)
    {
        *temp_x10 = (int16_t)(t001 / 10);   /* 0.01℃ -> 0.1℃ */
    }

    return (p_pa == 0u) ? 1u : 0u;
}
