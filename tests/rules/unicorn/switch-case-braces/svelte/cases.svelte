<script lang="ts">
  let { kind }: { kind: number } = $props();
  switch (kind) {
    case 1:
      console.log(1);
      break;
    case 2: console.log(2);
  }
</script>

<!-- ñ 😀: the indentation is that of the file's line, not of the expression -->
<button
  onclick={() => {
    switch (kind) {
      case 1:
        console.log(1);
        break;
      case 2: console.log(2);
      default: {
        console.log(3);
      }
    }
  }}>a</button>
{#if kind}
	<button onclick={() => { switch (kind) { case 1: console.log(1); break; } }}>b</button>
	<button onclick={() => { switch (kind) {
		case 1: console.log(1); break;
	} }}>c</button>
{/if}
