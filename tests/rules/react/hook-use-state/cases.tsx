import React, { useState, useState as useLocal, useMemo } from 'react';

declare const x: any;
export function A() {
	// Reported, with suggestions where there are some.
	const a = useState(0);
	const [b, updateB] = useState(0);
	const [c] = useState(() => 1);
	const [d, setd] = React.useState<string>();
	const [, setE] = useState(1);
	const [{ f }, setF] = useState({ f: 1 });
	const [g, setG, h] = useState(1) as any;
	const [i, setOther] = useLocal(x);
	const [j] = useState(x.y());
	useState(1);
	// Not reported.
	const [k, setK] = useState(1);
	const [url, setURL] = useState('');
	const [_l, set_l] = useState('');
	const m = useMemo(() => 1, []);
	return [a, b, updateB, c, d, setd, setE, f, setF, g, setG, h, i, setOther, j, k, setK, url, setURL, _l, set_l, m];
}
export const useThing = () => useState(1);
export function B() { return useState(1); }
