local telescope = require("telescope")
local actions = require("telescope.actions")
local action_layout = require "telescope.actions.layout"
local icons = require("usr.core.icons")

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
				["<M-p>"] = action_layout.toggle_preview,
			}
		},
	},
}

-- telescope.load_extension('ros')
