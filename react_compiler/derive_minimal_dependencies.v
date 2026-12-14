module react_compiler

// Port of DeriveMinimalDependenciesHIR.ts: the fewest dependencies that stand for the ones a scope
// has, without reading a property of something that may be null.

enum PropertyAccess {
	optional_access
	unconditional_access
	optional_dependency
	unconditional_dependency
}

fn (a PropertyAccess) is_optional() bool {
	return a in [.optional_access, .optional_dependency]
}

fn (a PropertyAccess) is_dependency() bool {
	return a in [.optional_dependency, .unconditional_dependency]
}

fn (a PropertyAccess) merge(b PropertyAccess) PropertyAccess {
	dependency := a.is_dependency() || b.is_dependency()
	if a.is_optional() && b.is_optional() {
		return if dependency { PropertyAccess.optional_dependency } else { .optional_access }
	}
	return if dependency { PropertyAccess.unconditional_dependency } else { .unconditional_access }
}

// HoistableNode is a property that can be read, and if it is not null (`non_null`).
@[heap]
struct HoistableNode {
	reactive bool // a root
	non_null bool
mut:
	properties map[string]&HoistableNode
}

@[heap]
struct DependencyNode {
	identifier &Identifier = unsafe { nil } // a root
	reactive   bool // a root
	property   PropertyLiteral
	loc        SourceLocation
mut:
	access     PropertyAccess
	properties map[string]&DependencyNode
}

struct DependencyTree {
mut:
	hoistables map[voidptr]&HoistableNode
	deps       map[voidptr]&DependencyNode
}

fn conflicting_reactive_flag(identifier &Identifier) IError {
	return invariant_error('[DeriveMinimalDependenciesHIR] Conflicting reactive root flag',
		'Identifier ${print_identifier(identifier)}', generated_source)
}

fn new_dependency_tree(hoistables PathSet) !DependencyTree {
	mut tree := DependencyTree{}
	for _, item in hoistables {
		dep := item.full_path
		key := voidptr(dep.identifier)
		mut node := tree.hoistables[key] or {
			root := &HoistableNode{
				reactive: dep.reactive
				non_null: dep.path.len == 0 || !dep.path[0].optional
			}
			tree.hoistables[key] = root
			root
		}
		if node.reactive != dep.reactive {
			return conflicting_reactive_flag(dep.identifier)
		}
		for i, entry in dep.path {
			non_null := i + 1 >= dep.path.len || !dep.path[i + 1].optional
			name := entry.property.key()
			mut next := node.properties[name] or {
				child := &HoistableNode{
					non_null: non_null
				}
				node.properties[name] = child
				child
			}
			if next.non_null != non_null {
				return invariant_error('Conflicting access types', '', generated_source)
			}
			node = next
		}
	}
	return tree
}

fn (mut t DependencyTree) add(dep &ReactiveScopeDependency) ! {
	key := voidptr(dep.identifier)
	mut cursor := t.deps[key] or {
		root := &DependencyNode{
			identifier: dep.identifier
			reactive:   dep.reactive
			loc:        dep.loc
			access:     .unconditional_access
		}
		t.deps[key] = root
		root
	}
	if cursor.reactive != dep.reactive {
		return conflicting_reactive_flag(dep.identifier)
	}
	mut hoistable := t.hoistables[key] or { unsafe { &HoistableNode(nil) } }
	for entry in dep.path {
		non_null := !isnil(hoistable) && hoistable.non_null
		if !entry.optional && !non_null {
			break
		}
		name := entry.property.key()
		if !isnil(hoistable) {
			hoistable = hoistable.properties[name] or { unsafe { &HoistableNode(nil) } }
		}
		cursor = cursor.property(entry, if non_null {
			PropertyAccess.unconditional_access
		} else {
			.optional_access
		})
	}
	cursor.access = cursor.access.merge(.optional_dependency)
}

// property is makeOrMergeProperty.
fn (mut n DependencyNode) property(entry DependencyPathEntry, access PropertyAccess) &DependencyNode {
	name := entry.property.key()
	if mut child := n.properties[name] {
		child.access = child.access.merge(access)
		return child
	}
	child := &DependencyNode{
		property: entry.property
		access:   access
		loc:      entry.loc
	}
	n.properties[name] = child
	return child
}

// minimal is deriveMinimalDependencies.
fn (t &DependencyTree) minimal() []&ReactiveScopeDependency {
	mut results := []&ReactiveScopeDependency{}
	for _, root in t.deps {
		root.collect(root, [], mut results)
	}
	return results
}

fn (n &DependencyNode) collect(root &DependencyNode, path []DependencyPathEntry, mut results []&ReactiveScopeDependency) {
	if n.access.is_dependency() {
		results << &ReactiveScopeDependency{
			identifier: root.identifier
			reactive:   root.reactive
			path:       path
			loc:        n.loc
		}
		return
	}
	for _, child in n.properties {
		mut child_path := path.clone()
		child_path << DependencyPathEntry{
			property: child.property
			optional: child.access.is_optional()
			loc:      child.loc
		}
		child.collect(root, child_path, mut results)
	}
}
