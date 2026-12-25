<script module lang="ts">
  const pairs: Array<[string, number]> = [['a', 1]];
  const all: Record<string, number> = {};
  for (const [key, value] of pairs) {
    all[key] = value;
  }
  const last: Record<string, number> = {};
</script>
<script lang="ts">
  for (const [key, value] of pairs) {
    last[key] = value;
  }
  const own: Record<string, number> = {};
  for (const [key, value] of pairs) {
    own[key] = value;
  }
  'use strict';
</script>
{Object.keys(all).length + Object.keys(last).length + Object.keys(own).length}
