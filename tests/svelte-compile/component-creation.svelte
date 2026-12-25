<script>
	import C, { D } from './C.svelte';
	import * as E from './E.svelte';
	import F from './F.js';
	new C({ target: document.body });
	new C({ props: {} });
	new C({ 'target': 1 });
	new C({ target: 1 }, 2);
	new D({ target: 1 });
	new E({ target: 1 });
	new F({ target: 1 });
	function f() { const C = class {}; new C({ target: 1 }); }
</script>
<p>x</p>
