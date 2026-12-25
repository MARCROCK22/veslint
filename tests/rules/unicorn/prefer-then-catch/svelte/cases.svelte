<script module lang="ts">
	declare const promise: Promise<number>;
	declare const thenable: PromiseLike<number>;
	declare function onDone(value: unknown): void;
	declare function onError(error: unknown): void;
	promise.then(onDone, onError);
</script>

<script lang="ts">
	promise.then(onDone, error => {
		onError(error);
	});
	promise.then(onDone, (onError),);
	thenable.then(onDone, onError);
	promise.then(null, onError);
</script>

<button onclick={() => promise.then(onDone, onError)}>a</button>
<button onclick={() => {
	promise.then(
		onDone,
		onError,
	);
}}>a</button>
{promise.then(onDone, (error) => onError(error))}
{thenable.then(onDone, onError)}
{#await promise.then(onDone, anything.onError) then value}{value}{/await}
