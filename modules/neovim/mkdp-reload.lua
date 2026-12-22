vim.api.nvim_create_autocmd({ 'BufReadPost', 'FileChangedShellPost' }, {
  group = vim.api.nvim_create_augroup('mkdp-reload', { clear = true }),
  callback = function(args)
    if vim.fn.exists('#MKDP_REFRESH_INIT' .. args.buf) == 0 then
      return
    end
    vim.api.nvim_buf_call(args.buf, function()
      vim.fn['mkdp#rpc#preview_refresh']()
    end)
  end,
})
