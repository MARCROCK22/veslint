<script module lang="ts">
	let resolveShared;
	const shared = new Promise(a => {
		resolveShared = a;
	});
	let resolveNext;
</script>

<script lang="ts">
	const next = new Promise(a => {
		resolveNext = a;
	});
	let resolve;
	let reject;
	const promise = new Promise((a, b) => {
		resolve = a;
		reject = b;
	});
	function wrapper() {
		let resolve;
		const promise = new Promise(a => { resolve = a; });
	}
	let resolveTop;
	const top = new Promise(a => { resolveTop = a; });
</script>

<button onclick={() => {
	let resolve;
	const promise = new Promise(a => { resolve = a; });
}}>a</button>
<button onclick={() => { eval('1'); resolveTop(1); resolveShared = 1; }}>a</button>
{new Promise(a => { resolve = a; })}
