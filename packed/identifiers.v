module packed

// Identifiers are the characters outside ASCII of an identifier for a parser with tables of its own
// (tools/gen_identifier_tables.mjs): the ones that start it, and the others it can have.
pub struct Identifiers {
	start Ranges
	part  Ranges
}

// identifiers reads the two tables.
pub fn identifiers(start string, part string) Identifiers {
	return Identifiers{
		start: ranges(start, false)
		part:  ranges(part, false)
	}
}

// has: the code point can be in an identifier, at its start when it is the `first` one.
pub fn (i &Identifiers) has(cp u32, first bool) bool {
	return i.start.has(cp) || (!first && i.part.has(cp))
}

// is_ascii_identifier is Identifiers.has for a code point of ASCII.
pub fn is_ascii_identifier(cp u32, first bool) bool {
	return cp == `$` || cp == `_` || (cp >= `A` && cp <= `Z`) || (cp >= `a` && cp <= `z`)
		|| (!first && cp >= `0` && cp <= `9`)
}
