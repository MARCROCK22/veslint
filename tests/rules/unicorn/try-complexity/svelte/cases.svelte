<script module lang="ts">
  export function outer(a: string) { try { return a ? 'ñ' : a || 'b'; } catch { return a; } }
</script>

<script lang="ts">
  const text: string | undefined = '😀' as string | undefined;
  try { if (text) { outer(text); } } catch { outer('a'); }
</script>

<button onclick={() => { try { if (text) { outer(text); } } catch { outer(''); } }}>😀</button>
