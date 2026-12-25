/* eslint no-undef: error, no-unused-vars: off, eqeqeq: off, no-shadow: error */
// The texts of tests/lib/rules/no-unused-disable.js, whose cases are not for ESLint 10: the rule says
// nothing, of a directive that is used or not.
var a1 = b1 //eslint-disable-line
var a2 = b2 /*eslint-disable-line*/
var a3 = b3 //eslint-disable-line no-undef
var a4 = b4 /*eslint-disable-line no-undef*/
var a5 = b5 //eslint-disable-line no-undef,no-unused-vars
var a6 = b6 /*eslint-disable-line no-undef,no-unused-vars*/
//eslint-disable-next-line
var a7 = b7
/*eslint-disable-next-line*/
var a8 = b8
//eslint-disable-next-line no-undef
var a9 = b9
/*eslint-disable-next-line no-undef,no-unused-vars*/
var a10 = b10
var a11 = b11 //eslint-disable-line -- description
/*eslint-disable no-undef,no-unused-vars*/
var a12 = b12
/*eslint-enable no-undef*/
var foo = 1
function bar() {
    var foo = 2  //eslint-disable-line no-shadow
}
function baz() {
    var foo = 3  /*eslint-disable-line no-shadow*/
}
/*eslint-enable*/

// Unused ones.
var c1 = 1 //eslint-disable-line
var c2 = 1 /*eslint-disable-line no-undef*/
//eslint-disable-next-line no-undef,no-unused-vars
var c3 = 1
/*eslint-disable-next-line -- description*/
var c4 = 1
/*eslint-disable
    no-undef,
    no-unused-vars,
    eqeqeq
*/
var c5 = 1
/*eslint-enable*/
/*eslint-disable no-undef*/
/*eslint-enable no-undef*/
var c6 = d6//eslint-disable-line no-undef
/* eslint-disable */
/* eslint-enable @eslint-community/eslint-comments/no-unused-disable */
var c7 = 1 // eslint-disable-line @eslint-community/eslint-comments/no-unused-disable
/* eslint-disable @eslint-community/eslint-comments/no-unused-disable, no-undef */
