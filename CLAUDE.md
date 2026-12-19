# retail_medallion_analytics

## Editing code: always visible in Neovim

Fabri follows the work from Neovim, not from the Claude Code transcript. A
change they cannot see is a change they cannot correct in time.

The mechanism is automatic, via hooks in `~/.claude/settings.json`:

1. **Before** each `Edit`/`Write`, if the file **already exists**, Neovim opens
   it in a tab and brings it to the front (`ClaudeAgentOpen`).
2. **After** writing, Neovim re-reads the file from disk at once and `editflash`
   replays the change letter by letter over the buffer (`ClaudeAgentSync`).
3. A **new** file is opened in step 2, not in step 1. This is not an oversight:
   a buffer open on a non-existent file makes Neovim throw the modal W13 prompt
   the moment the file appears, and that freezes the editor. The animation looks
   the same, starting from empty.
4. When the animation ends, Neovim **saves** the buffer (`:noautocmd write`, so
   that a format-on-save does not rewrite what was just put there). If the
   buffer held unsaved changes of yours, it leaves them alone: it warns and
   respects them.
5. The hook does not hand control back until Neovim says it has finished
   (`ClaudeAgentBusy` returns 0). One file at a time: open, be seen, be saved,
   next. 8s cap in case the editor does not answer.
6. If no Neovim is listening, the hook **denies the `Edit`/`Write`**. This is
   not a warning: the write does not happen. It used to only print a
   `systemMessage`, which Fabri sees but the agent does not, so the agent kept
   writing blind without ever noticing.

Pieces: `~/.claude/hooks/nvim-sync.ps1` and, in the Neovim config,
`lua/fabri/core/agentserver.lua` + `autoreload.lua` + `editflash.lua`.

### Rules for me

- **If an `Edit`/`Write` comes back denied by the hook, stop and say so.** Do
  not retry, and do not look for another way to write the file (`Bash`,
  `python`, heredoc): skipping the channel is exactly editing blind.
- The hook finds Neovim through the registry entry `agentserver.lua` publishes
  and, failing that, by enumerating the `\\.\pipe\nvim.*` named pipes. For the
  channel to exist, that instance must have the config loaded: if Fabri opened
  Neovim before a change to these files, it has to be **restarted** (Lua caches
  modules).
- Prefer **several small edits in a row** to one giant Write: the first can be
  followed, the second goes past as a blur.
- Changes **touching more than 600 lines are not animated** (an `editflash`
  limit), the lines only light up. If a file is going to grow a lot, build it
  in parts.
- This holds for code. For generated files (`target/`, `logs/`,
  `dbt_packages/`) it does not matter.
