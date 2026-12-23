#compdef tofu-state

_arguments -C \
  '(-h --help)'{-h,--help}'[show usage]' \
  '1:command:->command' \
  '*::arg:->args'

case "$state" in
  command)
    local -a commands
    commands=(
      'sync:Sync local state with KeePassXC'
      'pull:Pull state from KeePassXC'
      'push:Push local state to KeePassXC'
      'lock-file:Print the state lock file path'
      'entry-path:Print the KeePassXC entry path'
    )
    _describe 'command' commands
    ;;
  args)
    case "$words[1]" in
      sync)
        _arguments \
          '--root=[Terraform root directory]:directory:_files -/' \
          '--all[Sync every Terraform root in the repository]' \
          '--force-local[Overwrite KeePassXC state with local state]' \
          '--force-remote[Overwrite local state with KeePassXC state]'
        ;;
      pull|push|lock-file|entry-path)
        _arguments '--root=[Terraform root directory]:directory:_files -/'
        ;;
    esac
    ;;
esac
