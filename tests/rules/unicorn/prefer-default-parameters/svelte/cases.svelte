<script module lang="ts">
  declare const settings: {size?: number; color?: string};
  const {size} = settings;
  const effectiveSize = size ?? 10;
</script>
<script lang="ts">
  const {color} = settings;
  const effectiveColor = color ?? 'red';
  function paint(width?: number) {
    const effectiveWidth = width ?? 10;
    return effectiveWidth;
  }
</script>
{effectiveSize}{effectiveColor}{paint()}
