<script setup lang="ts">
type T = { a: 1 }
const v = null! as T
;`${{ v: [v] }}`;
;`${{ v: [f] }}`;
let { ...rest } = v
;`${{ v: [rest] }}`;
</script>
