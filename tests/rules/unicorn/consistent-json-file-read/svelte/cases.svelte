<script module lang="ts">
  import { readFileSync } from 'node:fs';
  export const load = (file: string) => JSON.parse(readFileSync(file));
</script>

<script lang="ts">
  let { file }: { file: string } = $props();
  const buffer = readFileSync(file);
  const data = JSON.parse(buffer);
  const templateBuffer = readFileSync(file);
</script>

<pre title={JSON.parse(readFileSync(file, null))}>{data} {JSON.parse(readFileSync(file))} {JSON.parse(templateBuffer)}</pre>
