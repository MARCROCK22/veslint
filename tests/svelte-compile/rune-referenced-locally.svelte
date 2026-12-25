<script>
	let { p, q = 1, ...r } = $props();
	let s = $state(1);
	let raw = $state.raw(1);
	let d = $derived(s);
	let a = p;
	let b = r.x;
	let c = s;
	let e = raw;
	let f = d;
	let g = $derived(p);
	let h = $state(p);
	let i = () => p;
	let j = [p, () => s];
	s++;
	raw = 2;
	const k = { p };
	const l = $derived.by(() => p);
	let m = $state.raw({ s });
</script>
<p>x</p>
