<script module lang="ts">
	declare const promise: Promise<number>;
	declare function use(value: unknown): void;
	async function shared() {}
	shared();
	promise.then(use);
</script>

<script lang="ts">
	async function run() {}
	run();
	(async () => {})();
	promise.catch(use);
	async function loadCached(): Promise<string> {
		return 'cached';
	}
	let hotfixesPromise = $state(loadCached());
</script>

<button onclick={() => run()}>{promise.then(use)}</button>
{run()}

{#await hotfixesPromise}
	fetching...
{/await}
{#await loadCached() then text}{text}{/await}
