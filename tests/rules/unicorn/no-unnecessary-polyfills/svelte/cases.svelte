<script module lang="ts">
	import assign from 'object-assign';
	import 'core-js/stable/array';
	import 'core-js/full/array/from';
	declare function require(name: string): any;
	export const flat = require('array.prototype.flat');
</script>

<script lang="ts">
	import promise from 'es6-promise';
	import regexp from 'regexp.escape';
	import './object-assign';
	const load = () => import('p-finally');
	const loaded = require(`setprototypeof`);
</script>

<button title={require('object-assign')} onclick={() => import('object-assign')}>{assign(promise, regexp, loaded)}</button>
{#await import('promise.any') then any}
	{any}{load()}
{/await}
{#if require('code-point-at')}a{/if}
