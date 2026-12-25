module rules

import os

// The time zone of the machine on POSIX systems, as ICU detects it (uprv_tzname of putil.cpp and
// TimeZone::detectHostTimeZone of timezone.cpp).

#include <time.h>

fn C.tzset()

const C.timezone i64
const C.tzname &&char

const js_local_time_file = '/etc/localtime'
const js_zone_folder = '/usr/share/zoneinfo/'

// js_abbreviated_zones is OFFSET_ZONE_MAPPINGS: the zone of the offset of the C library, in seconds
// to the west, when its daylight saving time is (0 for never, 1 in June, 2 in December) and its two
// abbreviations.
const js_abbreviated_zones = '-45900 2 CHAST CHADT Pacific/Chatham
-43200 1 PETT PETST Asia/Kamchatka
-43200 2 NZST NZDT Pacific/Auckland
-43200 1 ANAT ANAST Asia/Anadyr
-39600 1 MAGT MAGST Asia/Magadan
-37800 2 LHST LHST Australia/Lord_Howe
-36000 2 EST EST Australia/Sydney
-36000 1 SAKT SAKST Asia/Sakhalin
-36000 1 VLAT VLAST Asia/Vladivostok
-34200 2 CST CST Australia/South
-32400 1 YAKT YAKST Asia/Yakutsk
-32400 1 CHOT CHOST Asia/Choibalsan
-31500 2 CWST CWST Australia/Eucla
-28800 1 IRKT IRKST Asia/Irkutsk
-28800 1 ULAT ULAST Asia/Ulaanbaatar
-28800 2 WST WST Australia/West
-25200 1 HOVT HOVST Asia/Hovd
-25200 1 KRAT KRAST Asia/Krasnoyarsk
-21600 1 NOVT NOVST Asia/Novosibirsk
-21600 1 OMST OMSST Asia/Omsk
-18000 1 YEKT YEKST Asia/Yekaterinburg
-14400 1 SAMT SAMST Europe/Samara
-14400 1 AMT AMST Asia/Yerevan
-14400 1 AZT AZST Asia/Baku
-10800 1 AST ADT Asia/Baghdad
-10800 1 MSK MSD Europe/Moscow
-10800 1 VOLT VOLST Europe/Volgograd
-7200 0 EET CEST Africa/Tripoli
-7200 1 EET EEST Europe/Athens
-7200 1 IST IDT Asia/Jerusalem
-3600 0 CET WEST Africa/Algiers
-3600 2 WAT WAST Africa/Windhoek
0 1 GMT IST Europe/Dublin
0 1 GMT BST Europe/London
0 0 WET WEST Africa/Casablanca
0 0 WET WET Africa/El_Aaiun
3600 1 AZOT AZOST Atlantic/Azores
3600 1 EGT EGST America/Scoresbysund
10800 1 PMST PMDT America/Miquelon
10800 2 UYT UYST America/Montevideo
10800 1 WGT WGST America/Godthab
10800 2 BRT BRST Brazil/East
12600 1 NST NDT America/St_Johns
14400 1 AST ADT Canada/Atlantic
14400 2 AMT AMST America/Cuiaba
14400 2 CLT CLST Chile/Continental
14400 2 FKT FKST Atlantic/Stanley
14400 2 PYT PYST America/Asuncion
18000 1 CST CDT America/Havana
18000 1 EST EDT US/Eastern
21600 2 EAST EASST Chile/EasterIsland
21600 0 CST MDT Canada/Saskatchewan
21600 0 CST CDT America/Guatemala
21600 1 CST CDT US/Central
25200 1 MST MDT US/Mountain
28800 0 PST PST Pacific/Pitcairn
28800 1 PST PDT US/Pacific
32400 1 AKST AKDT US/Alaska
36000 1 HAST HADT US/Aleutian'

fn js_detect_zone() JsZone {
	C.tzset()
	name := js_host_zone_name()
	seconds := -i64(C.timezone)
	if zone := js_named_zone(name) {
		// A name this short can be an abbreviation: it is only good with the offset of the C library.
		if name.len !in [3, 4] || zone.standard_now() == seconds {
			return zone
		}
	}
	return js_fixed_zone(name, if name == '' { i64(0) } else { seconds })
}

// js_host_zone_name ports uprv_tzname.
fn js_host_zone_name() string {
	if name := os.getenv_opt('TZ') {
		if js_is_zone_name(name) {
			return js_zone_path_name(name.trim_string_left(':'))
		}
	}
	path := os.real_path(js_local_time_file)
	if path != js_local_time_file && os.exists(js_local_time_file) {
		mut name := js_after_folder(path)
		if name in ['', 'posixrules'] {
			name = js_after_folder(os.readlink(js_local_time_file) or { path })
		}
		if name != '' {
			name = js_zone_path_name(name)
			if js_is_zone_name(name) {
				return name
			}
		}
	} else if os.exists(js_local_time_file) {
		name := js_search_zone_file(js_zone_folder, os.read_bytes(js_local_time_file) or { []u8{} })
		if name != '' && js_is_zone_name(name) {
			return name
		}
	}
	// The abbreviations of the C library.
	mut standard := ''
	mut daylight := ''
	unsafe {
		abbreviations := C.tzname
		standard = cstring_to_vstring(abbreviations[0])
		daylight = cstring_to_vstring(abbreviations[1])
	}
	west := i64(C.timezone)
	key := '${west} ${js_daylight_season()} ${standard} ${daylight} '
	for line in js_abbreviated_zones.split('\n') {
		if line.starts_with(key) {
			return line[key.len..]
		}
	}
	return standard
}

// js_is_zone_name ports isValidOlsonID: a rule like `CST6CDT5,J129,J131/19:30` is not a name.
fn js_is_zone_name(name string) bool {
	mut i := 0
	for i < name.len && !name[i].is_digit() && name[i] != `,` {
		i++
	}
	for n := 0; n < 2 && i < name.len && name[i].is_digit(); n++ {
		i++
	}
	return i == name.len || name in ['PST8PDT', 'MST7MDT', 'CST6CDT', 'EST5EDT']
}

fn js_zone_path_name(name string) string {
	return if name.starts_with('posix/') || name.starts_with('right/') { name[6..] } else { name }
}

fn js_after_folder(path string) string {
	return if path.contains('/zoneinfo/') { path.all_after_first('/zoneinfo/') } else { '' }
}

// js_search_zone_file ports searchForTZFile: the name of the first file of the zones that is the one
// of the local time.
fn js_search_zone_file(folder string, content []u8) string {
	for name in os.ls(folder) or { []string{} } {
		if name in ['posixrules', 'localtime'] {
			continue
		}
		path := folder + name
		if os.is_dir(path) {
			found := js_search_zone_file(path + '/', content)
			if found != '' {
				return found
			}
		} else if os.file_size(path) == u64(content.len) && os.read_bytes(path) or { []u8{} } == content {
			return js_zone_path_name(path[js_zone_folder.len..])
		}
	}
	return ''
}

// js_daylight_season tells when the C library has a daylight saving time: 1 in June, 2 in December.
fn js_daylight_season() int {
	mut season := 0
	for i, at in [C.time_t(1182478260), C.time_t(1198332540)] {
		fields := C.tm{}
		C.localtime_r(&at, &fields)
		if fields.tm_isdst > 0 {
			season = i + 1
		}
	}
	return season
}
