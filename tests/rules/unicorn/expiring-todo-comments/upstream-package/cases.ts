// TODO [2200-12-12]: Too long... Can you feel it?
export const case1 = 1;

// FIXME [2200-12-12]: Too long... Can you feel it?
export const case2 = 2;

// XXX [2200-12-12]: Too long... Can you feel it?
export const case3 = 3;

// TODO (lubien) [2200-12-12]: Too long... Can you feel it?
export const case4 = 4;

// FIXME [2200-12-12] (lubien): Too long... Can you feel it?
export const case5 = 5;

// Expire Condition [2000-01-01]: new term name
export const case6 = 6;

// TODO [>2000]: We sure didn't past this version
export const case7 = 7;

// TODO [>1000]: partial version with > should use semver range semantics
export const case8 = 8;

// TODO [find-up-simple@>1]: find-up-simple is 1.0.1 so >1 should not trigger
export const case9 = 9;

// TODO [engine:node@>22]: node engine is 22.x so >22 should not trigger
export const case10 = 10;

// TODO [peer:eslint@>=11]: peer eslint floor is 10.x so >=11 should not trigger
export const case11 = 11;

// TODO [peer:eslint@>10]: `>10` means `>=11.0.0`, so the 10.x floor should not trigger
export const case12 = 12;

// TODO [peer:does-not-exist@>=1]: a peer dependency we don't declare never triggers
export const case13 = 13;

// TODO [peer:find-up-simple@>=1]: `find-up-simple` is a dependency but not a peer dependency, so `peer:` never triggers
export const case14 = 14;

// TODO [-find-up-simple]: We actually use this.
export const case15 = 15;

// TODO [+popura]: I think we won't need a broken package.
export const case16 = 16;

// TODO [semver@>1000]: Welp hopefully we won't get at that.
export const case17 = 17;

// TODO [semver@>=1000]: Welp hopefully we won't get at that.
export const case18 = 18;

// TODO [@lubien/fixture-beta-package@>=1.0.0]: we are using a pre-release
export const case19 = 19;

// TODO [@lubien/fixture-beta-package@>=1.0.0-gamma.1]: beta comes first from gamma
export const case20 = 20;

// TODO [@lubien/fixture-beta-package@>=1.0.0-beta.2]: we are in beta.1
export const case21 = 21;

// TODO [2200-12-12, -find-up-simple]: Combo
export const case22 = 22;

// TODO [2200-12-12, -find-up-simple, +popura]: Combo
export const case23 = 23;

// TODO [2200-12-12, -find-up-simple, +popura, semver@>=1000]: Combo
export const case24 = 24;

// TODO [engine:node@>=100]: When we start supporting only >= 10
export const case25 = 25;

// TODO [2000-01-01]: Expired dates are ignored by default
export const case26 = 26;

// TODO [2200-12-12]: Multiple
		// TODO [2200-12-12]: Lines
export const case27 = 27;

/*
		  * TODO [2200-12-12]: Yet
		  * TODO [engine:node@>=100]: Another
		  * TODO [+popura]: Way
		  */
export const case28 = 28;

// TODO
export const case29 = 29;

// TODO [invalid]
export const case30 = 30;

// TODO [] might have [some] that [try [to trick] me]
export const case31 = 31;

// TODO [but [it will]] [fallback] [[[ to the default ]]] rule [[
export const case32 = 32;

/*
			* Something here
			* TODO [engine:node@>=8]: Invalid
			* Also something here
			*/
export const case33 = 33;

// TODO [2200-12-12, 2200-12-12]: Multiple dates
export const case34 = 34;

// TODO [2200-12-12, 2200-12-12]: Multiple dates are still invalid
export const case35 = 35;

// TODO [>1]: if your package.json version is >1
export const case36 = 36;

// TODO [>1, >2]: multiple package versions
export const case37 = 37;

// TODO [>=1]: if your package.json version is >=1
export const case38 = 38;

// TODO [+find-up-simple]: when you install `find-up-simple`
export const case39 = 39;

// TODO [-popura]: when you uninstall `popura`
export const case40 = 40;

// TODO [find-up-simple@>=1]: when `find-up-simple` version is >= 1
export const case41 = 41;

// TODO [engine:node@>=8]: when support is for node >= 8
export const case42 = 42;

// TODO [peer:eslint@>=9]: when the peer eslint floor reaches >= 9
export const case43 = 43;

// TODO [peer:eslint@>8]: when the peer eslint floor reaches > 8
export const case44 = 44;

// TODO [find-up-simple@>0.2.0]: when `find-up-simple` version is > 0.2.0
export const case45 = 45;

// TODO [@lubien/fixture-beta-package@>=1.0.0-alfa.1]: when `@lubien/fixture-beta-package` version is >= 1.0.0-alfa.1
export const case46 = 46;

// TODO [@lubien/fixture-beta-package@>=1.0.0-beta.1]: when `@lubien/fixture-beta-package` version is >= 1.0.0-beta.1
export const case47 = 47;

// TODO [@lubien/fixture-beta-package@>=1.0.0-beta.0]: when `@lubien/fixture-beta-package` version is >= 1.0.0-beta.0
export const case48 = 48;

// TODO [@lubien/fixture-beta-package@>0.9]: when `@lubien/fixture-beta-package` prerelease version is > 0.9
export const case49 = 49;

// TODO [semver>1]: Missing @.
export const case50 = 50;

// TODO [> 1]: Remove whitespace when it can fix.
export const case51 = 51;

// TODO [semver@> 1]: Remove whitespace when it can fix.
export const case52 = 52;

// TODO [semver @>1]: Remove whitespace when it can fix.
export const case53 = 53;

// TODO [semver@>= 1]: Remove whitespace when it can fix.
export const case54 = 54;

// TODO [semver @>=1]: Remove whitespace when it can fix.
export const case55 = 55;

// TODO [engine:node @>=1]: Remove whitespace when it can fix.
export const case56 = 56;

// TODO [engine:node@>= 1]: Remove whitespace when it can fix.
export const case57 = 57;

// TODO [2200-12-12, >1, 2200-12-12, >2]: Multiple dates and package versions
export const case58 = 58;

// TODO [-popura, find-up-simple@>=1]: Combine not having a package with version match
export const case59 = 59;

// TODO [+find-up-simple, -popura]: Combine presence/absence of packages
export const case60 = 60;

// TODO [semver @>=1, -popura]: Package uninstalled and whitespace error
export const case61 = 61;

// TODO [>=1]: Remove the fallback for [browser, node].
export const case62 = 62;

// TODO [engine:node@>=1.2.3.4]: Invalid version syntax.
export const case63 = 63;

// TODO [peer:eslint@>=1.2.3 (notes)]: An annotated condition is not a version.
export const case64 = 64;

// TODO [find-up-simple@>=0.0.1.2]: Invalid dependency comparison.
export const case65 = 65;

