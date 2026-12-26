<script setup lang="ts">
enum T { g }
const v = null! as T
;`${{ v: [v] }}`;
;`${{ v: [f] }}`;
let { ...rest } = v
;`${{ v: [rest] }}`;
</script>
