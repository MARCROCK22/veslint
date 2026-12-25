{@const first = 1}
<p>text</p>
{#if true}{@const middle = 2}{/if}
{#if true}{@const { nested: { deep }, ...rest } = { nested: { deep: 1 } }}<p>{rest}</p>{/if}
{@const { last } = { last: 3 }}
