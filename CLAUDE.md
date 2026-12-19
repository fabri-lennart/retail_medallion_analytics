# retail_medallion_analytics

## Editar codigo: siempre a la vista en Neovim

Fabri sigue el trabajo desde Neovim, no desde el transcript de Claude Code. Un
cambio que el no ve es un cambio que no puede corregir a tiempo.

El mecanismo es automatico, via hooks en `~/.claude/settings.json`:

1. **Antes** de cada `Edit`/`Write`, si el archivo **ya existe**, Neovim lo abre
   en una tab y la pone delante (`ClaudeAgentOpen`).
2. **Despues** de escribir, Neovim relee el disco al instante y `editflash`
   reproduce el cambio letra a letra sobre el buffer (`ClaudeAgentSync`).
3. Un archivo **nuevo** se abre en el paso 2, no en el 1. No es un descuido: un
   buffer abierto sobre un archivo inexistente hace que Neovim suelte el prompt
   modal W13 en cuanto el archivo aparece, y eso congela el editor. La animacion
   se ve igual, arrancando de vacio.
4. Cuando la animacion termina, Neovim **guarda** el buffer (`:noautocmd write`,
   para que un format-on-save no reescriba lo recien puesto). Si el buffer tenia
   cambios tuyos sin guardar, no lo toca: avisa y los respeta.
5. El hook no devuelve el control hasta que Neovim dice que ha terminado
   (`ClaudeAgentBusy` devuelve 0). Un archivo por vez: abrir, verse, guardarse,
   siguiente. Tope de 8s por si el editor no contesta.
6. Si no hay ningun Neovim escuchando, el hook **deniega el `Edit`/`Write`**. No
   es un aviso: la escritura no ocurre. Antes solo imprimia un `systemMessage`,
   que lo ve Fabri pero no el agente, asi que el agente seguia escribiendo a
   ciegas sin enterarse.

Piezas: `~/.claude/hooks/nvim-sync.ps1` y, en la config de Neovim,
`lua/fabri/core/agentserver.lua` + `autoreload.lua` + `editflash.lua`.

### Reglas para mi

- **Si un `Edit`/`Write` vuelve denegado por el hook, parar y decirselo.** No
  reintentar, y no buscar otra via para escribir el archivo (`Bash`, `python`,
  heredoc): saltarse el canal es exactamente editar a ciegas.
- El hook busca Neovim por el registro que publica `agentserver.lua` y, si ese
  falla, enumerando las named pipes `\\.\pipe\nvim.*`. Para que el canal exista,
  esa instancia tiene que tener la config cargada: si Fabri abrio Neovim antes
  de un cambio en estos archivos, hay que **reiniciarlo** (Lua cachea modulos).
- Preferir **varios edits pequenos y seguidos** a un unico Write gigante: lo
  primero se ve, lo segundo pasa como un borron.
- Los cambios de **mas de 600 lineas tocadas no se animan** (limite de
  `editflash`), solo se encienden las lineas. Si un archivo va a crecer mucho,
  construirlo por partes.
- Esto vale para codigo. Para archivos generados (`target/`, `logs/`,
  `dbt_packages/`) da igual.
