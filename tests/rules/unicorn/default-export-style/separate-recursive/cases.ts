export default function parse(value) {
	return value ? parse(value - 1) : 0;
}
