<script setup lang="ts">
class T { f = 1 }
const v = null! as T
;`${{ v: [v] }}`;
;`${{ v: [f] }}`;
let { ...rest } = v
;`${{ v: [rest] }}`;
</script>
