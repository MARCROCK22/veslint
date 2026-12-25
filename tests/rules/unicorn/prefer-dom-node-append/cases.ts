declare const parent: Node;
declare const child: Node;
declare const anything: any;

// fixed
parent.appendChild(child);
document.body.appendChild(child);
parent.appendChild(/* ñ */ child);
(parent as Element).appendChild<Node>(child);
parent /* a */ . /* b */ appendChild(child);
parent?.appendChild(child);
parent!.appendChild(child!);
function f() {
	parent.appendChild(child);
}

// reported alone
const used = parent.appendChild(child);
const arrow = () => parent.appendChild(child);
parent.appendChild(child).textContent;
function g() {
	return parent.appendChild(child);
}

// not reported
parent.appendChild;
parent.appendChild();
parent.appendChild(child, child);
parent.appendChild(...anything);
parent.appendChild?.(child);
parent['appendChild'](child);
anything[appendChild](child);
new anything.appendChild(child);
appendChild(child);
anything.append(child);
parent.appendChild('text');
parent.appendChild([]);
parent.appendChild({});
parent.appendChild(() => {});
[].appendChild(child);
({}).appendChild(child);

declare function appendChild(node: Node): void;
export { arrow, f, g, used };
