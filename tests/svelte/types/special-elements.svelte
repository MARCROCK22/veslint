<script lang="ts">
	import Foo from './Foo.svelte';
	let Dyn = Foo;
	let tag = 'p';
</script>

<svelte:head><title>{tag}</title><meta name="a" content={tag} /></svelte:head>
<svelte:window on:keydown={(e) => e.key} onresize={(e) => e} />
<svelte:document onvisibilitychange={(e) => e} />
<svelte:body onclick={(e) => e} use:Foo />
<svelte:boundary onerror={(e, reset) => reset()}>{#snippet failed(error, reset)}{error}{reset}{/snippet}{#snippet pending()}p{/snippet}</svelte:boundary>
<svelte:component this={Dyn} value={1} onclick={(e) => e}>{#snippet row(a)}{a}{/snippet}</svelte:component>
<svelte:element this={tag} onclick={(e) => e} class="a">{tag}</svelte:element>
<Dyn />
