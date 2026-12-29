#include "clock.h"
#include <assert.h>
#include <stdio.h>

static bool equal(DateTime a, DateTime b)
{
    return a.year == b.year && a.month == b.month && a.day == b.day &&
           a.hour == b.hour && a.minute == b.minute && a.second == b.second;
}

static void calendar_test(void)
{
    assert(days_in_month(2000, 2) == 29);
    assert(days_in_month(2026, 2) == 28);
    assert(days_in_month(2100, 2) == 28);
    assert(weekday((DateTime){2026,11,20,0,0,0}) == 5);
    assert(weekday((DateTime){2024,2,29,0,0,0}) == 4);
    const int16_t world_offsets[] = {60,-480,-780,-1080,-150,-240};
    unsigned days = 0;
    for (uint16_t year = 2000; year < 2100; ++year) {
        for (uint8_t month = 1; month <= 12; ++month) {
            for (uint8_t day = 1; day <= days_in_month(year, month); ++day) {
                DateTime at_midnight = {year,month,day,0,0,59};
                DateTime last_minute = {year,month,day,23,59,59};
                for (unsigned end = 0; end <= 1; ++end) {
                    DateTime date = end ? last_minute : at_midnight;
                    assert(datetime_valid(date));
                    uint8_t data[7];
                    rtc_encode(date, data);
                    DateTime read;
                    assert(rtc_decode(data, &read) && equal(date, read));
                    assert(data[3] == (days + 6) % 7 + 1);
                    for (unsigned z = 0; z < sizeof world_offsets / sizeof world_offsets[0]; ++z) {
                        int8_t delta;
                        DateTime world = shift_minutes(date, world_offsets[z], &delta);
                        assert(datetime_valid(world));
                        assert(world.second == date.second);
                        int actual = (int)minute_key(world) - (int)minute_key(date);
                        assert(actual == world_offsets[z]);
                        assert(equal(date, shift_minutes(world, (int16_t)-world_offsets[z], NULL)));
                    }
                }
                ++days;
            }
        }
    }
    uint8_t r[7] = {0,0,0x72,1,1,1,0x26};
    DateTime t;
    assert(rtc_decode(r, &t) && t.hour == 12);
    r[2] = 0x52;
    assert(rtc_decode(r, &t) && t.hour == 0);
    r[5] = 0x13;
    assert(!rtc_decode(r, &t));
    r[5] = 1;
    r[0] = 0x2a;
    assert(!rtc_decode(r, &t));
    printf("Calendar: tested %u dates with six world offsets at both ends of each day.\n", days);
}

static void alarm_test(void)
{
    for (uint8_t tune = 0; tune < 2; ++tune) {
        for (uint8_t duration = 15; duration <= 60; duration *= 2) {
            AlarmSettings settings = {7,30,tune,duration,true};
            AlarmState state = {UINT32_MAX,0,false};
            DateTime t = {2026,11,20,7,29,59};
            alarm_update(&state, settings, t, 0);
            assert(!state.ringing);
            t.minute = 30; t.second = 0;
            uint32_t start = UINT32_MAX - 7000u;
            alarm_update(&state, settings, t, start);
            assert(state.ringing);
            alarm_update(&state, settings, t, start + 1000u * duration - 1u);
            assert(state.ringing);
            alarm_update(&state, settings, t, start + 1000u * duration);
            assert(!state.ringing);
            alarm_update(&state, settings, t, start + 1000u * duration + 500u);
            assert(!state.ringing);
            ++t.day;
            alarm_update(&state, settings, t, 89000000u);
            assert(state.ringing);
            state.ringing = false;
            alarm_update(&state, settings, t, 89000001u);
            assert(!state.ringing);
            settings.enabled = false;
            ++t.day;
            alarm_update(&state, settings, t, 90000000u);
            assert(!state.ringing);
        }
    }
    puts("Alarm: enable, one trigger per minute, timeout, stop and rearm across dates; 2 melodies x 3 durations.");
}

int main(void)
{
    calendar_test();
    alarm_test();
    const uint8_t scratch[] = {0x50,0x05,0x4b,0x46,0x7f,0xff,0x0c,0x10};
    assert(crc8_maxim(scratch, sizeof scratch) == 0x1c);
    puts("DS18B20 CRC: known scratchpad vector passed.");
    return 0;
}
