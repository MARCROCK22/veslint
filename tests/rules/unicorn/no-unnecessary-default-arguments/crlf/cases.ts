export {};
function run(value = 'ñ', { flag = true }: { flag?: boolean } = {}, count = 1) { return [value, flag, count]; }
run(
	'ñ',
	{
		flag: true,
	},
	1,
);
run('ñ', { flag: true }, 2);
