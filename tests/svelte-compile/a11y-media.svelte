<script>
	let { x } = $props();
	const on = true;
	const off = false;
	const text = '';
	let paused = $state(false);
	let muted = $state(false);
</script>
<audio autoplay src="a"></audio>
<audio autoplay muted src="a"></audio>
<audio autoplay={true} src="a"></audio>
<audio autoplay={false} src="a"></audio>
<audio autoplay={x} src="a"></audio>
<audio autoplay={off} src="a"></audio>
<audio autoplay={on} muted={off} src="a"></audio>
<audio autoplay={on} muted={on} src="a"></audio>
<audio autoplay={on} muted={x} src="a"></audio>
<audio autoplay="" src="a"></audio>
<audio autoplay="false" src="a"></audio>
<audio AUTOPLAY src="a"></audio>
<audio autoplay muted="" src="a"></audio>
<audio autoplay muted="true" src="a"></audio>
<audio autoplay MUTED="" src="a"></audio>
<audio autoplay bind:muted src="a"></audio>
<audio autoplay bind:paused src="a"></audio>
<audio autoplay {...x} src="a"></audio>
<audio autoplay={text} src="a"></audio>
<audio autoplay={text || 'a'} src="a"></audio>
<audio autoplay={1 - 1} src="a"></audio>
<audio autoplay={!on} src="a"></audio>
<audio autoplay={on && off} src="a"></audio>
<audio autoplay={x ?? off} src="a"></audio>
<audio autoplay={on ? off : x} src="a"></audio>
<audio autoplay={Math.max(0, 0)} src="a"></audio>
<audio autoplay={`${text}`} src="a"></audio>
<video autoplay src="a"><track kind="captions" /></video>
<video autoplay muted src="a"><track kind="captions" /></video>
<video src="a"><track kind="Captions" /></video>
<video src="a"><track kind="subtitles" /></video>
<video src="a"><track kind="subtitles" /><track kind="captions" /></video>
<video src="a"><track {...x} /></video>
<video src="a"></video>
<video muted src="a"></video>
<video muted={off} src="a"></video>
<video muted={x} src="a"></video>
<video muted="" src="a"></video>
<video aria-hidden="true" src="a"></video>
<video {...x}></video>
