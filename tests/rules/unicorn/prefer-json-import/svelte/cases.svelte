<script module lang="ts">
  import { createRequire } from 'node:module';
  import { readFileSync } from 'node:fs';
  const require = createRequire(import.meta.url);
  const data = require('./a.json');
  export const exported = require('./a.json');
</script>

<script lang="ts">
  const more = JSON.parse(readFileSync('./b.json', 'utf8'));
</script>

<pre>{data} {more}</pre>
