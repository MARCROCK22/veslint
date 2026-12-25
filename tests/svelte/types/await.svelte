<script lang="ts">
	let p: Promise<{ a: string; b: number[] }> = Promise.resolve({ a: '', b: [] });
</script>

{#await p}wait{:then { a, b: [first, ...rest] }}{a}{first}{rest}{:catch error}{error}{/await}
{#await p then value}{value.a}{/await}
{#await p catch { message }}{message}{/await}
{#await p then}done{/await}
{#await p then { a = 'x' }}{a}{/await}
