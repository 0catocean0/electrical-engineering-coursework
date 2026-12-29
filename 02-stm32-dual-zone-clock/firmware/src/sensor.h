/* sensor.h - DHT11 温湿度传感器数据结构和读取函数声明 */
#ifndef SENSOR_H
#define SENSOR_H

#include <stdbool.h>
#include <stdint.h>

/* DHT11 采样状态和最近一次测到的温湿度 */
typedef struct {
    uint32_t due_ms;   /* 下次读传感器的时间点（每 3 秒读一次） */
    int16_t  tenths;   /* 温度乘 10，比如 232 表示 23.2℃ */
    uint8_t  humidity; /* 湿度百分比（0~100%） */
    uint8_t  failures; /* 连续读失败次数 */
    bool     valid;    /* 当前温湿度数据能不能用 */
} Sensor;

bool sensor_poll(Sensor *sensor, uint32_t now_ms);

#endif
