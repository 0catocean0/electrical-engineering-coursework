/* board.h - 底层硬件操作函数声明 */
#ifndef BOARD_H
#define BOARD_H

#include <stdbool.h>
#include <stdint.h>

/* 四个按键对应的位，board_keys() 返回 1 表示按下 */
enum {
    KEY_SET  = 1, /* PB12：设置/确认 */
    KEY_UP   = 2, /* PB13：上调 */
    KEY_DOWN = 4, /* PB14：下调 */
    KEY_BACK = 8  /* PB15：返回/取消，主界面按一下触发 3 秒快捷闹钟 */
};

void board_init(void);                                /* 初始化时钟、IO 口、计时器和看门狗 */
uint32_t board_millis(void);                          /* 获取开机后经过的毫秒数 */
uint32_t board_counter_us(void);                      /* 读取当前计数值（用于计算耗时） */
uint32_t board_elapsed_us(uint32_t mark);             /* 计算从 mark 到现在过了多少微秒 */
void board_delay_us(uint32_t us);                     /* 微秒延时 */
void board_watchdog_feed(void);                       /* 喂看门狗，防止程序卡死 */
uint8_t board_keys(void);                             /* 读取四个按键状态 */
void board_buzzer(uint16_t frequency);                /* 设置蜂鸣器频率（Hz），填 0 表示停响 */
void board_sensor_drive(bool low);                    /* 控制 DHT11 数据脚（true 拉低，false 松开） */
bool board_sensor_high(void);                         /* 读取 DHT11 数据脚是不是高电平 */
bool i2c_write(uint8_t addr, const uint8_t *bytes, uint16_t size);
bool i2c_read_reg(uint8_t addr, const uint8_t *reg, uint8_t reg_size, uint8_t *bytes, uint8_t size);

#endif
