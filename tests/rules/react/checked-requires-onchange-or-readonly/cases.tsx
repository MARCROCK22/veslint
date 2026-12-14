declare const React: any, Input: any, p: any;

export const list = [
	// Reported.
	<input type="checkbox" checked />,
	<input type="checkbox" checked={true} defaultChecked />,
	<input checked defaultChecked onChange={p} />,
	React.createElement('input', { checked: true }),
	React.createElement('input', { checked: true, defaultChecked: true, ...p }),
	// Not reported.
	<input checked onChange={p} />,
	<input checked readOnly {...p} />,
	<input defaultChecked />,
	<Input checked />,
	React.createElement('input', { 'checked': true }),
	React.createElement('div', { checked: true }),
	p.createElement('input', { checked: true }),
	React.createElement('input', p),
];
