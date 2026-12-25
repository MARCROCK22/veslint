module rules

import css { Node }
import jsregexp

// Port of the `no-invalid-named-grid-areas` rule of @eslint/css 2.0.1.

const css_nga_messages = {
	'emptyGridArea':          'Grid area must contain at least one cell token.'
	'unevenGridArea':         'Grid area strings must have the same number of cell tokens.'
	'nonRectangularGridArea': "Cell tokens with name '{{name}}' must form a rectangle."
}

fn (mut f CssFile) no_invalid_named_grid_areas() {
	for i, step in f.steps {
		node := step.node
		if step.leaves || node.kind != .declaration || !css_is(node.first, .value)
			|| jsregexp.lower_case(node.name) !in ['grid-template-areas', 'grid-template', 'grid'] {
			continue
		}
		strings := node.first.children.filter(it.kind == .string_)
		if strings.len == 0 {
			continue
		}
		f.at(i, '01Declaration')
		mut grid := [][]string{}
		mut empty := []&Node{}
		mut uneven := []&Node{}
		for text in strings {
			trimmed := js_trim(text.value)
			if trimmed == '' {
				empty << text
				continue
			}
			row := css_nga_cells(trimmed)
			grid << row
			if row.len != grid[0].len {
				uneven << text
			}
		}
		if empty.len > 0 {
			for text in empty {
				f.report_node(text, Finding{ message_id: 'emptyGridArea' })
			}
			continue
		}
		if uneven.len > 0 {
			for text in uneven {
				f.report_node(text, Finding{ message_id: 'unevenGridArea' })
			}
			continue
		}
		mut area_names := []string{}
		for row in grid {
			for name in row {
				if name !in area_names && name.trim('.') != '' {
					area_names << name
				}
			}
		}
		for name in area_names {
			for row in css_nga_uneven_rows(grid, name) {
				f.report_node(strings[row], Finding{
					message_id: 'nonRectangularGridArea'
					data:       {
						'name': name
					}
				})
			}
		}
	}
}

// css_nga_cells splits a row at its spaces and tabs.
fn css_nga_cells(row string) []string {
	return row.replace('\t', ' ').split(' ').filter(it != '')
}

// css_nga_uneven_rows ports findNonRectangularAreas for a name: the rows where its cells are not the
// ones it has in a row before them.
fn css_nga_uneven_rows(grid [][]string, name string) []int {
	cells := grid.map(css_nga_places(it, name))
	mut rows := []int{}
	for i in 0 .. cells.len {
		for j in i + 1 .. cells.len {
			if cells[i].len > 0 && cells[j].len > 0 && cells[i] != cells[j] && j !in rows {
				rows << j
			}
		}
	}
	return rows
}

fn css_nga_places(row []string, name string) []int {
	mut places := []int{}
	for i, cell in row {
		if cell == name {
			places << i
		}
	}
	return places
}
