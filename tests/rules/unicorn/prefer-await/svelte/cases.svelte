<script module lang="ts">
	declare function load(): Promise<string>;
	declare function use(value: unknown): void;

	export function shared() {
		load().then(value => use(value));
	}
	load().then(value => use(value));
</script>

<script lang="ts">
	let count = $state(0);
	const plain = { then(value: string) { return value; } };

	load().then(value => {
		use(value);
	});
	load().then(value => use(value));
	function run() {
		load().then(value => use(value));
		load().catch(error => use(error));
		plain.then('a');
		void load().then(value => use(value));
	}
	$effect(() => {
		load().then(value => { count = value.length; });
	});
load().then(value => use(value));
</script>

<button onclick={() => load().then(value => use(value))}>{count}</button>
<button onclick={() => {
	load().then(value => use(value));
	load().then(value => {
		use(value);
	});
}}>a</button>
<div>
	<button
		onclick={() => {
			load().then(value => use(value));
		}}>b</button>
	{load().then(value => value)}
	{#await load().then(value => value) then value}{value}{/await}
	{#if count}
		<button onclick={() => {
			load().finally(() => use(1));
		load().then(value => use(value));
		}}>c</button>
	{/if}
</div>
