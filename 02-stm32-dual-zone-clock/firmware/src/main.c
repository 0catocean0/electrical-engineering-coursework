/* main.c - 电子钟主程序：按键菜单、界面显示、闹钟播放和主循环 */
#include "board.h"
#include "clock.h"
#include "display.h"
#include "sensor.h"
#include "build_time.h"

/* 6 个世界城市时区，utc_minutes 是相对协调世界时 UTC 的分钟差 */
typedef struct {
    const char *name;
    int16_t utc_minutes;
} Zone;

static const Zone zones[] = {
    {"TOK",  540}, /* 东京 UTC+9 */
    {"UTC",    0}, /* 协调世界时 UTC+0 */
    {"NYC", -300}, /* 纽约 UTC-5 */
    {"HNL", -600}, /* 檀香山 UTC-10 */
    {"DEL",  330}, /* 新德里 UTC+5:30 */
    {"DXB",  240}, /* 迪拜 UTC+4 */
};

static const uint8_t durations[] = {15, 30, 60}; /* 闹钟响铃时长三挡（秒） */
static const char *const week[] = {"SUN", "MON", "TUE", "WED", "THU", "FRI", "SAT"};
static const char *const menu_items[] = {"SET CLOCK", "WORLD ZONE", "ALARM", "STATUS"};
static const char *const clock_fields[] = {"YEAR", "MONTH", "DAY", "HOUR", "MINUTE", "SECOND"};
static const char *const alarm_fields[] = {"ENABLE", "HOUR", "MINUTE", "MELODY", "DURATION"};
static const char *const tune_names[] = {"CHIME", "PULSE", "STAR"};

enum {
    RTC_ADDR      = 0x68, /* DS3231 时钟芯片的 I2C 地址 */
    SETTINGS_ADDR = 0x57, /* AT24C32 存储芯片的 I2C 地址 */
    ZONE_COUNT    = sizeof zones / sizeof zones[0],
    TUNE_COUNT    = sizeof tune_names / sizeof tune_names[0],
};

/* 屏幕上的 6 个界面 */
typedef enum {
    HOME,
    TOP_MENU,
    CLOCK_EDIT,
    ZONE_EDIT,
    ALARM_EDIT,
    STATUS_SCREEN
} Screen;

static Screen screen;
static uint8_t cursor, zone_index, pending_zone;
static DateTime local, edited;
static bool rtc_ok, oled_ok, eeprom_ok, settings_loaded;
static AlarmSettings alarm = {7, 0, 0, 15, false}, edited_alarm;
static AlarmState alarm_state = {UINT32_MAX, 0, false};
static Sensor sensor = {.due_ms = 1500}; /* 上电 1.5 秒后再读第一次 DHT11 */
static uint8_t raw_keys, stable_keys;
static uint32_t raw_changed_ms, rtc_due, render_due, next_oled_try;
static uint32_t alarm_preview_ms, buzzer_test_ms, quick_alarm_fire_ms;
static bool alarm_preview, buzzer_test_on, quick_alarm_pending, quick_alarm_ringing;

/* 判断定时时间到了没有（强转成有符号数减法，避免毫秒计数溢出出错） */
static bool time_due(uint32_t now, uint32_t due)
{
    return (int32_t)(now - due) >= 0;
}

static DateTime build_date(void)
{
    return (DateTime){BUILD_YEAR, BUILD_MONTH, BUILD_DAY, BUILD_HOUR, BUILD_MINUTE, BUILD_SECOND};
}

/* 在 [lo, hi] 范围内循环加 1 或减 1，调年/月/日/时/分/秒和切菜单都用它 */
static uint8_t wrap(uint8_t v, uint8_t lo, uint8_t hi, int dir)
{
    if (dir > 0) {
        if (v >= hi) {
            return lo;
        }
        return (uint8_t)(v + 1);
    }
    if (v <= lo) {
        return hi;
    }
    return (uint8_t)(v - 1);
}

/* ----------------- 读写 DS3231 时钟和 AT24C32 存储 ----------------- */

/* 把时间写进 DS3231，顺便把停振标志位 OSF（0x0F 寄存器最高位）清掉 */
static bool rtc_store(DateTime time)
{
    uint8_t buf[8] = {0};
    uint8_t reg = 0x0f;
    uint8_t st = 0;

    rtc_encode(time, buf + 1);
    if (!i2c_write(RTC_ADDR, buf, sizeof buf)) {
        return false;
    }
    if (!i2c_read_reg(RTC_ADDR, &reg, 1, &st, 1)) {
        return false;
    }
    uint8_t clear[] = {reg, (uint8_t)(st & ~0x80u)};
    return i2c_write(RTC_ADDR, clear, sizeof clear);
}

