module jsregexp

import math

// The matcher: a backtracking search as the one of the specification, without recursion. What an
// alternative changes (captures and registers) is written down in a stack, with the alternatives
// left to try, and undone when it fails.
// A search with many steps also remembers the states that failed (an instruction, a position and
// the registers that decide what comes next), so that a pattern like `^(a+)+$` takes a time in
// proportion to the text, where V8 can take forever: the answer is the same one. Only a pattern
// with backreferences can need too many steps then, and the search fails after rx_max_steps, which
// is some seconds.

// RxEntry is an entry of the stack.
struct RxEntry {
	kind  RxEntryKind
	at    int // the instruction, or the slot
	pos   int // the position, or the value of the slot
	limit int // run: the last position to try, or how many characters more it can take
}

enum RxEntryKind {
	branch  // an alternative: go on from an instruction
	restore // a slot had another value
	run     // the repetition of a character can take one less (or one more, when it is lazy)
	state   // every alternative of an instruction has failed
	look    // the start of a lookaround
}

// RxLook is a lookaround in progress.
struct RxLook {
	at     int // its instruction
	pos    int
	height int // the entries of the stack before it
}

const rx_memo_steps = 20000
const rx_max_steps = i64(200000000)
const rx_max_stack = 12_000_000
const rx_max_state_bits = u64(1) << 30
const rx_max_state_keys = 1 << 22

struct RxMatcher {
	prog      RegexpProgram
	input     []u32
	max_steps i64 = rx_max_steps
mut:
	steps i64
	slots []int
	stack []RxEntry
	looks []RxLook
	end   int // where the last match ends
	// The states that failed: a bit for each one of the instructions without registers and position,
	// and the others by all of their values.
	memo   bool
	failed []u64
	keys   map[string]bool
}

fn (i &RxInst) accepts(c u32) bool {
	return match i.atom {
		.char_ { c == i.value }
		.any_ { i.dot_all || !rx_is_line_terminator(c) }
		else { i.has(c) }
	}
}

// has: whether a character is in the set of the instruction.
fn (i &RxInst) has(c u32) bool {
	if c < 64 {
		return i.low & (u64(1) << c) != 0
	}
	if c < 128 {
		return i.high & (u64(1) << (c - 64)) != 0
	}
	return rx_in_ranges(i.ranges, c) != i.negated
}

// rx_in_ranges: whether a code point is in sorted, disjoint ranges.
fn rx_in_ranges(ranges []u32, c u32) bool {
	mut low := 0
	mut high := ranges.len / 2 - 1
	for low <= high {
		mid := (low + high) / 2
		if c < ranges[2 * mid] {
			high = mid - 1
		} else if c > ranges[2 * mid + 1] {
			low = mid + 1
		} else {
			return true
		}
	}
	return false
}

fn rx_is_line_terminator(c u32) bool {
	return c in [u32(0x0a), 0x0d, 0x2028, 0x2029]
}

// search looks for the first match from a position, or for one that starts at it (`sticky`). The
// slots have its captures, and `end` its end; the result is its start, -1 for none.
fn (mut m RxMatcher) search(from int, sticky bool) !int {
	first := m.prog.insts[0]
	// A pattern that starts with `^` only matches at the start of the text.
	last := if sticky {
		from
	} else if first.op == .start_ && !first.multiline {
		0
	} else {
		m.input.len
	}
	m.slots = []int{len: m.prog.slots, init: -1}
	for start in from .. last + 1 {
		if m.match_from(start)! {
			return start
		}
	}
	return -1
}

fn (mut m RxMatcher) set_slot(slot int, value int) {
	if m.slots[slot] != value {
		m.stack << RxEntry{.restore, slot, m.slots[slot], 0}
		m.slots[slot] = value
	}
}

