<script>
	import C from './C.svelte';
	let a = 1;
	let b;
	let d = 1;
	let e = 1;
</script>
<button onclick={() => (a = 2)} on:click={a}>x</button>
<button bind:this={b}>x</button>
{const z = d}
{z}{(e = 2)}
<button onclick={d}>x</button>
<button onclick={() => (d = 3)}>x</button>
<C onclick={a} />
