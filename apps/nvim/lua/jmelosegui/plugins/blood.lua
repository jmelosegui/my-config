-- Blood language support: filetype, indent and queries from the upstream
-- repo, a tree-sitter parser built from its mirror, and `blood lsp`.
return {
    {
        "anomalyco/blood",
        name = "blood.nvim",
        lazy = false,
        config = function(plugin)
            -- The Neovim files live in a subdirectory, which lazy.nvim cannot
            -- add to the runtimepath by itself.
            vim.opt.rtp:prepend(plugin.dir .. "/editors/nvim")
            vim.filetype.add({ extension = { blood = "blood" } })

            vim.api.nvim_create_autocmd("FileType", {
                pattern = "blood",
                callback = function()
                    -- Fails only when the parser has not been built yet.
                    if not pcall(vim.treesitter.start) then return end
                    vim.wo[0][0].foldmethod = "expr"
                    vim.wo[0][0].foldexpr = "v:lua.vim.treesitter.foldexpr()"
                    vim.wo[0][0].foldlevel = 99
                end,
            })

            if vim.fn.executable("blood") == 1 then
                vim.lsp.config("blood", {
                    cmd = { "blood", "lsp" },
                    filetypes = { "blood" },
                    root_dir = function(bufnr, on_dir)
                        local name = vim.api.nvim_buf_get_name(bufnr)
                        local root = vim.fs.root(name, "workspace.blood")
                            or vim.fs.root(name, "package.blood")
                            or vim.fs.root(name, ".git")
                        if root then on_dir(root) end
                    end,
                })
                vim.lsp.enable("blood")
            end
        end,
    },
    {
        -- Pre-generated parser sources. Neovim picks up parser/blood.* from
        -- the plugin directory, so nvim-treesitter is not needed.
        "anomalyco/tree-sitter-blood",
        lazy = false,
        build = function(plugin)
            local win = vim.fn.has("win32") == 1
            local cc = vim.fn.exepath("clang")
            if cc == "" then
                cc = win and [[C:\Program Files\LLVM\bin\clang.exe]] or "cc"
            end
            vim.fn.mkdir(plugin.dir .. "/parser", "p")
            local cmd = { cc, "-shared", "-O2", "-I", "src" }
            if not win then cmd[#cmd + 1] = "-fPIC" end
            vim.list_extend(cmd, {
                "-o", "parser/blood." .. (win and "dll" or "so"),
                "src/parser.c", "src/scanner.c",
            })
            -- On Windows clang needs INCLUDE and LIB from the VS dev shell,
            -- and cannot replace a parser this session has already loaded.
            local res = vim.system(cmd, { cwd = plugin.dir, text = true }):wait()
            if res.code ~= 0 then
                error("building the blood parser failed:\n" .. (res.stderr or ""))
            end
        end,
    },
}
