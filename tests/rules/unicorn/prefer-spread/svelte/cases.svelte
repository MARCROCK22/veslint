<script module lang="ts">
  const source = new Set([1, 2]);
  const copy: number[] = [];
  for (const item of source) {
    copy.push(item);
  }
  const last: number[] = [];
</script>
<script lang="ts">
  for (const item of source) {
    last.push(item);
  }
  const own: number[] = [];
  for (const item of source) {
    own.push(item);
  }
</script>
{copy.length + last.length + own.length}
