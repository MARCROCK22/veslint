import { useState } from 'react';

export function A() {
	const [{ a }, setA] = useState({ a: 1 });
	const [[b], setB] = useState([1]);
	const [{ c }] = useState({ c: 1 });
	return [a, setA, b, setB, c];
}
