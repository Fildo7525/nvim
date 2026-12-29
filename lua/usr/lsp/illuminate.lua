local METHOD = "textDocument/documentHighlight"

local M = {}
local group = vim.api.nvim_create_augroup("references", { clear = true })
local timer = assert(vim.uv.new_timer())
--- @class cache
--- @field tick integer (b:changetick) The total number of changes to the current buffer. It is incremented for each change.
--- @field refs table @see to_refs local function.
--- @field result table Clinet response result on textDocument/documentHighlight call.
--- @field enc 'utf-16'|'utf-32'|'utf-8' Client offset encoding
local cache = {}

--- @brief Convert LSP ranges to sorted (row, byte column) positions.
--- @param buf integer Buffer the ranges belong to.
--- @param result table List of LSP `DocumentHighlight` items.
--- @param enc string Offset encoding of the client ("utf-8", "utf-16" or "utf-32").
--- @return table refs List of `{ row, col, end_col }` sorted by position. `row` is 1-based,
--- columns are 0-based byte offsets and `end_col` is exclusive.
local function to_refs(buf, result, enc)
	local refs = {}
	for _, ref in ipairs(result) do
		local s, e = ref.range.start, ref.range["end"]
		local line = vim.api.nvim_buf_get_lines(buf, s.line, s.line + 1, false)[1] or ""
		local col = vim.str_byteindex(line, enc, s.character, false)
		local end_col = e.line == s.line
						and vim.str_byteindex(line, enc, e.character, false) or #line
		table.insert(refs, { row = s.line + 1, col = col, end_col = end_col })
	end

	table.sort(refs, function(a, b)
		return a.row < b.row or (a.row == b.row and a.col < b.col)
	end)
	return refs
end

--- @brief Find the cached reference under the cursor of the current window.
--- @param buf integer Buffer whose cache is searched.
--- @return integer|nil index Index of the reference, or nil if the cache is stale
--- or the cursor is not on a cached reference.
--- @return table|nil refs The cached references, returned together with `index`.
local function cached_index(buf)
	local c = cache[buf]

	if not c or c.tick ~= vim.api.nvim_buf_get_changedtick(buf) then return end

	local row, col = unpack(vim.api.nvim_win_get_cursor(0))
	for i, r in ipairs(c.refs) do
		if r.row == row
			and col >= r.col
			and col < r.end_col
		then
			return i, c.refs
		end
	end
end

--- @brief Asynchronously request references, then cache and highlight them.
--- @param buf integer Buffer to send the request for.
--- @param callback function|nil Called after the cache and highlights are updated.
--- Not called if no client supports the method or the reply is outdated.
local function request(buf, callback)
	local client = vim.lsp.get_clients({ bufnr = buf, method = METHOD })[1]
	if not client then return end

	local enc = client.offset_encoding
	local tick = vim.api.nvim_buf_get_changedtick(buf)
	local pos = vim.api.nvim_win_get_cursor(0)
	local params = vim.lsp.util.make_position_params(0, enc)

	client:request(METHOD, params, function(_, result)
		-- drop replies that arrive after the cursor or text changed
		if vim.api.nvim_get_current_buf() ~= buf
			or vim.api.nvim_buf_get_changedtick(buf) ~= tick
			or not vim.deep_equal(vim.api.nvim_win_get_cursor(0), pos) then
			return
		end
		result = result or {}
		cache[buf] = { tick = tick, refs = to_refs(buf, result, enc), result = result, enc = enc }
		vim.lsp.util.buf_clear_references(buf)
		vim.lsp.util.buf_highlight_references(buf, result, enc)
		if callback then callback() end
	end, buf)
end

--- @brief Jump to another reference of the symbol under the cursor, wrapping around.
--- A count prefix skips that many references.
--- @param direction integer 1 for the next reference, -1 for the previous one.
function M.jump(direction)
	local buf = vim.api.nvim_get_current_buf()
	local count = vim.v.count1

	-- Move the cursor using the cached references and record the jump.
	local function move()
		local i, refs = cached_index(buf)
		if not i then return end

		local target = refs[(i + direction * count - 1) % #refs + 1]

		 -- add to jumplist
		vim.cmd("normal! m'")
		vim.api.nvim_win_set_cursor(0, { target.row, target.col })

		vim.api.nvim_echo({ { ("[%d/%d]"):format(i, #refs) } }, false, {})
	end

	if cached_index(buf) then
		-- read from chached
		move()
	else
		-- not cached yet, jump when the reply arrives
		request(buf, move)
	end
end

--- @brief Set up reference mappings and autocommands for a buffer.
--- Does nothing if the client does not support document highlights.
--- @param client vim.lsp.Client Client being attached.
--- @param bufnr integer Buffer the client is attached to.
function M.on_attach(client, bufnr)
	if not client:supports_method(METHOD, bufnr) then return end

	vim.api.nvim_clear_autocmds({ group = group, buffer = bufnr })
	vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
		group = group, buffer = bufnr,
		-- Refresh highlights after the cursor moves.
		callback = function()
			timer:stop()
			-- scheduled, so it runs after any other CursorMoved autocmds
			-- Redraw from the cache, or start the request timer.
			vim.schedule(function()
				if vim.api.nvim_get_current_buf() ~= bufnr then return end
				vim.lsp.util.buf_clear_references(bufnr)

				if cached_index(bufnr) then
					local c = cache[bufnr]
					vim.lsp.util.buf_highlight_references(bufnr, c.result, c.enc)
				else
					-- Request references once the cursor has rested for 50 ms.
					timer:start(50, 0, vim.schedule_wrap(function()
						if vim.api.nvim_get_current_buf() == bufnr then
							request(bufnr)
						end
					end))
				end
			end)
		end,
	})

	vim.api.nvim_create_autocmd("BufLeave", {
		group = group, buffer = bufnr,
		-- Cancel a pending request and clear highlights when leaving the buffer.
		callback = function()
			timer:stop()
			vim.lsp.util.buf_clear_references(bufnr)
		end,
	})

	vim.api.nvim_create_autocmd("BufWipeout", {
		group = group, buffer = bufnr,
		-- Drop the cache entry of a wiped buffer.
		callback = function() cache[bufnr] = nil end,
	})
end

return M
