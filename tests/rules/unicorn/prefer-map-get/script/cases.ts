declare const map: Map<string, number>;
if (map.has('a')) {
	const value = map.get('a');
	console.log(value);
}
{
	if (map.has('a')) {
		const value = map.get('a');
		console.log(value);
	}
}
