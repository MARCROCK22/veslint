<script>
	let a = 1;
	let b = $state(1);
	let el;
	let el2;
	let c = 1;
	function f() { a++; c++; b++; }
</script>
<p>{a}{b}</p>
<div bind:this={el}></div>
{#if b}<div bind:this={el2}></div>{/if}
<button onclick={() => c}>x</button>
<button onclick={f}>x</button>
{const d = c}{d}
