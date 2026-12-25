<docs>  </docs>
<script lang="ts">
const a = [1, 2];
const b = ['a', 'b'];
a.map((value, index) => [value, b[index]]); for (let index = 0; index < Math.min(a.length, b.length); index++) { console.log(a[index], b[index]); }
for (const [index, value] of a.entries()) {   console.log(value, b[index]);
}
export {};
</script>
