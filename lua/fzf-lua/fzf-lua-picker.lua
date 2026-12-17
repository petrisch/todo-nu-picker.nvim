-- Get todos with fzf.lua.
-- https://github.com/ibhagwan/fzf-lua/wiki/Advanced#fzf-exec-api

local M = {}

M.setup = function(todo_opts)
	Nu_config = todo_opts.nu_config or "~/.config/nushell/config.nu"
	Wiki_path = todo_opts.wiki_path or "~/wiki"

	function Pick()
		M.fzf_pick_todo(todo_opts)
	end

	vim.keymap.set("n", "<leader>fx", Pick, { silent = true, desc = "Get todos" })
end

local function todos_to_quickfix(selected, wiki_path)
	local items = {}

	for _, line in ipairs(selected) do
		local fields = vim.split(line, "\t", { plain = true })

		if #fields >= 4 then
			local lnum = tonumber(fields[4])

			if lnum then
				table.insert(items, {
					filename = vim.fs.normalize(vim.fn.expand(wiki_path) .. "/" .. vim.trim(fields[3]) .. ".md"),
					lnum = lnum,
					col = 1,
					text = vim.trim(fields[1]) .. " " .. vim.trim(fields[2]),
				})
			end
		end
	end

	if #items == 0 then
		vim.notify("No TODOs to add to quickfix", vim.log.levels.WARN)
		return
	end

	vim.fn.setqflist({}, "r", {
		title = "TODOs",
		items = items,
	})

	vim.cmd("copen")
end

M.fzf_pick_todo = function(todo_opts)
	local fzf_lua = require("fzf-lua")
	local fzf_config = vim.deepcopy(fzf_lua.config or {})

	local fzf_actions_files = vim.deepcopy(fzf_config.defaults.actions.files or {})

	local lines = {}

	local my_actions = {
		default = function(selected)
			if not selected or not selected[1] then
				return
			end

			local fields = vim.split(selected[1], "\t", { plain = true })

			local file = vim.fs.normalize(vim.fn.expand(todo_opts.wiki_path) .. "/" .. vim.trim(fields[3]) .. ".md")

			local lnum = tonumber(fields[4])

			if not lnum then
				vim.notify("Invalid TODO line number", vim.log.levels.ERROR)
				return
			end

			vim.cmd.edit(vim.fn.fnameescape(file))
			vim.api.nvim_win_set_cursor(0, { lnum, 0 })
		end,

		["ctrl-q"] = {
			fn = function(selected)
				todos_to_quickfix(selected, todo_opts.wiki_path)
			end,
			prefix = "select-all",
		},
	}

	local config = {
		prompt = "todos> ",

		fzf_opts = {
			["--delimiter"] = "\t",
			["--with-nth"] = "1,2,3,4",
			["--nth"] = "1,2,3,4",
			["--multi"] = true,
		},

		keymap = {
			fzf = {
				["ctrl-q"] = false,
			},
		},

		actions = my_actions,
	}

	local opts = config

	local result = vim.system({
		"nu",
		"--config",
		vim.fn.expand(todo_opts.nu_config),
		"-c",
		"td | to tsv --noheaders ",
	}, { text = true }):wait()

	if result.code ~= 0 then
		vim.notify(result.stderr or "Nushell command failed", vim.log.levels.ERROR)
		return
	end

	lines = vim.split(result.stdout, "\n", { trimempty = true })

	-- Remove nushell escape sequences
	for i, line in ipairs(lines) do
		lines[i] = line:gsub("\27%][^\7]*\7", ""):gsub("\r", ""):gsub("^ +", "")
	end

	fzf_lua.fzf_exec(lines, opts)
end

return M
