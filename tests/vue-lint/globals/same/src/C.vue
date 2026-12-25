<script setup lang="ts">
const count = true
const onlyC = /x/
;`${{ v: [count] }}`;
;`${{ v: [onlyA] }}`;
function f(x: string) { return x }
;`${{ v: [f] }}`;
</script>