/* 读 DS3231 当前时间；如果芯片断过电停振了，就先写入编译时间 */
static bool rtc_read(void)
{
    uint8_t first = 0;
    uint8_t reg = 0x0f;
    uint8_t st = 0;
    uint8_t r[7];

    if (!i2c_read_reg(RTC_ADDR, &first, 1, r, sizeof r)) {
        return false;
    }
    if (!i2c_read_reg(RTC_ADDR, &reg, 1, &st, 1)) {
        return false;
    }
    if (!rtc_decode(r, &local) || (st & 0x80)) {
        local = build_date();
        if (!rtc_store(local)) {
            return false;
        }
    }
    return true;
}

/* 开机从 AT24C32 的 0x0FC0 地址读回上次保存的时区和闹钟 */
static void load_settings(void)
{
    uint8_t reg[] = {0x0f, 0xc0};
    uint8_t d[8];

    eeprom_ok = i2c_read_reg(SETTINGS_ADDR, reg, sizeof reg, d, sizeof d);
    if (!eeprom_ok || d[0] != 0xc7 || d[7] != crc8_maxim(d, 7)) {
        return; /* 标记字节或校验不对，就用默认设置 */
    }
    if (d[1] >= ZONE_COUNT || d[2] > 23 || d[3] > 59 || d[4] >= TUNE_COUNT || d[6] > 1) {
        return;
    }
    if (d[5] != 15 && d[5] != 30 && d[5] != 60) {
        return;
    }
    zone_index = d[1];
    alarm = (AlarmSettings){d[2], d[3], d[4], d[5], d[6] != 0};
}

/* 把当前时区和闹钟存进 AT24C32，掉电不丢 */
static void save_settings(void)
{
    if (!eeprom_ok) {
        return;
    }
    uint8_t p[] = {
        0x0f, 0xc0, 0xc7,
        zone_index, alarm.hour, alarm.minute, alarm.tune, alarm.duration, alarm.enabled, 0
    };
    p[9] = crc8_maxim(p + 2, 7);
    if (!i2c_write(SETTINGS_ADDR, p, sizeof p)) {
        eeprom_ok = false;
    }
}

/* ----------------- 按键修改参数和 3 秒快捷闹钟 ----------------- */

static void edit_time(int dir)
{
    switch (cursor) {
    case 0:
        edited.year = (uint16_t)(2000 + wrap((uint8_t)(edited.year - 2000), 0, 99, dir));
        break;
    case 1:
        edited.month = wrap(edited.month, 1, 12, dir);
        break;
    case 2:
        edited.day = wrap(edited.day, 1, days_in_month(edited.year, edited.month), dir);
        break;
    case 3:
        edited.hour = wrap(edited.hour, 0, 23, dir);
        break;
    case 4:
        edited.minute = wrap(edited.minute, 0, 59, dir);
        break;
    case 5:
        edited.second = wrap(edited.second, 0, 59, dir);
        break;
    }
    /* 比如从 31 号切到 2 月，自动把日期压到当月最后一天 */
    uint8_t max_d = days_in_month(edited.year, edited.month);
    if (edited.day > max_d) {
        edited.day = max_d;
    }
}

static void edit_alarm(int dir, uint32_t now)
{
    switch (cursor) {
    case 0:
        edited_alarm.enabled = !edited_alarm.enabled;
        break;
    case 1:
        edited_alarm.hour = wrap(edited_alarm.hour, 0, 23, dir);
        break;
    case 2:
        edited_alarm.minute = wrap(edited_alarm.minute, 0, 59, dir);
        break;
    case 3:
        /* 切闹钟音乐的时候立刻试听 1.6 秒 */
        edited_alarm.tune = wrap(edited_alarm.tune, 0, TUNE_COUNT - 1, dir);
        alarm_preview = true;
        alarm_preview_ms = now;
        break;
    case 4: {
        uint8_t i = 0;
        if (edited_alarm.duration == 30) {
            i = 1;
        } else if (edited_alarm.duration == 60) {
            i = 2;
        }
        edited_alarm.duration = durations[wrap(i, 0, 2, dir)];
        break;
    }
    }
}

/* 3 秒快捷闹钟：倒计时到点就响，响满设定秒数自己停 */
static void quick_alarm_update(uint32_t now)
{
    if (quick_alarm_pending && time_due(now, quick_alarm_fire_ms)) {
        quick_alarm_pending = false;
        quick_alarm_ringing = true;
        alarm_state.started_ms = now;
    }
    if (quick_alarm_ringing && now - alarm_state.started_ms >= alarm.duration * 1000u) {
        quick_alarm_ringing = false;
    }
}

