/* clock.c - 日历计算、时区换算、DS3231 BCD 转换和闹钟判断 */
#include "clock.h"

/* 查某年某月有多少天（2 月要看是不是闰年） */
uint8_t days_in_month(uint16_t year, uint8_t month)
{
    static const uint8_t len[] = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31};
    bool leap;

    if (month < 1 || month > 12) {
        return 0;
    }
    leap = (year % 4 == 0) && (year % 100 != 0 || year % 400 == 0);
    if (month == 2 && leap) {
        return 29;
    }
    return len[month - 1];
}

/* 检查日期时间数值有没有越界 */
bool datetime_valid(DateTime t)
{
    if (t.year < 1999 || t.year > 2100) {
        return false;
    }
    if (t.day == 0 || t.day > days_in_month(t.year, t.month)) {
        return false;
    }
    if (t.hour >= 24 || t.minute >= 60 || t.second >= 60) {
        return false;
    }
    return true;
}

/* 计算距离 1999-01-01 过了多少天（那天是周五，后面用来算星期） */
static uint32_t ordinal(DateTime t)
{
    uint32_t n = 0;
    for (uint16_t y = 1999; y < t.year; ++y) {
        n += 337u + days_in_month(y, 2);
    }
    for (uint8_t m = 1; m < t.month; ++m) {
        n += days_in_month(t.year, m);
    }
    return n + t.day - 1u;
}

/* 算星期几：0 是周日，1~6 是周一到周六 */
uint8_t weekday(DateTime t)
{
    return (uint8_t)((ordinal(t) + 5u) % 7u);
}

/* 给每一分钟编一个不重复的号，防止同一分钟内停铃后又响 */
uint32_t minute_key(DateTime t)
{
    return (ordinal(t) * 24u + t.hour) * 60u + t.minute;
}

/* 按时差（分钟）换算世界时间，day_delta 返回跨了几天（-1 / 0 / +1） */
DateTime shift_minutes(DateTime t, int16_t shift, int8_t *day_delta)
{
    int minutes = t.hour * 60 + t.minute + shift;
    int8_t delta = 0;

    while (minutes < 0) {
        minutes += 1440;
        delta--;
        t.day--;
        if (t.day == 0) {
            t.month--;
            if (t.month == 0) {
                t.month = 12;
                t.year--;
            }
            t.day = days_in_month(t.year, t.month);
        }
    }
    while (minutes >= 1440) {
        minutes -= 1440;
        delta++;
        t.day++;
        if (t.day > days_in_month(t.year, t.month)) {
            t.day = 1;
            t.month++;
            if (t.month > 12) {
                t.month = 1;
                t.year++;
            }
        }
    }
    t.hour = (uint8_t)(minutes / 60);
    t.minute = (uint8_t)(minutes % 60);
    if (day_delta) {
        *day_delta = delta;
    }
    return t;
}

/* BCD 码和普通十进制数互转（DS3231 寄存器存的是 BCD 码） */
static uint8_t from_bcd(uint8_t x)
{
    uint8_t hi = (uint8_t)(x >> 4);
    uint8_t lo = (uint8_t)(x & 0x0fu);
    if (hi > 9u || lo > 9u) {
        return 255;
    }
    return (uint8_t)(hi * 10u + lo);
}

static uint8_t to_bcd(uint8_t x)
{
    return (uint8_t)((x / 10u) * 16u + (x % 10u));
}

/* 把从 DS3231 读出的 7 个字节转成 DateTime（12/24 小时制都能读） */
bool rtc_decode(const uint8_t r[7], DateTime *t)
{
    DateTime d = {0};

    if ((r[0] & 0x80) || (r[5] & 0x80)) {
        return false;
    }
    d.second = from_bcd(r[0]);
    d.minute = from_bcd(r[1] & 0x7f);
    if (r[2] & 0x40) {
        uint8_t h12 = from_bcd(r[2] & 0x1f);
        if (h12 == 0 || h12 > 12) {
            return false;
        }
        d.hour = (uint8_t)(h12 % 12);
        if (r[2] & 0x20) {
            d.hour = (uint8_t)(d.hour + 12);
        }
    } else {
        d.hour = from_bcd(r[2] & 0x3f);
    }
    d.day = from_bcd(r[4] & 0x3f);
    d.month = from_bcd(r[5] & 0x1f);
    d.year = (uint16_t)(2000u + from_bcd(r[6]));
    if (d.year > 2099 || !datetime_valid(d)) {
        return false;
    }
    *t = d;
    return true;
}

/* 把 DateTime 转成 7 个字节准备写回 DS3231 */
void rtc_encode(DateTime t, uint8_t r[7])
{
    r[0] = to_bcd(t.second);
    r[1] = to_bcd(t.minute);
    r[2] = to_bcd(t.hour);
    r[3] = (uint8_t)(weekday(t) + 1u); /* DS3231 星期存 1~7 */
    r[4] = to_bcd(t.day);
    r[5] = to_bcd(t.month);
    r[6] = to_bcd((uint8_t)(t.year - 2000u));
}

/* 检查每日闹钟要不要响，响够时间自动停 */
void alarm_update(AlarmState *state, AlarmSettings settings, DateTime time, uint32_t now_ms)
{
    uint32_t key = minute_key(time);

    if (!settings.enabled) {
        state->ringing = false;
        return;
    }
    if (state->ringing && now_ms - state->started_ms >= settings.duration * 1000u) {
        state->ringing = false;
    }
    if (time.hour == settings.hour && time.minute == settings.minute && key != state->last_minute) {
        state->ringing = true;
        state->last_minute = key;
        state->started_ms = now_ms;
    }
}

/* CRC-8 校验：用来检查 AT24C32 读出来的设置有没有出错 */
uint8_t crc8_maxim(const uint8_t *bytes, uint32_t count)
{
    uint8_t crc = 0;
    for (uint32_t i = 0; i < count; ++i) {
        crc ^= bytes[i];
        for (uint8_t b = 0; b < 8; ++b) {
            if (crc & 1) {
                crc = (uint8_t)((crc >> 1) ^ 0x8c);
            } else {
                crc = (uint8_t)(crc >> 1);
            }
        }
    }
    return crc;
}
