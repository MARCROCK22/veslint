<docs>  </docs>
<script lang="ts">
// a line that is longer than any of the ones after it, so that a column of theirs is in this line too, whatever it is
const list = [1, 2];
list.push(3); const other = [1];
other.unshift(0);
const map = new Map([[1, 2]]);   map.set(3, 4);
console.log(list, other, map);
export {};
</script>
