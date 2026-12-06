local telescope = require("telescope")
local actions = require("telescope.actions")
local action_layout = require "telescope.actions.layout"
local icons = require("usr.core.icons")
local make_entry = require("telescope.make_entry")

local function vimgrep_entry_maker(opts)
	local vimgrep = make_entry.gen_from_vimgrep(opts or {})
	return function(item)
		-- LSP items are tables {filename, lnum, col, text}; vimgrep expects a string
		local line = string.format(
			"%s:%d:%d:%s",
			vim.fn.fnamemodify(item.filename, ":."), -- relative path
			item.lnum,
			item.col,
			item.text or ""
		)
		return vimgrep(line)
	end
end

telescope.setup {
	defaults = {
		layout_config = {
			horizontal = {
				preview_cutoff = 0,
			},
			vertical = {
				preview_cutoff = 0,
			},
		},
		layout_strategy = 'vertical',

		prompt_prefix = icons.telescope.Prompt,
		selection_caret = icons.telescope.Selection,
		path_display = { "truncate" },

		mappings = {
			i = {
				["<C-k>"] = actions.cycle_history_prev,
				["<C-j>"] = actions.cycle_history_next,
				["<M-p>"] = action_layout.toggle_preview,

				-- refine: filter current live_grep results with a fuzzy prompt
				["<C-f>"] = actions.to_fuzzy_refine,

				-- all results -> quickfix (open it)
				["<C-q>"] = actions.send_to_qflist + actions.open_qflist,
				-- only <Tab>-selected -> quickfix (open it)
				["<M-q>"] = actions.send_selected_to_qflist + actions.open_qflist,

				-- your original: send selection and open every file
				["<C-o>"] = function(bufnr)
					local picker = require("telescope.actions.state").get_current_picker(bufnr)
					if #picker:get_multi_selection() > 0 then
						actions.send_selected_to_qflist(bufnr)
					else
						actions.send_to_qflist(bufnr)
					end
					vim.cmd.cfdo("edit")
				end,
			},
			n = {
				["<C-p>"] = action_layout.toggle_preview,
			}
		},
	},
	pickers = {
		lsp_reference = {
			entry_maker = vimgrep_entry_maker(),
			show_line = true,
		}
	},
}

-- telescope.load_extension('ros')
