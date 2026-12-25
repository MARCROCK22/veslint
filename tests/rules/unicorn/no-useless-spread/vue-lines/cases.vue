<docs>  </docs>
<script lang="ts">
// a line that is longer than any of the ones after it, so that a column of theirs is in this line too, whatever it is
const list = [1, 2, 3];
const all = [...[1, 2], 3,   ...[
    4,
  ],
  ...[],
];
Math.max(...[1, 2],
  ...[3]);
for (const value of [...list]) { all.push(value); }
export {};
</script>
