<script module lang="ts">
	import util from 'util';
	import { inspect } from 'util';
	declare const require: any;
	const name = 'util';
</script>

<script lang="ts">
	import * as path from 'path';
	const load = async () => {
		const util2 = await import('util');
	};
	const util3 = require(name);
	require('path');
</script>

<button onclick={() => import('util')}>a</button>
<button onclick={async () => { const { join } = await import('path'); require('util'); }}>a</button>
{require('util')}
{#await import(name) then value}{value}{/await}
{#if inspect}
	{@const util4 = require('util')}
	{util4}
{/if}