// match_from tells whether there is a match from a position. The slots are the ones of before when
// there is none.
fn (mut m RxMatcher) match_from(start int) !bool {
	mut pc := 0
	mut pos := start
	m.stack.clear()
	m.looks.clear()
	for {
		m.steps++
		if m.steps > rx_memo_steps {
			if m.steps > m.max_steps || m.stack.len > rx_max_stack {
				return error('the regular expression takes too long')
			}
			if !m.memo {
				m.memo = true
				bits := u64(m.prog.states) * u64(m.input.len + 1)
				if bits <= rx_max_state_bits {
					m.failed = []u64{len: int(bits / 64) + 1}
				}
			}
		}
		inst := unsafe { &m.prog.insts[pc] }
		mut ok := true
		match inst.op {
			.char_, .any_, .set_ {
				at := if inst.backward { pos - 1 } else { pos }
				ok = at >= 0 && at < m.input.len && inst.accepts(m.input[at])
				pos = if inst.backward { pos - 1 } else { pos + 1 }
				pc++
			}
			.run {
				ok = m.enter(inst, pc, pos)
				if ok {
					ok, pos = m.start_run(inst, pc, pos)
				}
				pc++
			}
			.start_ {
				ok = pos == 0 || (inst.multiline && rx_is_line_terminator(m.input[pos - 1]))
				pc++
			}
			.end_ {
				ok = pos == m.input.len
					|| (inst.multiline && rx_is_line_terminator(m.input[pos]))
				pc++
			}
			.boundary, .not_boundary {
				before := pos > 0 && inst.has(m.input[pos - 1])
				after := pos < m.input.len && inst.has(m.input[pos])
				ok = (before != after) == (inst.op == .boundary)
				pc++
			}
			.split {
				ok = m.enter(inst, pc, pos)
				if ok {
					m.stack << RxEntry{.branch, inst.y, pos, 0}
					pc = inst.x
				}
			}
			.loop {
				count := m.slots[inst.register]
				if count < inst.min {
					pc = inst.x
				} else if inst.max != -1 && count >= inst.max {
					pc = inst.y
				} else {
					ok = m.enter(inst, pc, pos)
					if ok {
						body, end := if inst.lazy { inst.y, inst.x } else { inst.x, inst.y }
						m.stack << RxEntry{.branch, end, pos, 0}
						pc = body
					}
				}
			}
			.jmp {
				pc = inst.x
			}
			.save, .mark {
				m.set_slot(inst.x, pos)
				pc++
			}
			.zero {
				m.set_slot(inst.register, 0)
				pc++
			}
			.count {
				m.set_slot(inst.register, m.slots[inst.register] + 1)
				pc = inst.x
			}
			.check {
				ok = m.slots[inst.x] != pos
					|| (inst.register != -1 && m.slots[inst.register] < inst.min)
				pc++
			}
			.clear {
				for slot in 2 * inst.x .. 2 * inst.y + 2 {
					m.set_slot(slot, -1)
				}
				pc++
			}
			.backref {
				ok, pos = m.match_backref(inst, pos)
				pc++
			}
			.look {
				m.looks << RxLook{pc, pos, m.stack.len}
				m.stack << RxEntry{.look, pc, pos, 0}
				pc++
			}
			.look_end {
				look := m.looks.pop()
				start_ := unsafe { &m.prog.insts[look.at] }
				if start_.negated {
					for m.stack.len > look.height {
						entry := m.stack.pop()
						if entry.kind == .restore {
							m.slots[entry.at] = entry.pos
						}
					}
					ok = false
				} else {
					// The captures of a lookaround that matched stay, and its alternatives do not.
					mut kept := look.height
					for i in look.height .. m.stack.len {
						if m.stack[i].kind == .restore {
							m.stack[kept] = m.stack[i]
							kept++
						}
					}
					m.stack.trim(kept)
					pos = look.pos
					pc = start_.x
				}
			}
			.match_ {
				m.end = pos
				return true
			}
		}
		if !ok {
			pc, pos = m.backtrack()
			if pc < 0 {
				return false
			}
		}
	}
	return false
}

