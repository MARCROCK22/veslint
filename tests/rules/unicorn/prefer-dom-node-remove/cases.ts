declare const parentNode: Node;
declare const childNode: Element;
declare const maybe: Element | undefined;
declare const anything: any;
declare let value: any;

// fixed
parentNode.removeChild(childNode);
parentNode.removeChild((childNode));
parentNode.removeChild(value || childNode);
parentNode.removeChild(value as Element);
parentNode.removeChild(await anything);
parentNode.removeChild(new anything.Foo);
parentNode.removeChild(this);
value = 1
parentNode.removeChild((childNode, value));
value = 1
parentNode.removeChild([childNode][0]);
childNode.parentNode.removeChild(childNode);
childNode.parentNode!.removeChild(childNode);
childNode.parentNode?.removeChild(childNode);
childNode?.parentNode.removeChild(childNode);
childNode?.parentNode?.removeChild(childNode);
anything.a.parentNode.removeChild(anything.a);
(anything.a).parentNode.removeChild(anything.a);
if (value) parentNode.removeChild(childNode); else parentNode.removeChild(maybe!);
void parentNode.removeChild(childNode);

// suggested
value = parentNode.removeChild(childNode);
value = childNode.parentNode.removeChild(childNode);
parentNode?.removeChild(childNode);
maybe?.parentNode.removeChild(childNode);
value = maybe?.parentNode?.removeChild(maybe);
getParent().removeChild(childNode);
getParent()?.removeChild(childNode);
const arrow = () => parentNode.removeChild(childNode);
function* generator() {
	yield parentNode.removeChild(childNode);
	return parentNode.removeChild(childNode);
}

// reported alone
parentNode.removeChild(/* comment */ childNode);
value = parentNode /* comment */ .removeChild(childNode);
(childNode.parentNode).removeChild(childNode);
(childNode.parentNode.removeChild)(childNode);

// not reported
parentNode.removeChild;
parentNode.removeChild();
parentNode.removeChild(childNode, childNode);
parentNode.removeChild(...anything);
parentNode.removeChild?.(childNode);
parentNode['removeChild'](childNode);
new anything.removeChild(childNode);
removeChild(childNode);
parentNode.removeChild('a');
[].removeChild(childNode);
childNode.remove();

declare function removeChild(node: Node): void;
declare function getParent(): Node;
export { arrow, generator };
