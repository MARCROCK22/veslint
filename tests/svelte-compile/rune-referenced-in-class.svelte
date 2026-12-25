<script>
	let { p } = $props();
	class A { x = p;
	y = $state(p);
	z = $derived(p);
	static w = p;
	#v = $state(p);
	constructor() { this.u = p;
	} m() { return p;
	} }
</script>
<p>x</p>