/* 按下某个按键后，根据当前界面做对应动作 */
static void key_action(uint8_t key, uint32_t now)
{
    /* 响铃的时候按返回键直接停响 */
    if ((alarm_state.ringing || quick_alarm_ringing) && key == KEY_BACK) {
        alarm_state.ringing = false;
        quick_alarm_ringing = false;
        return;
    }

    int dir = 0;
    if (key == KEY_UP) {
        dir = 1;
    } else if (key == KEY_DOWN) {
        dir = -1;
    }

    if (screen == HOME) {
        if (key == KEY_SET) {
            screen = TOP_MENU;
            cursor = 0;
        } else if (key == KEY_BACK) {
            /* 主界面按返回键：开/关 3 秒快捷闹钟倒计时 */
            quick_alarm_pending = !quick_alarm_pending;
            quick_alarm_fire_ms = now + 3000u;
        } else if (dir != 0) {
            /* 主界面按上下键直接切世界城市 */
            zone_index = wrap(zone_index, 0, ZONE_COUNT - 1, dir);
            save_settings();
        }
    } else if (screen == STATUS_SCREEN) {
        if (key == KEY_BACK || key == KEY_SET) {
            screen = HOME;
        } else if (key == KEY_UP) {
            /* 状态页按上调键试一下蜂鸣器 */
            buzzer_test_on = true;
            buzzer_test_ms = now;
        }
    } else if (screen == TOP_MENU) {
        if (key == KEY_BACK) {
            screen = HOME;
        } else if (dir != 0) {
            cursor = wrap(cursor, 0, 3, dir);
        } else if (key == KEY_SET) {
            static const Screen pages[] = {CLOCK_EDIT, ZONE_EDIT, ALARM_EDIT, STATUS_SCREEN};
            screen = pages[cursor];
            cursor = 0;
            edited = rtc_ok ? local : build_date();
            pending_zone = zone_index;
            edited_alarm = alarm;
        }
    } else if (key == KEY_BACK) {
        /* 各个设置界面按返回键直接放弃修改回主界面 */
        alarm_preview = false;
        screen = HOME;
    } else if (screen == CLOCK_EDIT) {
        if (dir != 0) {
            edit_time(dir);
        } else if (key == KEY_SET && ++cursor == 6) {
            if (rtc_store(edited)) {
                local = edited;
            }
            rtc_due = now;
            screen = HOME;
        }
    } else if (screen == ZONE_EDIT) {
        if (dir != 0) {
            pending_zone = wrap(pending_zone, 0, ZONE_COUNT - 1, dir);
        } else if (key == KEY_SET) {
            zone_index = pending_zone;
            save_settings();
            screen = HOME;
        }
    } else if (screen == ALARM_EDIT) {
        if (dir != 0) {
            edit_alarm(dir, now);
        } else if (key == KEY_SET && ++cursor == 5) {
            alarm = edited_alarm;
            alarm_preview = false;
            save_settings();
            screen = HOME;
        }
    }
}

/* 按键消抖：电平稳定 25ms 才算真正按下，且一次只认单键 */
static void keys_poll(uint32_t now)
{
    uint8_t read = board_keys();
    if (read != raw_keys) {
        raw_keys = read;
        raw_changed_ms = now;
    }
    if (read == stable_keys || now - raw_changed_ms < 25) {
        return;
    }
    uint8_t pressed = (uint8_t)(read & ~stable_keys);
    stable_keys = read;
    if (pressed == KEY_SET || pressed == KEY_UP || pressed == KEY_DOWN || pressed == KEY_BACK) {
        key_action(pressed, now);
    }
}

/* ----------------- 文字格式化、画界面和播闹钟音乐 ----------------- */

/* 把数字 n 转成固定 count 位字符串，不够前面补 0 */
static void digits(char *out, unsigned n, uint8_t count)
{
    while (count > 0) {
        count--;
        out[count] = (char)('0' + n % 10);
        n /= 10;
    }
}

static void hhmmss(char out[9], DateTime t)
{
    digits(out, t.hour, 2);
    out[2] = ':';
    digits(out + 3, t.minute, 2);
    out[5] = ':';
    digits(out + 6, t.second, 2);
    out[8] = 0;
}

