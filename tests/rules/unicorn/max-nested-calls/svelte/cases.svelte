<script module lang="ts">
	export const name = String(String(String(String(1))));
</script>

<script lang="ts">
	const f = (...values: unknown[]) => values;
	const x = f(f(f(f(1))));
</script>

<p title={String(f(f(f(1))))} onclick={() => f(f(f(f(1))))}>{f(f(f(1)))} {f(f(f(f(x))))}</p>
{#each f(f(f(f(1)))) as y (f(f(f(f(1)))))}{f(f(f(y)))}{@const z = f(f(f(f(y))))}{z}{/each}
{#if f(f(f(f(1))))}{@html f(f(f(f(1))))}{/if}
{#key f(f(f(f(1))))}k{/key}
{#snippet row(value: unknown)}{f(f(f(f(value))))}{/snippet}
{@render row(f(f(f(f(1)))))}
{@render row(f(f(1)))}
