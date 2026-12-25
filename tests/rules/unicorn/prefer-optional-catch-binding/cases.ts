/* Comments and Unicode: ñ 😀 */
export {};
try {} catch (error) {}
try {} catch (error) { error; }
try {} catch (error: unknown) {}
try {} catch (error: /* ñ */ unknown) {}
try {} catch /* a */ ( /* b */ 名前 /* c */ ) /* d */ { '😀'; }
try {} catch(error){}
try {} catch (error)

{}
try {} catch ({}) {}
try {} catch ({ message }) {}
try {} catch ([error]) {}
try {} catch (error) { eval('error'); }
try {} catch (error) { () => { eval('error'); }; }
try {} catch (error) { (0, eval)('1'); }
try {} catch (error) { eval?.('1'); }
try {} catch (error) { let error2 = 1; { const error = 2; error; } }
try {} catch (error) { var error; }
try {} catch (error) { type A = typeof error; }
try {} catch (error) { error = 1; }
try {} catch (outer) { try {} catch (inner) { outer; } }
try {} catch (outer) { try {} catch (inner) { inner; } }
try {} catch {}