static void date_line(char out[15], DateTime t)
{
    const char *w = week[weekday(t)];
    digits(out, t.year, 4);
    out[4] = '-';
    digits(out + 5, t.month, 2);
    out[7] = '-';
    digits(out + 8, t.day, 2);
    out[10] = ' ';
    out[11] = w[0];
    out[12] = w[1];
    out[13] = w[2];
    out[14] = 0;
}

/* 拼出底行温湿度文字，比如 "T   23.2C H058%" */
static void sensor_line(char out[17])
{
    static const char empty[] = "T ----.-C H---%";
    for (uint8_t i = 0; i < sizeof empty; ++i) {
        out[i] = empty[i];
    }
    if (!sensor.valid) {
        return;
    }
    int n = sensor.tenths;
    if (n < 0) {
        out[2] = '-';
        n = -n;
    } else {
        out[2] = ' ';
    }
    digits(out + 3, (unsigned)n / 10, 3);
    out[6] = '.';
    out[7] = (char)('0' + n % 10);
    if (out[3] == '0') {
        out[3] = ' ';
    }
    if (out[3] == ' ' && out[4] == '0') {
        out[4] = ' ';
    }
    digits(out + 11, sensor.humidity, 3);
}

/* 由北京时间（UTC+8，即 480 分钟）换算出所选世界城市时间 */
static DateTime world_time(int8_t *delta)
{
    return shift_minutes(local, (int16_t)(zones[zone_index].utc_minutes - 480), delta);
}

static void draw_home(uint32_t now)
{
    char line[17], time[9];
    int8_t delta = 0;

    if (rtc_ok) {
        date_line(line, local);
        oled_text(0, 0, line, 1);
    } else {
        oled_text(0, 0, "RTC CHECK J2", 1);
    }

    oled_text(0, 15, "BEI", 1);
    oled_text(0, 34, zones[zone_index].name, 1);
    if (rtc_ok) {
        hhmmss(time, local);
        oled_text(19, 11, time, 2);
        hhmmss(time, world_time(&delta));
        oled_text(19, 30, time, 2);
    } else {
        oled_text(19, 11, "--:--:--", 2);
        oled_text(19, 30, "--:--:--", 2);
    }
    if (delta != 0) {
        oled_text(115, 34, delta < 0 ? "-1" : "+1", 1);
    }

    sensor_line(line);
    oled_text(0, 52, line, 1);

    /* 右下角显示闹钟状态：响铃 RING / 倒计时 A 3S / 普通 A ON 或 AOFF */
    if (alarm_state.ringing || quick_alarm_ringing) {
        oled_text(103, 52, "RING", 1);
    } else if (quick_alarm_pending) {
        uint32_t rem_ms = 0;
        if (!time_due(now, quick_alarm_fire_ms)) {
            rem_ms = quick_alarm_fire_ms - now;
        }
        uint8_t s = (uint8_t)((rem_ms + 999u) / 1000u);
        if (s < 1u) {
            s = 1u;
        } else if (s > 3u) {
            s = 3u;
        }
        char cd[5] = {'A', ' ', (char)('0' + s), 'S', 0};
        oled_text(103, 52, cd, 1);
    } else {
        oled_text(103, 52, alarm.enabled ? "A ON" : "AOFF", 1);
    }
}

