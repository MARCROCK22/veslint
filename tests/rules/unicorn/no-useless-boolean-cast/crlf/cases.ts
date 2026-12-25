export {};
declare const records: { name: string }[];
records.some(record => {
	return!!record.name;
});
records.filter(record => {
	return Boolean(
		record.name
	);
});
