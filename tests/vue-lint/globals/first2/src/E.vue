<script setup lang="ts">
let v = 'e'
const v = null! as T
;`${{ v: [v] }}`;
;`${{ v: [f] }}`;
let { ...rest } = v
;`${{ v: [rest] }}`;
</script>
