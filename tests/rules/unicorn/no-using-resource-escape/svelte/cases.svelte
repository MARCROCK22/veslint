<script module lang="ts">
	declare function open(): Disposable;
	using shared = open();
	export const kept = shared;
	export { shared };
	export function read() { return shared; }
</script>

<script lang="ts">
	using file = open();
	function run() {
		using file = open();
		return () => file;
	}
	export { file };
	export const other = [file];
	const reader = () => { return file; };
</script>

<button onclick={() => { return file; }}>a</button>
{run()}{() => { return { read() { return file; } }; }}
