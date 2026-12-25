// unicorn/no-console-spaces: console.log separates its arguments with a space already.
declare const value: unknown;

console.log('a ', value);
console.log(value, ' b');
console.info('a ', ' b', ' c ');
console.warn(`x `, value);
console.error(value, ` y`);
console.debug('é ', value);

// Not reported.
console.log('a  ', value);
console.log(value, '  b');
console.log(' a', value);
console.log(value, 'b ');
console.log(' ');
console.dir('a ', value);
console.log?.('a ', value);
console['log']('a ', value);

// 79.0.0: an escaped trailing space is part of an escape sequence.
console.log('a\ ', "def");
console.log('\ ', "def");
console.log("a\\\ ", "def");
console.log(`a\ `, "def");
console.log("a\\ ", "def");

// 81.0.2: the arguments of a format string are placed where its specifiers say.
const format81 = 'Name: %s', escaped81 = '%%s';
console.log('%s', ' value');
console.warn('Name: %s ', 'value');
console.log(format81, ' value');
console.log('Name: ' + '%s', ' value');
console.log(`user ${value}: %s`, ' value');
console.debug('%c%s', 'color: red', ' value');
console.log('%%s', ' value');
console.log(escaped81, ' value');
console.log('100% ', ' value');
