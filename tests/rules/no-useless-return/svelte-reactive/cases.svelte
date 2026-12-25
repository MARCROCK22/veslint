<script lang="ts">
  export let a = 1;
  let b = 0;
  if (a) {
    return;
  }
  $: b = a;
  $: {
    b;
  }
</script>

<p>{b}</p>