// backtrack undoes what was done since the last alternative, and gives its instruction and position;
// -1 when there is none.
fn (mut m RxMatcher) backtrack() (int, int) {
	for m.stack.len > 0 {
		entry := m.stack.pop()
		match entry.kind {
			.restore {
				m.slots[entry.at] = entry.pos
			}
			.branch {
				return entry.at, entry.pos
			}
			.state {
				m.forget(unsafe { &m.prog.insts[entry.at] }, entry.at, entry.pos)
			}
			.look {
				look := m.looks.pop()
				inst := unsafe { &m.prog.insts[look.at] }
				if inst.negated {
					return inst.x, look.pos
				}
			}
			.run {
				inst := unsafe { &m.prog.insts[entry.at] }
				step := if inst.backward { -1 } else { 1 }
				if inst.lazy {
					at := if inst.backward { entry.pos - 1 } else { entry.pos }
					if at < 0 || at >= m.input.len || !inst.accepts(m.input[at]) {
						continue
					}
					if entry.limit != 1 {
						m.stack << RxEntry{.run, entry.at, entry.pos + step, math.max(entry.limit - 1,
							-1)}
					}
					return entry.at + 1, entry.pos + step
				}
				mut pos := entry.pos - step
				next := unsafe { &m.prog.insts[entry.at + 1] }
				if next.op == .char_ && next.backward == inst.backward {
					for pos != entry.limit {
						at := if inst.backward { pos - 1 } else { pos }
						if at >= 0 && at < m.input.len && m.input[at] == next.value {
							break
						}
						pos -= step
					}
				}
				if pos != entry.limit {
					m.stack << RxEntry{.run, entry.at, pos, entry.limit}
				}
				return entry.at + 1, pos
			}
		}
	}
	return -1, 0
}

// start_run repeats a character: as many times as it can, or as few when it is lazy.
fn (mut m RxMatcher) start_run(inst &RxInst, pc int, start int) (bool, int) {
	step := if inst.backward { -1 } else { 1 }
	available := if inst.backward { start } else { m.input.len - start }
	most := if inst.lazy { inst.min } else { inst.max }
	limit := if most == -1 || most > available { available } else { most }
	mut n := 0
	mut at := if inst.backward { start - 1 } else { start }
	for n < limit && inst.accepts(m.input[at]) {
		n++
		at += step
	}
	m.steps += n
	if n < inst.min {
		return false, start
	}
	pos := start + n * step
	if inst.lazy {
		if inst.max != inst.min {
			m.stack << RxEntry{.run, pc, pos, if inst.max == -1 { -1 } else { inst.max - inst.min }}
		}
	} else if n > inst.min {
		m.stack << RxEntry{.run, pc, pos, start + inst.min * step}
	}
	return true, pos
}

// match_backref matches the text of a capture again. A group that did not take part in the match has
// the empty text.
fn (m &RxMatcher) match_backref(inst &RxInst, pos int) (bool, int) {
	for group in inst.indexes {
		from, to := m.slots[2 * group], m.slots[2 * group + 1]
		if from < 0 || to < 0 {
			continue
		}
		len := to - from
		start := if inst.backward { pos - len } else { pos }
		if start < 0 || start + len > m.input.len {
			return false, pos
		}
		for i in 0 .. len {
			a := m.input[start + i]
			b := m.input[from + i]
			if a != b && !(inst.icase && inst.is_same_case(a, b)) {
				return false, pos
			}
		}
		return true, if inst.backward { start } else { pos + len }
	}
	return true, pos
}

fn (i &RxInst) is_same_case(a u32, b u32) bool {
	return if i.units {
		rx_legacy_canonicalize(u16(a)) == rx_legacy_canonicalize(u16(b))
	} else {
		rx_fold(a) == rx_fold(b)
	}
}

// enter starts an instruction with alternatives: false when it has failed already at this position
// with the same registers.
fn (mut m RxMatcher) enter(inst &RxInst, pc int, pos int) bool {
	if !m.memo {
		return true
	}
	if m.failed.len > 0 && inst.state >= 0 {
		bit := m.state_bit(inst, pos)
		if m.failed[bit / 64] & (u64(1) << (bit % 64)) != 0 {
			return false
		}
	} else if m.state_key(inst, pc, pos) in m.keys {
		return false
	}
	m.stack << RxEntry{.state, pc, pos, 0}
	return true
}

