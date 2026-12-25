<script setup lang="ts">
let onlyD = [1] as number[]
void (onlyD as number[])
;`${{ v: [onlyD] }}`;
</script>
