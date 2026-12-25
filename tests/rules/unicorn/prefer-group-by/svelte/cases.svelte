<script module lang="ts">
  export function shared(items: { type: string }[]) {
    return items.reduce((groups, item) => {
      (groups[item.type] ??= []).push(item);
      return groups;
    }, {});
  }
</script>

<script lang="ts">
  const { items }: { items: { type: string }[] } = $props();
  const groups = {};
  for (const item of items) {
    (groups[item.type] ??= []).push(item);
  }
</script>

<p title={String(items.reduce((all, item) => { (all[item.type] ??= []).push(item); return all; }, {}))}>ñ 😀 {groups}</p>
