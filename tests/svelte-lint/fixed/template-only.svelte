<p class:on={visible == true}>{greeting}</p>
{#each list as entry}
	<span>{entry}</span>
{/each}
{#each boxes as box (box.id)}
  {box.width * box.height}
  {@const area = { width: box.width }}
  {area.height.unit}
{/each}
{#each [{ a: 1 }] as open}{open.b.c}{/each}
{#snippet pair(first, second)}{first.a + second}{/snippet}
{@render pair(1)}
