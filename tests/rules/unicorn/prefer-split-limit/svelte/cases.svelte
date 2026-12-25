<script module lang="ts">
  export const first = 'a,b'.split(',')[0];
</script>

<script lang="ts">
  const { text }: { text: string } = $props();
  const [head, tail] = text.split(' ');
</script>

<p title={text.split(',')[1]}>ñ 😀 {head}{tail}{text.split(',')[0]}</p>
<button onclick={() => text.split(',').at(1)}>b</button>
{#if text}{@const [one] = text.split(';')}{one}{/if}
