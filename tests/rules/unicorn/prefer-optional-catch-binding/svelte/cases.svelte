<script module lang="ts">
  export function outer() { try { return 'ñ'; } catch (error) { return 1; } }
</script>

<script lang="ts">
  try { outer(); } catch (error) { '😀'; }
  try { outer(); } catch (used) { console.log(used); }
</script>

<button onclick={() => { try { outer(); } catch (error) { outer(); } }}>😀</button>
{#await Promise.resolve(1)}ñ{:then value}{value}{:catch error}no{/await}
