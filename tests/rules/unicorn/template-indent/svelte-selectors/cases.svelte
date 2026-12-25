<script module lang="ts">
	declare function dedent(strings: TemplateStringsArray | string, ...values: unknown[]): string;
	export const first = dedent`
a
  b
`;
</script>

<script lang="ts">
	let value: string = $state('');
	const second = dedent(`
      a
      ${value}
`);
</script>

<p title={dedent`
a
`}>{dedent`
a
  ${value}
`}{/* HTML */ `
a
`}{second}</p>
{#if value === dedent`
a
`}
		<p title="{dedent`
b
`} c">{@html /* html */ `
<p>
${value}</p>
`}</p>
{/if}
{#each [`
a
`] as item (item)}
	{@const other = dedent`
a
`}
	{other}
{/each}
<style>
	p {
		color: red;
	}
</style>
