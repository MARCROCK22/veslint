<script module lang="ts">
  const blob = new Blob();
  const one = new File([blob], 'a.txt');
  URL.createObjectURL(one);
</script>
<script lang="ts">
  const form = new FormData();
  const two = new File([blob], 'a.txt');
  form.append('a', two);
  {
    const three = new File([blob], 'a.txt');
    form.append('a', three);
  }
</script>
<button onclick={() => {
  const file = new File([blob], 'a.txt');
  form.append('a', file);
}}>a</button>
{#if blob}
  {@const file = new File([blob], 'a.txt')}
  <img src={URL.createObjectURL(file)} alt="a" />
{/if}
