<script module lang="ts">
  const targetA = {};
  Object.defineProperty(targetA, 'a', { value: 1 });
  Object.defineProperty(targetA, 'b', { value: 2 });
  declare const shared: object;
  Object.defineProperty(shared, 'last', { value: 1 });
</script>
<script lang="ts">
  Object.defineProperty(shared, 'first', { value: 2 });
  const targetB = {};
  Object.defineProperty(targetB, 'a', { value: 1 });
  Object.defineProperty(targetB, 'b', { value: 2 });
</script>
<button onclick={() => { Object.defineProperty(targetB, 'c', { value: 1 }); Object.defineProperty(targetB, 'd', { value: 2 }); }}>a</button>
{Object.defineProperty(targetB, 'e', { value: 1 })}
{Object.defineProperty(targetB, 'f', { value: 2 })}
