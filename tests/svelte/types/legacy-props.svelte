<script lang="ts" module>
	export let shared = 1;
</script>

<script lang="ts">
	export let a: string | undefined = undefined;
	export let b = 1, c: number
	export var d: string | null = null
	export const e = 1;
	export let { f, g: [h, ...i], j = 2, ...k } = { f: 1, g: [1], l: 3 };
	let m: string | undefined = undefined;
	let n;
	let o = null;
	let p = [];
	let q = undefined;
	let r = 'r'
	export { m, n as nn, o, p, q, r as default_ };
	export function fn() { return a }
	$: total = b + c;
	$: ({ x, y } = { x: total, y: shared });
	$: if (d) console.log(d, $$props, $$restProps);
</script>

{a}{b}{c}{d}{e}{f}{h}{i}{j}{k}{m}{n}{o}{p}{q}{r}{total}{x}{y}{fn()}
