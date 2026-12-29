/* clock.h - 日期时间、世界时区、DS3231 格式转换和闹钟判断接口 */
#ifndef CLOCK_H
#define CLOCK_H

#include <stdbool.h>
#include <stdint.h>

/* 24 小时制日期时间 */
typedef struct {
    uint16_t year;
    uint8_t month, day, hour, minute, second;
} DateTime;

/* 闹钟参数（掉电保存在 AT24C32 里） */
typedef struct {
    uint8_t hour;     /* 小时 0~23 */
    uint8_t minute;   /* 分钟 0~59 */
    uint8_t tune;     /* 铃声编号：0=CHIME, 1=PULSE, 2=STAR */
    uint8_t duration; /* 响多久：15 / 30 / 60 秒 */
    bool enabled;     /* 开关 */
} AlarmSettings;

/* 闹钟运行状态 */
typedef struct {
    uint32_t last_minute; /* 上次响铃是哪一分钟，避免同一分钟反复响 */
    uint32_t started_ms;  /* 开始响铃时的毫秒数 */
    bool ringing;         /* 是否正在响 */
} AlarmState;

uint8_t days_in_month(uint16_t year, uint8_t month);
bool datetime_valid(DateTime time);
uint8_t weekday(DateTime time);
DateTime shift_minutes(DateTime time, int16_t minutes, int8_t *day_delta);
uint32_t minute_key(DateTime time);
bool rtc_decode(const uint8_t regs[7], DateTime *time);
void rtc_encode(DateTime time, uint8_t regs[7]);
void alarm_update(AlarmState *state, AlarmSettings settings, DateTime time, uint32_t now_ms);
uint8_t crc8_maxim(const uint8_t *bytes, uint32_t count); /* CRC-8 校验，给 AT24C32 存档用 */

#endif
