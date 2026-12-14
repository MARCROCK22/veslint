declare const Icon: any, Image: any, Submit: any, Thing: any;

export const components = [
	<Image />,
	<Image alt />,
	<Icon alt="x" />,
	<Icon role="none" />,
	<Submit />,
	<Submit type="text" alt={undefined} />,
	<Submit aria-label="x" />,
	<Thing />,
	<object />,
	<area />,
	<input type="image" />,
	<img />,
];
