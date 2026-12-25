declare const fn: any
const short = 1
const longer = fn(1, 2, 3, 4, 5, 6)
const string = 'a string that goes past'
const string2 = "a string that goes past"
const template = `a template that goes past`
const template2 = `a template that goes past
over several lines that are long xxxxxxxxxxxxxxxxxxxx
end`
const template3 = `head ${fn('inner string that is long')} tail`
const regex = /a regular expression+that is long/u
// a comment that is much longer than the limit
/* a block comment that is longer than the limit */
/*
 * a block comment of several lines that is long
 */
const t1 = 1 // a trailing comment that is long
const t2 = 1 /* a trailing block comment that is long */
const t3 = fn(1, 2, 3, 4, 5, 6) // trailing comment
const t4 = /* comment inside that is long */ fn(1)
// https://example.com/a/long/url
// see https://example.com/a/long/url for more
const url = 'https://example.com/a/long/url'
import 'https://example.com/a/long/module'
	const tab = fn(1, 2, 3, 4)
		const	tabs = fn(1,	2)
const ñandú = '𝒳𝒳𝒳𝒳𝒳𝒳𝒳𝒳𝒳𝒳𝒳𝒳𝒳𝒳𝒳'
const emoji = '👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦👨‍👩‍👧‍👦'
const combined = 'éééééééééé'
const pragma = fn(1, 2, 3) // pragma: x
type Long = { a: string, b: number, c: 1 }
type Literal = 'a literal type that goes past'
type Template = `a template type that goes past`
const as = fn(1) as unknown as string[]
/* a */ const mixed = 1 /* a trailing comment */ // more
                                                  
                              // indented comment
fn('one string', 'another string', /re/, `tpl`)
/* start of a block comment that is long
end */ const afterComment = fn(1, 2, 3, 4)
const past = fn(0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39)
