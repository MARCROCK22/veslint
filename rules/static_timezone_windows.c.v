module rules

import os

// The time zone of the machine on Windows, as ICU detects it (uprv_detectWindowsTimeZone of
// wintz.cpp). Node also takes the one of TZ there (ucal_setDefaultTimeZone).

#flag -ladvapi32

const js_windows_zone_key = 'SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion\\Time Zones'

@[typedef]
struct C.SYSTEMTIME {}

@[typedef]
struct C.DYNAMIC_TIME_ZONE_INFORMATION {
	Bias                        i32
	StandardName                [32]u16
	StandardDate                C.SYSTEMTIME
	DaylightDate                C.SYSTEMTIME
	TimeZoneKeyName             [128]u16
	DynamicDaylightTimeDisabled u8
}

// JsRegistryZone is REG_TZI_FORMAT.
struct JsRegistryZone {
	bias          i32
	standard_bias i32
	daylight_bias i32
	dates         [32]u8 // of the standard time and of the daylight saving time
}

fn C.GetDynamicTimeZoneInformation(&C.DYNAMIC_TIME_ZONE_INFORMATION) u32
fn C.GetUserGeoID(class int) int
fn C.GetGeoInfoW(location int, kind int, data &u16, count int, language u16) int
fn C.RegEnumKeyExW(key voidptr, index u32, name &u16, size &u32, reserved voidptr, class voidptr, class_size voidptr, last voidptr) int

fn js_detect_zone() JsZone {
	if name := os.getenv_opt('TZ') {
		return js_named_zone(name) or {
			js_custom_zone(name) or { js_fixed_zone('Etc/Unknown', 0) }
		}
	}
	name := js_host_zone_name()
	return js_named_zone(name) or { js_fixed_zone(name, 0) }
}

// js_custom_zone ports TimeZone::createCustomTimeZone: `GMT+5`, `GMT+0530`, `GMT-5:30`.
fn js_custom_zone(name string) ?JsZone {
	if name.len < 5 || name[..3].to_upper() != 'GMT' || name[3] !in [`+`, `-`] {
		return none
	}
	parts := name[4..].split(':')
	for i, part in parts {
		if part.len == 0 || part.bytes().any(!it.is_digit()) || i > 2 || (i > 0 && part.len != 2)
			|| (parts.len > 1 && i == 0 && part.len > 2) || part.len > 6 {
			return none
		}
	}
	mut hour := parts[0].int()
	mut minute := if parts.len > 1 { parts[1].int() } else { 0 }
	mut second := if parts.len > 2 { parts[2].int() } else { 0 }
	if parts[0].len > 4 {
		hour, minute, second = hour / 10000, hour / 100 % 100, hour % 100
	} else if parts[0].len > 2 {
		hour, minute = hour / 100, hour % 100
	}
	if hour > 23 || minute > 59 || second > 59 {
		return none
	}
	seconds := i64(hour * 3600 + minute * 60 + second)
	return js_fixed_zone(if seconds == 0 { 'GMT' } else { '' }, if name[3] == `-` {
		-seconds
	} else {
		seconds
	})
}

// js_host_zone_name ports uprv_detectWindowsTimeZone.
fn js_host_zone_name() string {
	info := C.DYNAMIC_TIME_ZONE_INFORMATION{}
	if C.GetDynamicTimeZoneInformation(&info) == u32(C.TIME_ZONE_ID_INVALID) {
		return ''
	}
	dates := js_zone_dates(info)
	mut key := unsafe { string_from_wide(&info.TimeZoneKeyName[0]) }
	// The daylight saving time is off.
	if info.DynamicDaylightTimeDisabled != 0 && dates[..16] == dates[16..]
		&& (key != '') == dates.all(it == 0) {
		if info.Bias == 0 {
			return 'Etc/UTC'
		}
		if info.Bias % 60 == 0 {
			hours := info.Bias / 60
			return 'Etc/GMT${if hours > 0 { '+' } else { '' }}${hours}'
		}
	}
	if key == '' {
		// What some clients of a remote desktop do not send.
		key = js_registry_zone(info)
	}
	for line in js_windows_zones.split('\n') {
		if line.starts_with(key + '|') {
			zones := line.split('|')
			mut region := [3]u16{}
			if C.GetGeoInfoW(C.GetUserGeoID(C.GEOCLASS_NATION), C.GEO_ISO2, &region[0], 3, 0) != 0 {
				territory := unsafe { string_from_wide(&region[0]) } + '='
				for zone in zones[2..] {
					if zone.starts_with(territory) {
						return zone[3..]
					}
				}
			}
			return zones[1]
		}
	}
	return ''
}

fn js_zone_dates(info C.DYNAMIC_TIME_ZONE_INFORMATION) []u8 {
	mut dates := []u8{len: 32}
	unsafe {
		C.memcpy(&dates[0], &info.StandardDate, 16)
		C.memcpy(&dates[16], &info.DaylightDate, 16)
	}
	return dates
}

// js_registry_zone is the zone of the registry with the localized name and the rules of the one in
// use.
fn js_registry_zone(info C.DYNAMIC_TIME_ZONE_INFORMATION) string {
	name := unsafe { string_from_wide(&info.StandardName[0]) }
	dates := js_zone_dates(info)
	zones := voidptr(unsafe { nil })
	if C.RegOpenKeyExW(voidptr(C.HKEY_LOCAL_MACHINE), js_windows_zone_key.to_wide(), 0, C.KEY_READ,
		voidptr(&zones)) != 0 {
		return ''
	}
	defer {
		C.RegCloseKey(zones)
	}
	for i := u32(0); true; i++ {
		mut sub := [256]u16{}
		mut size := u32(256)
		if C.RegEnumKeyExW(zones, i, &sub[0], &size, unsafe { nil }, unsafe { nil }, unsafe { nil },
			unsafe { nil }) != 0 {
			break
		}
		zone := voidptr(unsafe { nil })
		if C.RegOpenKeyExW(zones, &sub[0], 0, C.KEY_READ, voidptr(&zone)) != 0 {
			break
		}
		mut standard := [32]u16{}
		size = 64
		named := C.RegQueryValueExW(zone, 'Std'.to_wide(), unsafe { nil }, unsafe { nil }, voidptr(&standard[0]),
			&size) == 0
		data := JsRegistryZone{}
		size = sizeof(JsRegistryZone)
		read := C.RegQueryValueExW(zone, 'TZI'.to_wide(), unsafe { nil }, unsafe { nil }, voidptr(&data), &size) == 0
		C.RegCloseKey(zone)
		if !named {
			break
		}
		if read && unsafe { string_from_wide(&standard[0]) } == name && data.bias == info.Bias
			&& unsafe { C.memcmp(&data.dates[0], &dates[0], 32) } == 0 {
			return unsafe { string_from_wide(&sub[0]) }
		}
	}
	return ''
}
