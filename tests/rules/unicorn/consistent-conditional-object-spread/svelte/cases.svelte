<script module lang="ts">
  export const known = { ...(Math.random() > 0.5 ? { a: 1 } : {}) };
</script>

<script lang="ts">
  const { flag, data }: { flag: boolean; data?: object } = $props();
  const object = { ...(flag ? { a: 'ñ 😀' } : {}), ...(!!flag && data) };
</script>

<p {...{ ...(flag ? data : {}) }}>{JSON.stringify({ ...(!!flag && data), ...(Boolean(flag) && object) })}</p>
<div {...(flag ? data : {})}></div>
{#if { ...(flag ? {} : data) }}<b>1</b>{/if}
