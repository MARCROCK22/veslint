/* global require, element, handler */
import 'koa';

element.onclick = handler;
element.onkeydown = () => {
	element.onkeyup = handler;
	require('foo');
	element.onfocus = handler;
};
element.onblur = handler;
