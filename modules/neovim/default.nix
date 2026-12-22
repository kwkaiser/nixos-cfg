{mkModuleOption, ...}: let
  hmModule = {
    pkgs,
    lib,
    config,
    ...
  }: let
    nvim-socket = pkgs.writeShellApplication {
      name = "nvim-socket";
      runtimeInputs = [pkgs.git];
      text = builtins.readFile ./nvim-socket.sh;
    };
    nvim-open = pkgs.writeShellApplication {
      name = "nvim-open";
      runtimeInputs =
        [
          config.programs.nvf.finalPackage
          config.programs.tmux.package
          nvim-socket
          pkgs.git
          pkgs.socat
        ]
        ++ lib.optional (config.programs.tmt.enable or false) config.programs.tmt.finalPackage;
      excludeShellChecks = ["SC2016"];
      text = builtins.readFile ./nvim-open.sh;
    };
    mkdp-css = pkgs.runCommand "mkdp-markdown.css" {} ''
      cat ${pkgs.vimPlugins.markdown-preview-nvim}/app/_static/markdown.css > $out
      cat >> $out <<'EOF'
      #page-ctn {
        max-width: 95vw;
      }
      .markdown-body table {
        width: max-content;
        max-width: 100%;
      }
      EOF
    '';
  in {
    imports = [./_ts.nix];

    home.sessionVariables.EDITOR = "nvim";

    home.packages = with pkgs; [
      ripgrep
      fd
      fzf
      tree-sitter
      imagemagick
      nvim-socket
      nvim-open
    ];

    xdg.configFile."kitty/open-actions.conf".text = ''
      protocol file
      fragment_matches L?[0-9]+.*
      action launch --type=background ${nvim-open}/bin/nvim-open ''${FILE_PATH} ''${FRAGMENT}

      protocol file
      action launch --type=background ${nvim-open}/bin/nvim-open ''${FILE_PATH}
    '';

    # Shell wrapper: opens neovim with git-based socket name for external RPC
    programs.zsh.initContent = ''
      nvim() {
        local session=""
        if [[ -n "$TMUX" ]]; then
          session=$(tmux display -p -t "$TMUX_PANE" '#S' 2>/dev/null)
        elif [[ -n "$HERDR_WORKSPACE_ID" ]]; then
          session="herdr:$HERDR_WORKSPACE_ID"
        fi
        local resolved=("''${(@f)$(${nvim-socket}/bin/nvim-socket "$PWD" "$session")}")
        if (( ''${#resolved} == 2 )); then
          local repo_root=$resolved[1] socket_path=$resolved[2]

          # Clean up stale socket if it exists but no process is listening
          if [[ -S "$socket_path" ]] && ! command nvim --server "$socket_path" --remote-expr "1" &>/dev/null; then
            rm -f "$socket_path"
          fi

          command nvim --listen "$socket_path" --cmd "cd $repo_root" "$@"
        else
          command nvim "$@"
        fi
      }
      vim() { nvim "$@"; }
    '';

    programs.neovim = {
      defaultEditor = true;
      vimAlias = false; # Handled via shell function above
    };

    programs.nvf = {
      enable = true;
      settings = {
        vim = {
          vimAlias = false; # Handled via shell function above
          globals.mapleader = " ";
          globals.mkdp_markdown_css = "${mkdp-css}";
          clipboard = {
            enable = true;
            registers = "unnamedplus";
          };
          options = {
            tabstop = 2;
            shiftwidth = 2;
            expandtab = true;
            timeoutlen = 300;
            ttimeoutlen = 10;
            diffopt = "internal,filler,closeoff,linematch:60,algorithm:histogram,indent-heuristic";
          };

          extraPlugins.review-comments = {
            package = pkgs.vimUtils.buildVimPlugin {
              pname = "review-comments";
              version = "0.1.0";
              src = ./plugins/review-comments;
            };
            setup = "require('review-comments').setup()";
          };

          theme = {
            enable = true;
            name = "gruvbox";
            style = "dark";
          };

          lsp = {
            enable = true;

            mappings = {
              # Disabled - using fzf-lua alternatives
              codeAction = null;
              listReferences = null;

              # Disabled: different bindings
              openDiagnosticFloat = "<leader>ldf";

              # Disabled - not used
              listImplementations = null;
              previousDiagnostic = null;
              hover = null;
              renameSymbol = "<leader>lsr";
              nextDiagnostic = null;
              goToDeclaration = null;
              signatureHelp = null;
              addWorkspaceFolder = null;
              removeWorkspaceFolder = null;
              listWorkspaceFolders = null;
              listWorkspaceSymbols = null;
              documentHighlight = null;
              listDocumentSymbols = null;
              toggleFormatOnSave = "<leader>lf";
              format = null; # Using formatOnSave instead
            };

            servers.basedpyright.root_markers = lib.mkForce [
              "uv.lock"
              "poetry.lock"
              "pyrightconfig.json"
              "Pipfile"
              "pyproject.toml"
              "requirements.txt"
              "setup.cfg"
              "setup.py"
              ".git"
            ];
          };

          fzf-lua = {
            enable = true;
            setupOpts = {
              lsp = {
                async_or_timeout = true;
              };
              keymap = {
                fzf = {
                  "ctrl-q" = "select-all+accept";
                  "ctrl-a" = "select-all";
                };
              };
              git = {
                branches = {
                  cmd = "git branch --color";
                  preview = "git log --max-count=16 --graph --pretty=oneline --abbrev-commit --color {1}";
                };
              };
            };
          };

          binds.whichKey.enable = true;

          autocomplete.nvim-cmp = {
            enable = true;
            sources = {
              nvim_lsp = "[LSP]";
              path = "[Path]";
              buffer = lib.mkForce null;
              treesitter = lib.mkForce null;
            };
          };
          autopairs.nvim-autopairs.enable = true;
          statusline.lualine = {
            enable = true;
            setupOpts = {
              tabline = {
                lualine_a = [
                  (lib.generators.mkLuaInline ''
                    {
                      'tabs',
                      mode = 1,
                      fmt = function(name, context)
                        return tab_format(name, context)
                      end,
                    }
                  '')
                ];
              };
              # activeSection.b was removed by nvf upstream; the raw
              # setupOpts.sections.lualine_b path replaces it.
              sections.lualine_b = [
                (lib.generators.mkLuaInline ''
                  {
                    "filetype",
                    colored = true,
                    icon_only = true,
                    icon = { align = 'left' }
                  }
                '')
                (lib.generators.mkLuaInline ''
                  {
                    "filename",
                    path = 1,
                    symbols = {modified = ' ', readonly = ' '},
                    separator = {right = '''}
                  }
                '')
              ];
            };
          };

          lsp.formatOnSave = true;

          languages = {
            enableTreesitter = true;
            beancount = {
              enable = true;
              format.enable = true;
            };
            toml = {
              enable = true;
              format.enable = true;
            };
            typst = {
              enable = true;
              format.enable = true;
              lsp.enable = true;
              treesitter.enable = true;
              extensions = {
                typst-preview-nvim.enable = true;
              };
            };
            markdown = {
              enable = true;
              lsp.enable = false; # marksman requires building dotnet from source
              treesitter.enable = true;
              extensions.markview-nvim = {
                enable = true;
                setupOpts = {
                  preview = {
                    enable = false;
                    filetypes = [
                      "markdown"
                      "quarto"
                      "rmd"
                    ];
                  };
                };
              };
            };
            python = {
              enable = true;
              format = {
                enable = true;
                type = [
                  "ruff-fix"
                  "ruff"
                ];
              };
              lsp.enable = true;
            };
            yaml.enable = true;
            sql.enable = true;
            rust.enable = true;
            bash.enable = true;
            go.enable = true;

            nix = {
              enable = true;
              extraDiagnostics.enable = true;
              format.enable = true;
              lsp.enable = true;
              treesitter.enable = true;
            };
          };

          git = {
            neogit.enable = true;
            neogit.setupOpts = {
              signing = {
                enabled = true;
              };
              integrations = {
                diffview = true;
              };
            };
          };

          utility.diffview-nvim = {
            enable = true;
            setupOpts = {
              show_untracked = true;
              watch_index = false;
              view = {
                default = {
                  disable_diagnostics = true;
                };
                file_history = {
                  disable_diagnostics = true;
                };
                merge_tool = {
                  layout = "diff3_mixed";
                };
              };
              keymaps = {
                view = [
                  [
                    "n"
                    "<leader>rc"
                    "<Cmd>lua require('review-comments').add_comment()<CR>"
                    {desc = "Add review comment";}
                  ]
                  [
                    "v"
                    "<leader>rc"
                    "<Cmd>lua require('review-comments').add_comment()<CR>"
                    {desc = "Add review comment (range)";}
                  ]
                  [
                    "n"
                    "<leader>rd"
                    "<Cmd>lua require('review-comments').delete_comment()<CR>"
                    {desc = "Delete review comment";}
                  ]
                  [
                    "n"
                    "<C-w>j"
                    "<Cmd>lua require('review-comments').focus_panel()<CR>"
                    {desc = "Focus review comment or window below";}
                  ]
                  [
                    "n"
                    "<leader>b"
                    "<Cmd>lua require('diffview.lib').get_current_view().panel:toggle(false)<CR>"
                    {desc = "Toggle the file panel";}
                  ]
                  [
                    "n"
                    "<leader>rC"
                    "<Cmd>lua require('review-comments').flush()<CR>"
                    {desc = "Flush comments to clipboard";}
                  ]
                  [
                    "n"
                    "q"
                    "<Cmd>lua require('review-comments').abort()<CR>"
                    {desc = "Discard comments and close";}
                  ]
                  [
                    "n"
                    "Q"
                    "<Cmd>lua require('review-comments').submit()<CR>"
                    {desc = "Flush comments and close";}
                  ]
                  [
                    "n"
                    "R"
                    "<Cmd>DiffviewRefresh<CR>"
                    {desc = "Refresh diffview";}
                  ]
                  [
                    "n"
                    "<leader>rr"
                    "<Cmd>DiffviewRefresh<CR>"
                    {desc = "Refresh diffview";}
                  ]
                  [
                    "n"
                    "<leader>rl"
                    "<Cmd>lua diffview_toggle_layout()<CR>"
                    {desc = "Toggle single/split layout";}
                  ]
                  [
                    "n"
                    "<leader>rh"
                    "<Cmd>lua diffview_toggle_highlight()<CR>"
                    {desc = "Toggle diff highlighting";}
                  ]
                  [
                    "n"
                    "<C-o>"
                    "<Cmd>lua diffview_jump_older()<CR>"
                    {desc = "Jump to older position in the diff";}
                  ]
                  [
                    "n"
                    "<M-i>"
                    "<Cmd>lua diffview_jump_newer()<CR>"
                    {desc = "Jump to newer position in the diff";}
                  ]
                ];
                file_panel = [
                  [
                    "n"
                    "<leader>b"
                    "<Cmd>lua require('diffview.lib').get_current_view().panel:toggle(false)<CR>"
                    {desc = "Toggle the file panel";}
                  ]
                  [
                    "n"
                    "<leader>rC"
                    "<Cmd>lua require('review-comments').flush()<CR>"
                    {desc = "Flush comments to clipboard";}
                  ]
                  [
                    "n"
                    "q"
                    "<Cmd>lua require('review-comments').abort()<CR>"
                    {desc = "Discard comments and close";}
                  ]
                  [
                    "n"
                    "Q"
                    "<Cmd>lua require('review-comments').submit()<CR>"
                    {desc = "Flush comments and close";}
                  ]
                  [
                    "n"
                    "R"
                    "<Cmd>DiffviewRefresh<CR>"
                    {desc = "Refresh diffview";}
                  ]
                  [
                    "n"
                    "<leader>rr"
                    "<Cmd>DiffviewRefresh<CR>"
                    {desc = "Refresh diffview";}
                  ]
                  [
                    "n"
                    "<leader>rl"
                    "<Cmd>lua diffview_toggle_layout()<CR>"
                    {desc = "Toggle single/split layout";}
                  ]
                  [
                    "n"
                    "<leader>rh"
                    "<Cmd>lua diffview_toggle_highlight()<CR>"
                    {desc = "Toggle diff highlighting";}
                  ]
                ];
                file_history_panel = [
                  [
                    "n"
                    "<leader>b"
                    "<Cmd>lua require('diffview.lib').get_current_view().panel:toggle(false)<CR>"
                    {desc = "Toggle the file panel";}
                  ]
                  [
                    "n"
                    "<leader>gc"
                    "<Cmd>lua diff_commit_at_cursor()<CR>"
                    {desc = "View full commit diff";}
                  ]
                  [
                    "n"
                    "<leader>gp"
                    "<Cmd>lua copy_commit_pr_url()<CR>"
                    {desc = "Copy PR URL for commit";}
                  ]
                  [
                    "n"
                    "<leader>gP"
                    "<Cmd>lua open_commit_pr()<CR>"
                    {desc = "Open PR for commit";}
                  ]
                  [
                    "n"
                    "<leader>gr"
                    "<Cmd>lua copy_commit_release_url()<CR>"
                    {desc = "Copy release URL for commit";}
                  ]
                  [
                    "n"
                    "<leader>gR"
                    "<Cmd>lua open_commit_release()<CR>"
                    {desc = "Open release for commit";}
                  ]
                  [
                    "n"
                    "q"
                    "<Cmd>DiffviewClose<CR>"
                    {desc = "Close history view";}
                  ]
                ];
              };
            };
          };
          utility.preview.markdownPreview = {
            enable = true;
            autoClose = false;
          };
          utility.snacks-nvim = {
            enable = true;
            setupOpts = {
              image = {
                enabled = true;
                doc.enabled = false;
              };
            };
          };

          filetree.neo-tree = {
            enable = true;
            setupOpts = {
              filesystem = {
                use_libuv_file_watcher = false;
                scan_mode = "shallow";
                find_by_full_path_words = false;
                async_directory_scan = "always";
              };
              git_status_async = true;
              enable_git_status = true;
              enable_diagnostics = false;
              window.mappings.P = lib.generators.mkLuaInline ''
                {
                  "toggle_preview",
                  config = {
                    use_float = true,
                    use_snacks_image = true,
                    use_image_nvim = false,
                  },
                }
              '';
            };
          };

          keymaps = [
            {
              key = "<C-s>";
              mode = [
                "n"
                "i"
              ];
              action = "<cmd>lua eslint_fix_all_sync()<CR><cmd>w<CR>";
              desc = "Save file";
            }

            # Files & buffers
            {
              key = "<leader>ff";
              mode = "n";
              action = "<cmd>lua require('fzf-lua').files()<CR>";
              desc = "Find files";
            }
            {
              key = "<leader>fb";
              mode = "n";
              action = "<cmd>lua require('fzf-lua').buffers()<CR>";
              desc = "Find buffers";
            }

            {
              key = "<leader>fm";
              mode = "n";
              action = "<cmd>lua require('fzf-lua').marks()<CR>";
              desc = "Find marks";
            }

            # Search
            {
              key = "<leader>fs";
              mode = "n";
              action = "<cmd>lua require('fzf-lua').live_grep()<CR>";
              desc = "Live grep";
            }

            {
              key = "<leader>qf";
              mode = "n";
              action = "<cmd>lua require('fzf-lua').quickfix()<CR>";
              desc = "Open quickfix list";
            }

            {
              key = "<leader>qc";
              mode = "n";
              action = "<cmd>lua vim.fn.setreg('+', table.concat(vim.tbl_map(function(e) return vim.fn.bufname(e.bufnr) .. ':' .. e.lnum .. ':' .. e.col .. ' ' .. e.text end, vim.fn.getqflist()), '\\n'))<CR>";
              desc = "Copy quickfix to clipboard";
            }

            # LSP
            {
              key = "<leader>la";
              mode = "n";
              action = "<cmd>lua require('fzf-lua').lsp_code_actions({ silent = true })<CR>";
              desc = "Code actions";
            }
            {
              key = "<leader>lrf";
              mode = "n";
              action = "<cmd>lua require('fzf-lua').lsp_references()<CR>";
              desc = "Code references";
            }
            {
              key = "<leader>lrc";
              mode = "n";
              action = "<cmd>lua vim.lsp.buf.references(nil, { on_list = function(opts) local root = vim.fn.system('git rev-parse --show-toplevel 2>/dev/null'):gsub('\\n', ''); local lines = vim.tbl_map(function(i) local f = i.filename; if root ~= '' and f:sub(1, #root) == root then f = f:sub(#root + 2) end; return f .. ':' .. i.lnum .. ':' .. i.col .. ' ' .. i.text end, opts.items); vim.fn.setreg('+', table.concat(lines, '\\n')); print('Copied ' .. #opts.items .. ' references') end })<CR>";
              desc = "Copy references to clipboard";
            }
            {
              key = "<leader>ldd";
              mode = "n";
              action = "<cmd>lua require('fzf-lua').diagnostics_document()<CR>";
              desc = "Diagnostics (file)";
            }
            {
              key = "<leader>ldw";
              mode = "n";
              action = "<cmd>lua require('fzf-lua').diagnostics_workspace()<CR>";
              desc = "Diagnostics (workspace)";
            }
            {
              key = "<leader>ldc";
              mode = "n";
              action = "<cmd>lua vim.fn.setreg('+', vim.diagnostic.get(0, {lnum = vim.fn.line('.') - 1})[1].message)<CR>";
              desc = "Copy diagnostic";
            }
            {
              key = "<M-i>";
              mode = "n";
              action = "<C-i>";
              desc = "Jump to newer position";
            }
            {
              key = "<leader>lt";
              mode = "n";
              action = "<cmd>lua vim.lsp.buf.hover()<CR>";
              desc = "Type description";
            }
            {
              key = "<leader>lrs";
              mode = "n";
              action = "<cmd>lsp restart<CR>";
              desc = "Restart LSP";
            }

            # Git
            {
              key = "<leader>gs";
              mode = "n";
              action = "<cmd>Neogit<CR>";
              desc = "Git status";
            }
            {
              key = "<leader>gh";
              mode = "n";
              action = "<cmd>lua open_file_history()<CR>";
              desc = "File history";
            }
            {
              key = "<leader>gL";
              mode = "n";
              action = "<cmd>lua copy_github_url()<CR>";
              desc = "Copy GitHub URL to clipboard";
            }
            {
              key = "<leader>gl";
              mode = [
                "n"
                "v"
              ];
              action = "<cmd>lua copy_file_location()<CR>";
              desc = "Copy file:line to clipboard";
            }
            {
              key = "<leader>gal";
              mode = [
                "n"
                "v"
              ];
              action = "<cmd>lua copy_file_location(true)<CR>";
              desc = "Copy repo-prefixed file:line to clipboard";
            }
            {
              key = "<leader>go";
              mode = "n";
              action = "<cmd>lua open_commit_pr()<CR>";
              desc = "Open PR for commit";
            }
            {
              key = "<leader>gdc";
              mode = "n";
              action = "<cmd>lua review_compare_branches()<CR>";
              desc = "Review compare branches";
            }
            {
              key = "<leader>gdm";
              mode = "n";
              action = "<cmd>lua review_branch_against_main()<CR>";
              desc = "Review branch against main";
            }
            {
              key = "<leader>gdb";
              mode = "n";
              action = "<cmd>lua diff_working_changes()<CR>";
              desc = "Diff working changes against branch";
            }
            {
              key = "<leader>b";
              mode = "n";
              action = "<cmd>:Neotree filesystem reveal float<CR>";
              desc = "Open filetree";
            }
            {
              key = "<leader>P";
              mode = "n";
              action = "<cmd>MarkdownPreview<CR>";
              desc = "Toggle markdown preview";
            }
            {
              key = "<Esc><Esc>";
              mode = "t";
              action = "<C-\\><C-n>";
              desc = "Exit terminal mode";
            }
          ];

          luaConfigRC.release-commit = builtins.readFile ./release-commit.lua;
          luaConfigRC.gitRoot = builtins.readFile ./git-root.lua;
          luaConfigRC.tab-format = builtins.readFile ./tab-format.lua;
          luaConfigRC.file-history = builtins.readFile ./file-history.lua;
          luaConfigRC.review-compare = builtins.readFile ./review-compare.lua;
          luaConfigRC.review-main = builtins.readFile ./review-main.lua;
          luaConfigRC.diff-status = builtins.readFile ./diff-status.lua;
          luaConfigRC.diff-commit = builtins.readFile ./diff-commit.lua;
          luaConfigRC.diffview-statusline = builtins.readFile ./diffview-statusline.lua;
          luaConfigRC.diffview-untracked = builtins.readFile ./diffview-untracked.lua;
          luaConfigRC.diffview-single-layout = builtins.readFile ./diffview-single-layout.lua;
          luaConfigRC.diffview-single-highlight = builtins.readFile ./diffview-single-highlight.lua;
          luaConfigRC.diffview-readonly = builtins.readFile ./diffview-readonly.lua;
          luaConfigRC.diffview-jump = builtins.readFile ./diffview-jump.lua;
          luaConfigRC.diffview-fzf-preview = builtins.readFile ./diffview-fzf-preview.lua;
          luaConfigRC.git-blame = builtins.readFile ./git-blame.lua;
          luaConfigRC.github-url = builtins.readFile ./github-url.lua;
          luaConfigRC.file-location = builtins.readFile ./file-location.lua;
          luaConfigRC.open-pr = builtins.readFile ./open-pr.lua;
          luaConfigRC.osc52-clipboard = builtins.readFile ./osc52-clipboard.lua;
          luaConfigRC.mkdp-reload = builtins.readFile ./mkdp-reload.lua;
        };
      };
    };
  };
in {
  options.nixos.modules.neovim = mkModuleOption {};
  options.darwin.modules.neovim = mkModuleOption {};
  options.homeManager.modules.neovim = mkModuleOption {};

  config.homeManager.modules.neovim = hmModule;

  config.nixos.modules.neovim = {config, ...}: {
    environment.variables.EDITOR = "nvim";
    home-manager.users.${config.mine.username}.imports = [hmModule];
  };
  config.darwin.modules.neovim = {config, ...}: {
    environment.variables.EDITOR = "nvim";
    home-manager.users.${config.mine.username}.imports = [hmModule];
  };
}
