import { other } from './other';

// Reported, with a fix.
function parse(value = 1) {
	return other(value);
}

export default parse;
