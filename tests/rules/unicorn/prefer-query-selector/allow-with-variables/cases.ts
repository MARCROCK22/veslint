declare const id: string;
declare const anything: any;

// reported
document.getElementById('foo');
document.getElementById(null as never);
document.getElementById('a' + id);
document.getElementById(`a${id}`);
document.getElementById(`foo`);
document.getElementById(``);
document.getElementById('foo' as string);
document.getElementsByClassName('foo');
document.getElementsByClassName(`${id} foo`);
document.getElementsByTagName(id);
document.getElementsByTagName(`${id}`);
document.getElementsByName(id);

// not reported
document.getElementById(id);
document.getElementById(id as string);
document.getElementById(`${id}`);
document.getElementById(` ${id} `);
document.getElementById(anything.id);
document.getElementById(anything());
document.getElementById(anything ? 'a' : 'b');
document.getElementById(1 as never);
document.getElementsByClassName(id);
document.getElementsByClassName(`${id}${id}`);
export {};
