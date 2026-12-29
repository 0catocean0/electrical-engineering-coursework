#include <assert.h>
#include <stdio.h>
#include <string.h>

#define main stm32_entry
#include "../src/main.c"
#undef main

static uint8_t key_levels, display_page, display_col;
static uint8_t oled_ram[8][128], rtc_ram[32], eeprom_record[8];
static uint16_t tone;

void board_init(void) {}
uint32_t board_millis(void) { return 0; }
void board_watchdog_feed(void) {}
void board_delay_us(uint32_t us) { (void)us; }
uint8_t board_keys(void) { return key_levels; }
void board_buzzer(uint16_t frequency) { tone = frequency; }
bool sensor_poll(Sensor *s, uint32_t now) { (void)s; (void)now; return false; }

bool i2c_write(uint8_t addr, const uint8_t *data, uint16_t size)
{
    if (addr == 0x3c) {
        if (size == 4 && data[0] == 0 && (data[1] & 0xf8) == 0xb0) {
            display_page = data[1] & 7u;
            display_col = (uint8_t)((data[3] & 15u) * 16 + (data[2] & 15u));
        }
        if (size > 1 && data[0] == 0x40) {
            assert(display_col + size - 1 <= 128);
            memcpy(oled_ram[display_page] + display_col, data + 1, size - 1);
        }
        return true;
    }
    if (addr == RTC_ADDR) {
        assert(size > 1 && (unsigned)data[0] + size - 1u <= sizeof rtc_ram);
        memcpy(rtc_ram + data[0], data + 1, size - 1);
        return true;
    }
    if (addr == SETTINGS_ADDR) {
        assert(size == 10 && data[0] == 0x0f && data[1] == 0xc0);
        memcpy(eeprom_record, data + 2, sizeof eeprom_record);
        return true;
    }
    return false;
}

bool i2c_read_reg(uint8_t addr, const uint8_t *reg, uint8_t reg_size, uint8_t *data, uint8_t size)
{
    if (addr == RTC_ADDR) {
        assert(reg_size == 1 && reg[0] + size <= sizeof rtc_ram);
        memcpy(data, rtc_ram + reg[0], size);
        return true;
    }
    if (addr == SETTINGS_ADDR) {
        assert(reg_size == 2 && reg[0] == 0x0f && reg[1] == 0xc0 && size == sizeof eeprom_record);
        memcpy(data, eeprom_record, size);
        return true;
    }
    return false;
}

static void press(uint8_t key)
{
    static uint32_t ms;
    key_levels = key;
    keys_poll(ms);
    keys_poll(ms + 10);
    keys_poll(ms + 28);
    key_levels = 0;
    keys_poll(ms + 31);
    keys_poll(ms + 56);
    ms += 80;
}

int main(void)
{
    DateTime initial = {2026, 11, 20, 23, 30, 0};
    rtc_encode(initial, rtc_ram);
    rtc_ok = rtc_read();
    assert(rtc_ok);
    load_settings();
    assert(eeprom_ok && alarm.duration == 15 && !alarm.enabled);
    assert(oled_begin());

    press(KEY_UP);
    assert(zone_index == 1);
    press(KEY_DOWN);
    assert(zone_index == 0 && world_time(NULL).hour == 0);
    puts("Application: dual-zone time and timezone keys passed.");

    press(KEY_SET); press(KEY_SET);
    assert(screen == CLOCK_EDIT);
    for (int i = 0; i < 4; ++i) press(KEY_SET);
    press(KEY_UP); press(KEY_SET); press(KEY_SET);
    assert(screen == HOME && rtc_read() && local.minute == 31);
    press(KEY_SET); press(KEY_SET); press(KEY_UP); press(KEY_BACK);
    assert(rtc_read() && local.year == 2026);
    puts("Application: debounced keys and RTC edit/cancel passed.");

    /* Test 3 melodies (01 CHIME / 02 PULSE / 03 STAR) + EEPROM persistence */
    press(KEY_SET); press(KEY_UP); press(KEY_UP); press(KEY_SET);
    assert(screen == ALARM_EDIT);
    press(KEY_UP); press(KEY_SET); /* ENABLE -> ON */
    press(KEY_UP); press(KEY_SET); /* HOUR -> 8 */
    press(KEY_UP); press(KEY_SET); /* MINUTE -> 1 */
    press(KEY_UP); /* tune 0 -> 1 (PULSE) */
    assert(alarm_preview && edited_alarm.tune == 1);
    sound(alarm_preview_ms);
    assert(tone == 2349);
    press(KEY_UP); /* tune 1 -> 2 (STAR) */
    assert(alarm_preview && edited_alarm.tune == 2);
    sound(alarm_preview_ms + 800);
    assert(tone == 3520);
    press(KEY_SET); press(KEY_UP); press(KEY_UP); press(KEY_SET);
    assert(screen == HOME && alarm.enabled && alarm.hour == 8 && alarm.minute == 1 && alarm.duration == 60 && alarm.tune == 2);
    alarm = (AlarmSettings){0}; load_settings();
    assert(alarm.enabled && alarm.hour == 8 && alarm.minute == 1 && alarm.duration == 60 && alarm.tune == 2);

    /* Daily alarm trigger & stop */
    local.hour = 8; local.minute = 1;
    alarm_update(&alarm_state, alarm, local, 3000);
    sound(3000);
    assert(alarm_state.ringing && tone != 0);
    press(KEY_BACK);
    sound(3500);
    assert(!alarm_state.ringing && tone == 0);
    puts("Application: 3 alarm melodies, preview, duration, EEPROM persistence and stop passed.");

    /* 3-second quick alarm shortcut on HOME (works even when daily alarm is OFF) */
    alarm.enabled = false;
    press(KEY_BACK);
    assert(screen == HOME && quick_alarm_pending && !quick_alarm_ringing);
    uint32_t qfire = quick_alarm_fire_ms;
    quick_alarm_update(qfire - 1u);
    assert(quick_alarm_pending && !quick_alarm_ringing);
    quick_alarm_update(qfire);
    sound(qfire + 800u);
    assert(!quick_alarm_pending && quick_alarm_ringing && tone == 3520);
    press(KEY_BACK);
    sound(qfire + 900u);
    assert(!quick_alarm_ringing && tone == 0);
    press(KEY_BACK);
    assert(quick_alarm_pending);
    press(KEY_BACK);
    assert(!quick_alarm_pending && !quick_alarm_ringing);
    puts("Application: 3-second quick alarm shortcut (trigger/stop/cancel) passed.");

    /* DHT11 formatting & OLED refresh */
    sensor = (Sensor){.tenths = 243, .humidity = 62, .valid = true};
    char reading[17];
    sensor_line(reading);
    assert(strcmp(reading, "T   24.3C H062%") == 0);
    draw_screen(4000);
    assert(oled_refresh());
    puts("Application: DHT11 formatting and OLED refresh passed.");
    return 0;
}
