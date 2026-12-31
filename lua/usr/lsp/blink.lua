return {
	completion = {
		documentation = {
			auto_show = true,
			auto_show_delay_ms = 500,
			treesitter_highlighting = true,
			draw = function(opts)
				if opts.item and opts.item.documentation and opts.item.documentation.value then
					local out = require("pretty_hover.parser").parse(opts.item.documentation.value)
					opts.item.documentation.value = out:string()
				end

				opts.default_implementation(opts)
			end,
			window = {
				border = "rounded",
			},
		},
		list = {
			selection = {
				preselect = false,
				auto_insert = true,
			},
		},
		menu = {
			auto_show = true,
			draw = {
				treesitter = { 'lsp' },
			},
		},
		ghost_text = {
			enabled = true,
		},
	},

	signature = {
		enabled = true,
		window = {
			border = "rounded",
		},
	},

	keymap = {
		preset = 'default',

		["<Tab>"] = { "select_next", "fallback"},
		["<S-Tab>"] = { "select_prev", "fallback"},

		["<C-p>"] = { "snippet_forward", "fallback"},
		["<C-n>"] = { "snippet_backward", "fallback"},
		["<CR>"] = { "accept", "fallback" },
	},
	sources = {
		default = { "snippets", "lsp", "path", "buffer" },

		providers = {
			snippets = {
				score_offset = 100,
				should_show_items = function(ctx)
					return ctx.trigger.initial_kind ~= "trigger_character"
				end,
			},
			lsp = {
				score_offset = 50,
			},
			path = {
				score_offset = 0,
			},
			buffer = {
				score_offset = -50,
			}
		},
	},
	cmdline = {
		completion = {
			list = {
				selection = {
					preselect = false,
					auto_insert = true,
				},
			},
		},
		keymap = {
			["<C-space>"] = { "show_and_insert", "fallback" },
		},
	},
}
