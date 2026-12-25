<script lang="ts">
  'use strict';
  'another';
  const value = 1;
  'late';
  function f() {
    'use strict';
    return value;
  }
</script>
<p>{f()}</p>
