<script module lang="ts">
  const emojis = ['é😀'];
  const letters = ['ñ'];
  for (let i = 0; i < Math.min(emojis.length, letters.length); i++) { console.log('é😀', emojis[i], letters[i]); }
</script>

<script lang="ts">
  const { names, scores }: { names: string[]; scores: number[] } = $props();
  function print() {
    const length = Math.min(names.length, scores.length);
    for (let index = 0; index < length; index++) {
      console.log(names[index], scores[index]);
    }
  }
</script>

<button onclick={() => { for (let i = 0; i < Math.min(names.length, scores.length); i++) { console.log(names[i], scores[i]); } }}>ñ</button>
<button onclick={print}>a</button>
