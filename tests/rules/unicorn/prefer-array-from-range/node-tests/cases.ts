// The code of the tests of the rule that run it (`nodeTest`), which are not in upstream.json.
{
  new [...Array(3).keys()].constructor(2);
  new ([...Array(3).keys()]).constructor(2);
}
export {};