// forget writes down that a state has failed.
fn (mut m RxMatcher) forget(inst &RxInst, pc int, pos int) {
	if m.failed.len > 0 && inst.state >= 0 {
		bit := m.state_bit(inst, pos)
		m.failed[bit / 64] |= u64(1) << (bit % 64)
	} else if m.keys.len < rx_max_state_keys {
		m.keys[m.state_key(inst, pc, pos)] = true
	}
}

// state_bit is the bit of a state. Of the position at the start of an iteration, all that matters is
// whether it is the current one (an iteration that takes nothing fails).
fn (m &RxMatcher) state_bit(inst &RxInst, pos int) u64 {
	mut flags := 0
	for i, mark in inst.marks {
		if m.slots[mark] == pos {
			flags |= 1 << i
		}
	}
	return u64(inst.state + flags) * u64(m.input.len + 1) + u64(pos)
}

fn (m &RxMatcher) state_key(inst &RxInst, pc int, pos int) string {
	mut values := [pc, pos]
	for mark in inst.marks {
		values << int(m.slots[mark] == pos)
	}
	for register in inst.registers {
		values << m.slots[register]
	}
	for group in m.prog.referenced {
		values << m.slots[2 * group]
		values << m.slots[2 * group + 1]
	}
	mut key := []u8{cap: values.len * 4}
	for value in values {
		key << [u8(value), u8(value >> 8), u8(value >> 16), u8(value >> 24)]
	}
	return key.bytestr()
}

// regexp_test ports `regexp.test(text)` for a regular expression without the `g` and `y` flags:
// whether the pattern matches somewhere in the text.
pub fn regexp_test(prog RegexpProgram, text string) !bool {
	found, _, _ := regexp_search(prog, text)!
	return found
}

// regexp_search ports `regexp.exec(text)` for the position of the match: whether there is one,
// and its start and end as indexes of code points of the text.
pub fn regexp_search(prog RegexpProgram, text string) !(bool, int, int) {
	mut m := RxMatcher{
		prog:  prog
		input: runes_of_string(text).map(u32(it))
	}
	start := m.search(0, false) or { return error('${err.msg()} on `${text}`') }
	return start >= 0, math.max(start, 0), m.end
}

// regexp_exec ports `regexp.exec(text)` from the code point `from` (a `lastIndex`): whether there
// is a match, its start and end, and the capture slots (2 per group, group 0 unused, -1 when the
// group did not take part), as indexes of code points.
pub fn regexp_exec(prog RegexpProgram, input []rune, from int) !(bool, int, int, []int) {
	return rx_exec(prog, input.map(u32(it)), from)
}

fn rx_exec(prog RegexpProgram, input []u32, from int) !(bool, int, int, []int) {
	mut m := RxMatcher{
		prog:  prog
		input: input
	}
	start := m.search(from, false)!
	if start < 0 {
		return false, 0, 0, []int{}
	}
	return true, start, m.end, m.slots[..2 * (prog.groups + 1)]
}

// exec_points is exec on a text that is already what the regular expression reads: its code points
// in the `u` and `v` modes (`unicode`), its UTF-16 units without them. A caller that runs many regular
// expressions on one text prepares it once; the indexes of the result are of `input`.
pub fn (r &JsRegex) exec_points(input []u32, from int) !(bool, int, int) {
	mut m := RxMatcher{
		prog:  r.prog
		input: input
	}
	start := m.search(from, false)!
	return start >= 0, math.max(start, 0), m.end
}

// match_at is exec_points with the captures: the start and the end of the match and of each group (-1
// for a group that did not take part), or nothing when there is no match. A `sticky` one can only
// start at `from`.
pub fn (r &JsRegex) match_at(input []u32, from int, sticky bool) ![]int {
	mut m := RxMatcher{
		prog:  r.prog
		input: input
	}
	start := m.search(from, sticky)!
	if start < 0 {
		return []int{}
	}
	m.slots[0] = start
	m.slots[1] = m.end
	return m.slots[..2 * (r.prog.groups + 1)]
}
