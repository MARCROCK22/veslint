<script module lang="ts">
  export const first = new Promise<void>(resolve => {
    resolve();
    resolve();
  });
</script>

<script lang="ts">
  declare const a: boolean;
  const second = new Promise<string>((resolve, reject) => {
    if (a) {
      resolve('ñ😀');
    }

    reject();
  });
  function run() {
    return new Promise<void>((resolve, reject) => {
      try {
        resolve();
        first.then();
      } catch {
        reject();
      }
    });
  }
</script>

<button onclick={() => { run(); new Promise((resolve, reject) => { resolve(1); reject(2); }); }}>ñ</button>
{#await new Promise<number>(resolve => { resolve(1); resolve(2); })}...{:then value}{value}{/await}
<p title={String(new Promise<void>((resolve) => (resolve(), resolve())))}>{second}</p>