static void draw_screen(uint32_t now)
{
    char v[17];
    oled_clear();
    switch (screen) {
    case HOME:
        draw_home(now);
        break;
    case TOP_MENU:
        for (uint8_t i = 0; i < 4; ++i) {
            if (i == cursor) {
                oled_text(0, (uint8_t)(i * 15), ">", 1);
            }
            oled_text(10, (uint8_t)(i * 15), menu_items[i], 1);
        }
        break;
    case CLOCK_EDIT:
        oled_text(0, 0, "EDIT CLOCK", 1);
        date_line(v, edited);
        oled_text(0, 14, v, 1);
        hhmmss(v, edited);
        oled_text(0, 27, v, 2);
        oled_text(0, 49, "UP/DN", 1);
        oled_text(39, 49, clock_fields[cursor], 1);
        oled_text(0, 57, cursor == 5 ? "SET SAVE  BACK CANCEL" : "SET NEXT  BACK CANCEL", 1);
        break;
    case ZONE_EDIT: {
        int16_t off = zones[pending_zone].utc_minutes;
        oled_text(0, 0, "WORLD FIXED UTC", 1);
        oled_text(0, 15, zones[pending_zone].name, 2);
        if (off < 0) {
            v[0] = '-';
            off = (int16_t)-off;
        } else {
            v[0] = '+';
        }
        digits(v + 1, (unsigned)off / 60, 2);
        v[3] = ':';
        digits(v + 4, (unsigned)off % 60, 2);
        v[6] = 0;
        oled_text(0, 36, v, 1);
        oled_text(0, 54, "SET SAVE  BACK CANCEL", 1);
        break;
    }
    case ALARM_EDIT:
        oled_text(0, 0, "DAILY ALARM BEI", 1);
        oled_text(0, 13, alarm_fields[cursor], 1);
        if (cursor == 0) {
            oled_text(0, 27, edited_alarm.enabled ? "ON" : "OFF", 2);
        } else {
            unsigned n = 0;
            if (cursor == 1) {
                n = edited_alarm.hour;
            } else if (cursor == 2) {
                n = edited_alarm.minute;
            } else if (cursor == 3) {
                n = edited_alarm.tune + 1u;
            } else {
                n = edited_alarm.duration;
            }
            digits(v, n, 2);
            v[2] = 0;
            oled_text(0, 27, v, 2);
            if (cursor == 3) {
                oled_text(28, 31, tune_names[edited_alarm.tune], 1);
            }
            if (cursor == 4) {
                oled_text(28, 31, "SECONDS", 1);
            }
        }
        oled_text(0, 54, cursor == 4 ? "SET SAVE  BACK CANCEL" : "SET NEXT  BACK CANCEL", 1);
        break;
    case STATUS_SCREEN:
        oled_text(0, 0, "CLOCK STATUS", 1);
        oled_text(0, 13, rtc_ok ? "J2 RTC OK" : "J2 RTC FAIL", 1);
        oled_text(0, 26, sensor.valid ? "J3 DHT11 OK" : "J3 DHT11 WAIT", 1);
        oled_text(0, 39, eeprom_ok ? "EEPROM OK" : "EEPROM OPTIONAL", 1);
        oled_text(0, 54, "UP BEEP    BACK HOME", 1);
        break;
    }
}

/* 三首闹钟音乐，每 200ms 换一个音符，0 表示停顿 */
static void sound(uint32_t now)
{
    static const uint16_t notes[TUNE_COUNT][8] = {
        {2093, 2637, 3136, 0, 3136, 2637, 2093, 0},    /* 01 CHIME：琶音 */
        {2349, 2349, 0, 2794, 2349, 1865, 0, 0},       /* 02 PULSE：双音脉冲 */
        {2093, 2093, 3136, 3136, 3520, 3520, 3136, 0}, /* 03 STAR：《小星星》 */
    };

    if (buzzer_test_on && now - buzzer_test_ms >= 700) {
        buzzer_test_on = false;
    }
    if (alarm_preview && now - alarm_preview_ms >= 1600) {
        alarm_preview = false;
    }

    if (alarm_state.ringing || quick_alarm_ringing) {
        uint8_t step = (uint8_t)(((now - alarm_state.started_ms) / 200u) % 8u);
        board_buzzer(notes[alarm.tune][step]);
    } else if (buzzer_test_on) {
        board_buzzer(2700);
    } else if (alarm_preview) {
        uint8_t step = (uint8_t)(((now - alarm_preview_ms) / 200u) % 8u);
        board_buzzer(notes[edited_alarm.tune][step]);
    } else {
        board_buzzer(0);
    }
}

/* ----------------- 主循环 ----------------- */
int main(void)
{
    board_init();
    next_oled_try = 60;

    for (;;) {
        uint32_t now = board_millis();
        board_watchdog_feed(); /* 喂狗 */
        keys_poll(now);        /* 扫描按键 */

        /* 每 220ms 读一次 DS3231，第一次读成功顺便从 AT24C32 读回设置 */
        if (time_due(now, rtc_due)) {
            rtc_due = now + 220;
            rtc_ok = rtc_read();
            if (rtc_ok && !settings_loaded) {
                load_settings();
                settings_loaded = true;
            }
        }

        /* 每 3 秒读一次 DHT11 温湿度 */
        sensor_poll(&sensor, now);

        /* 判断普通闹钟和 3 秒快捷闹钟，驱动蜂鸣器 */
        if (rtc_ok) {
            alarm_update(&alarm_state, alarm, local, now);
        } else {
            alarm_state.ringing = false;
        }
        quick_alarm_update(now);
        sound(now);

        /* OLED 没连上就隔 1.2 秒重试初始化，连上了就每 90ms 刷新变化区域 */
        if (!oled_ok && time_due(now, next_oled_try)) {
            next_oled_try = now + 1200;
            oled_ok = oled_begin();
        }
        if (oled_ok && time_due(now, render_due)) {
            render_due = now + 90;
            draw_screen(now);
            oled_ok = oled_refresh();
        }

        board_delay_us(1000);
    }
}
