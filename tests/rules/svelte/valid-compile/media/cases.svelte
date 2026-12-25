<script lang="ts">
	let { playing, ...rest }: { playing: boolean; [key: string]: unknown } = $props();
	const off: boolean = false;
	const on = true as const;
</script>

<audio autoplay src="a.ogg"></audio>
<audio autoplay muted src="a.ogg"></audio>
<audio autoplay={off} src="a.ogg"></audio>
<audio autoplay={on} src="a.ogg"></audio>
<audio autoplay={playing} muted={!playing} src="a.ogg"></audio>
<audio autoplay={playing} muted={off} src="a.ogg"></audio>
<audio autoplay {...rest} src="a.ogg"></audio>
<video autoplay src="a.mp4"><track kind="Captions" /></video>
<video src="a.mp4"><track kind="subtitles" /></video>
<video muted={off} src="a.mp4"></video>
<div onmouseover={() => {}} onfocusin={() => {}} role="none"></div>
<div onmouseout={() => {}} onfocusin={() => {}} role="none"></div>
