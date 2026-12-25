<script lang="ts"> let count = $state(0); </script><script lang="ts" module>"1"; export const step = 1; </script>

<button onclick={() => {

    count += step;
    count += step;

}}>{count}</button>
{count}<button onclick={() => {

    count = 0;

}}>0</button>
