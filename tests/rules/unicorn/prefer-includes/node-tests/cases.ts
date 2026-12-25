// The code of the tests of the rule that run it (`nodeTest`), which are not in upstream.json.
declare function use(...all: unknown[]): void;
{
  const pattern: any = /a/;
  const value = String(pattern);
  value.indexOf(pattern) !== -1;
  value.indexOf(pattern) >= 0;
  value.indexOf(pattern) === -1;
  value.indexOf(pattern) < 0;
  value.lastIndexOf(pattern) !== -1;
  value.lastIndexOf(pattern) >= 0;
  value.lastIndexOf(pattern) === -1;
  value.lastIndexOf(pattern) < 0;
}
{
  const pattern: any = /a/;
  const value = "missing";
  value.indexOf(pattern) !== -1;
  value.indexOf(pattern) >= 0;
  value.indexOf(pattern) === -1;
  value.indexOf(pattern) < 0;
  value.lastIndexOf(pattern) !== -1;
  value.lastIndexOf(pattern) >= 0;
  value.lastIndexOf(pattern) === -1;
  value.lastIndexOf(pattern) < 0;
}
{
  const pattern: any = RegExp("a");
  const value = String(pattern);
  value.indexOf(pattern) !== -1;
  value.indexOf(pattern) >= 0;
  value.indexOf(pattern) === -1;
  value.indexOf(pattern) < 0;
  value.lastIndexOf(pattern) !== -1;
  value.lastIndexOf(pattern) >= 0;
  value.lastIndexOf(pattern) === -1;
  value.lastIndexOf(pattern) < 0;
}
{
  const pattern: any = RegExp("a");
  const value = "missing";
  value.indexOf(pattern) !== -1;
  value.indexOf(pattern) >= 0;
  value.indexOf(pattern) === -1;
  value.indexOf(pattern) < 0;
  value.lastIndexOf(pattern) !== -1;
  value.lastIndexOf(pattern) >= 0;
  value.lastIndexOf(pattern) === -1;
  value.lastIndexOf(pattern) < 0;
}
{
  const pattern: any = new RegExp("a", "i");
  const value = String(pattern);
  value.indexOf(pattern) !== -1;
  value.indexOf(pattern) >= 0;
  value.indexOf(pattern) === -1;
  value.indexOf(pattern) < 0;
  value.lastIndexOf(pattern) !== -1;
  value.lastIndexOf(pattern) >= 0;
  value.lastIndexOf(pattern) === -1;
  value.lastIndexOf(pattern) < 0;
}
{
  const pattern: any = new RegExp("a", "i");
  const value = "missing";
  value.indexOf(pattern) !== -1;
  value.indexOf(pattern) >= 0;
  value.indexOf(pattern) === -1;
  value.indexOf(pattern) < 0;
  value.lastIndexOf(pattern) !== -1;
  value.lastIndexOf(pattern) >= 0;
  value.lastIndexOf(pattern) === -1;
  value.lastIndexOf(pattern) < 0;
}
{
  const calls: string[] = [];
  const pattern = /a/;
  const values = [pattern];
  use(values.indexOf(pattern) !== -1);
  use(values.indexOf(/a/) !== -1);
  use(values.indexOf(new RegExp("a")) !== -1);
  use(values.indexOf((calls.push("read"), pattern)) !== -1);
  use(values.lastIndexOf(pattern) !== -1);
  use(values.lastIndexOf(/a/) !== -1);
  use(values.lastIndexOf(new RegExp("a")) !== -1);
  use(values.lastIndexOf((calls.push("read"), pattern)) !== -1);
}
{
  const calls: string[] = [];
  const pattern = /a/;
  const values = Array.of(pattern);
  use(values.indexOf(pattern) !== -1);
  use(values.indexOf(/a/) !== -1);
  use(values.indexOf(new RegExp("a")) !== -1);
  use(values.indexOf((calls.push("read"), pattern)) !== -1);
  use(values.lastIndexOf(pattern) !== -1);
  use(values.lastIndexOf(/a/) !== -1);
  use(values.lastIndexOf(new RegExp("a")) !== -1);
  use(values.lastIndexOf((calls.push("read"), pattern)) !== -1);
}
{
  const calls: string[] = [];
  const pattern = /a/;
  const values = Array.from([pattern]);
  use(values.indexOf(pattern) !== -1);
  use(values.indexOf(/a/) !== -1);
  use(values.indexOf(new RegExp("a")) !== -1);
  use(values.indexOf((calls.push("read"), pattern)) !== -1);
  use(values.lastIndexOf(pattern) !== -1);
  use(values.lastIndexOf(/a/) !== -1);
  use(values.lastIndexOf(new RegExp("a")) !== -1);
  use(values.lastIndexOf((calls.push("read"), pattern)) !== -1);
}
{
  const calls: string[] = [];
  const pattern = /a/;
  const values = new Array(pattern);
  use(values.indexOf(pattern) !== -1);
  use(values.indexOf(/a/) !== -1);
  use(values.indexOf(new RegExp("a")) !== -1);
  use(values.indexOf((calls.push("read"), pattern)) !== -1);
  use(values.lastIndexOf(pattern) !== -1);
  use(values.lastIndexOf(/a/) !== -1);
  use(values.lastIndexOf(new RegExp("a")) !== -1);
  use(values.lastIndexOf((calls.push("read"), pattern)) !== -1);
}
{
  new Uint8Array([1, 2]).indexOf(/a/ as never) !== -1;
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) !== -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) != -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) > -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) >= 0;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) === -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) == -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) <= -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) < 0;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) !== -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) != -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) > -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) >= 0;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) === -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) == -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) <= -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return "abb"; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) < 0;}
  search();
}
{
  const calls: string[] = [];
  use("abb".indexOf((calls.push("search"), "b"), (calls.push(/* keep */ "from"), 0)) !== -1);
  use("abb".indexOf((calls.push("search"), "b"), (calls.push(/* keep */ "from"), 2)) !== -1);
  use("abb".indexOf((calls.push("search"), "b"), (calls.push(/* keep */ "from"), 3)) !== -1);
  use("abb".indexOf((calls.push("search"), "b"), (calls.push(/* keep */ "from"), -1)) !== -1);
}
{
  const calls: string[] = [];
  use("abb".indexOf("b", (calls.push(/* keep */ "from"), 0)) !== -1);
  use("abb".indexOf("b", (calls.push(/* keep */ "from"), 2)) !== -1);
  use("abb".indexOf("b", (calls.push(/* keep */ "from"), 3)) !== -1);
  use("abb".indexOf("b", (calls.push(/* keep */ "from"), -1)) !== -1);
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) !== -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) != -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) > -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) >= 0;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) === -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) == -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) <= -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).indexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) < 0;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) !== -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) != -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) > -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) >= 0;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) === -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) == -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "b"))) <= -1;}
  search();
}
{
  const calls: string[] = [];
  function getReceiver() { calls.push("receiver"); return ["a", "b", "b"]; }
  function search() {return(getReceiver(/* receiver */).lastIndexOf((calls.push("first"), calls.push(/* search */ "second"), "z"))) < 0;}
  search();
}
{
  const calls: string[] = [];
  use(["a", "b", "b"].indexOf((calls.push("search"), "b"), (calls.push(/* keep */ "from"), 0)) !== -1);
  use(["a", "b", "b"].indexOf((calls.push("search"), "b"), (calls.push(/* keep */ "from"), 2)) !== -1);
  use(["a", "b", "b"].indexOf((calls.push("search"), "b"), (calls.push(/* keep */ "from"), 3)) !== -1);
  use(["a", "b", "b"].indexOf((calls.push("search"), "b"), (calls.push(/* keep */ "from"), -1)) !== -1);
}
{
  const calls: string[] = [];
  use(["a", "b", "b"].indexOf("b", (calls.push(/* keep */ "from"), 0)) !== -1);
  use(["a", "b", "b"].indexOf("b", (calls.push(/* keep */ "from"), 2)) !== -1);
  use(["a", "b", "b"].indexOf("b", (calls.push(/* keep */ "from"), 3)) !== -1);
  use(["a", "b", "b"].indexOf("b", (calls.push(/* keep */ "from"), -1)) !== -1);
}
{
  let calls = 0; function getValue() { calls++; return calls + 1; } const found = [1, 2].some(item => item === getValue()); JSON.stringify({found, calls});
}
{
  let value = 1; const found = [].some(item => item === (value += 1)); JSON.stringify({found, value});
}
{
  const target = 2; const object: any = {id: "item"};
  [].some(item => item === 0);
  [].some(item => item === -0);
  [].some(item => item === +2);
  [].some(item => item === -(-2));
  [].some(item => item === 1e999);
  [].some(item => item === -1e999);
  [].some(item => item === "item");
  [].some(item => item === true);
  [].some(item => item === false);
  [].some(item => item === null);
  [].some(item => item === 2n);
  [].some(item => item === undefined);
  [].some(item => item === `item`);
  [].some(item => item === /item/u);
  [].some(item => item === target);
  [].some(item => item === object.id);
  [].some(item => item === object?.id);
  [].some(item => item === object.missing);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === 0);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === -0);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === +2);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === -(-2));
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === 1e999);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === -1e999);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === "item");
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === true);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === false);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === null);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === 2n);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === undefined);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === `item`);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === /item/u);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === target);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === object.id);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === object?.id);
  [0, 2, "item", true, false, null, 2n, 1e999, undefined].some(item => item === object.missing);
}
{
  const array = [1]; const value = 1; const setup = () => undefined;
  setup()
  array.indexOf(value) < 0 as any ** 2;
}
{
  const array = [1]; const value = 2; const setup = () => undefined;
  setup();
  (array.indexOf(value) < 0 as any) ** 2;
}
export {};
