/**
 * Substitute the stock macOS `/bin/bash` PTY interpreter with a modern bash.
 *
 * DSH's minimal preset spawns `/bin/bash --noprofile --norc -i` (Apple bash 3.2,
 * C locale). Non-ASCII input then corrupts (bash 3.2 readline fast-write bug,
 * node-pty#833 / deepseek-harness#3391) or stalls as readline Meta bindings
 * (deepseek-harness#3522). This plugin shadows `ctx.subprocess.spawnTerminal`
 * and, only for spawns whose argv still names the stock `/bin/bash`, rewrites
 * the interpreter to `config.bashPath`, adds `--noediting`, and gives the child
 * a UTF-8 locale. Spawns that already use another shell pass through untouched,
 * so it composes with a preset `shellPath` override or dsh-shell rather than
 * fighting them. One-shot commands use `spawn`, not `spawnTerminal`, and are
 * never affected.
 */
export const name = 'pty-bash-fix'
export const inject = ['subprocess']

const MARK = Symbol.for('dsh-pty-bash-fix')

export function apply(ctx, config) {
  const bashPath = config?.bashPath
  if (typeof bashPath !== 'string' || bashPath.length === 0) {
    throw new Error('pty-bash-fix: config.bashPath must be a non-empty absolute path')
  }
  const svc = ctx.subprocess
  if (svc[MARK]) return // already wrapped (e.g. HMR reload kept the instance)
  const original = svc.spawnTerminal
  svc[MARK] = true
  svc.spawnTerminal = (spec) => {
    const i = spec.argv.indexOf('/bin/bash')
    if (i < 0) return original.call(svc, spec)
    const argv = [...spec.argv]
    argv[i] = bashPath
    if (!argv.includes('--noediting')) argv.splice(i + 1, 0, '--noediting')
    const env = { ...spec.env, LANG: 'en_US.UTF-8', LC_ALL: 'en_US.UTF-8' }
    return original.call(svc, { ...spec, argv, env })
  }
  ctx.effect(() => () => {
    delete svc.spawnTerminal
    delete svc[MARK]
  }, 'pty-bash-fix restore spawnTerminal')
}