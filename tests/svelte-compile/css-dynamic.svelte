<script>
	let { x, c } = $props();
	const fixed = 'fx';
	let items = ['a'];
</script>
<p class={x ? 'one' : 'two'}>x</p>
<p class="pre-{x}">x</p>
<p class="{x}-suf">x</p>
<p class={['arr', x && 'arr2', { obj: x, 'obj-2': true }]}>x</p>
<p class:dir={x}>x</p>
<i class={fixed}>x</i>
<b id={`id-${x}`}>x</b>
{#each items as item, i}<u class="each-{i}">{item}</u><u class={item}>x</u>{/each}
{#if x}<em class="e1">x</em>{:else}<em class="e2">x</em>{/if}
{#snippet s()}<q class="sn">x</q>{/snippet}
<div class="wrap">{@render s()}</div>
<svelte:element this={x} class="el">x</svelte:element>
<style>
	.one { color: red; } .two { color: red; } .three { color: red; }
	.pre-a { color: red; } .prea { color: red; }
	.b-suf { color: red; } .suf { color: red; }
	.arr, .arr2, .obj, .obj-2, .arr3 { color: red; }
	.dir { color: red; } .dir2 { color: red; }
	i.fx { color: red; } i.fy { color: red; }
	#id-1 { color: red; } #ix { color: red; }
	.each-0 { color: red; } u.zz { color: red; }
	.e1 + .e2 { color: red; } .e1 ~ u { color: red; } u + .e1 { color: red; } u ~ .e2 { color: red; }
	.wrap .sn { color: red; } .wrap > .sn { color: red; } .el .sn { color: red; }
	video.el { color: red; } .el > b { color: red; }
	:has(.sn) { color: red; } .wrap:has(.sn) { color: red; } .el:has(.sn) { color: red; }
	p:not(.one) { color: red; } p:is(.one, .nope) { color: red; } p:where(.nope) { color: red; }
</style>
