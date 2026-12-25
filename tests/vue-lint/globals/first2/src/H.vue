<script setup lang="ts">
declare const f: 8
const v = null! as T
;`${{ v: [v] }}`;
;`${{ v: [f] }}`;
let { ...rest } = v
;`${{ v: [rest] }}`;
</script>
