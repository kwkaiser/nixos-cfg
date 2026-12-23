#compdef tofu

_arguments -C \
  '(-h --help)'{-h,--help}'[show help]' \
  '(-version --version)'{-version,--version}'[show version]' \
  '*-chdir=[switch to a different working directory]:directory:_files -/' \
  '1:command:->command'

case "$state" in
  command)
    local -a commands
    commands=(
      apply:Apply
      console:Console
      destroy:Destroy
      fmt:Format
      'force-unlock:Force unlock'
      get:Get
      graph:Graph
      import:Import
      init:Initialize
      output:Output
      plan:Plan
      providers:Providers
      refresh:Refresh
      show:Show
      state:State
      taint:Taint
      test:Test
      untaint:Untaint
      validate:Validate
      version:Version
      workspace:Workspace
    )
    _describe 'command' commands
    ;;
esac
