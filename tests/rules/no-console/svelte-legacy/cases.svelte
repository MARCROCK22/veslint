<script lang="ts">
  export let a = 1;
  $: console.log(a);
  $: { console.log(a); }
  $: if (a) console.log(a);
</script>
<button on:click={() => console.log(a)}>{a}</button>
