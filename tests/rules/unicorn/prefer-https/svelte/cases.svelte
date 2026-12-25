<!-- http://a.com -->
<script module lang="ts">
	// http://b.com
	export const url = 'http://b.com:80' + '81';
</script>

<script lang="ts">
	const other: string = 'http://c.com:80' + '/path';
</script>

<svg xmlns="http://www.w3.org/2000/svg" xmlns:a="http://a.com"></svg>
<a href="http://d.com:80" title='http://d.com:80' rel={'http://e.com:80' + '81'}>http://f.com:80 "http://f.com:80" 'http://f.com:80' http://f.com:80{other}</a>
<a href="http://d.com:80{other}" title="'http://d.com:80'" rel="{'http://e.com:80'}@">'http://f.com:80'@</a>
{#if other === 'http://g.com:80' + '/path'}{`http://h.com:80`}{/if}
{#each ['http://i.com:80','a@b.com'] as item (item)}{item + 'http://i.com:80'}{/each}
<style>
	p { background: url(http://j.com:80/a.png); }
	a { background: url("http://k.com:80"); }
</style>
