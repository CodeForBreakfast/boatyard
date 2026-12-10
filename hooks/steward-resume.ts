import type { Register } from 'claude-code'

const STEWARD_SKILL = /(^|:)steward$/

const wakeRitual = (wakingPath: string) =>
  [
    'This session was resumed, and you are a boatyard steward.',
    'commy came back bound, so `current_identity` cannot tell this resume from a compaction.',
    `Read ${wakingPath} with the Read tool before you act,`,
    "then run the steward skill's whole wake ritual: Reachable, then Reconstruct.",
  ].join(' ')

const wakingPathBeside = (skillPath: string) => skillPath.replace(/[^/]*$/, 'waking.md')

const stewardKey = (sessionId: string) => `steward/${sessionId}`

// A resumed session keeps its id, so the plugin's store says which sessions
// loaded the steward skill, and where.
export const register: Register = (on) => {
  on('skill.prompt', async ($, e, next) => {
    if (e.pluginName === 'boatyard' && STEWARD_SKILL.test(e.skill) && e.path) {
      // ponytail: one key per steward session, never pruned, as compact-at-rest's opt-in.
      await $.store.set(stewardKey(await $.session.id()), e.path)
    }
    return next(e)
  })

  // A new process runs SessionStart before its REPL mounts, and the engine
  // refuses a prompt until then. An interactive session.start follows the mount.
  let resumedStewardSkillPath: string | undefined

  on('classic.SessionStart', async ($, e, next) => {
    const skillPath = e.source === 'resume' ? await $.store.get(stewardKey(e.session_id)) : undefined
    resumedStewardSkillPath = typeof skillPath === 'string' ? skillPath : undefined
    return next(e)
  })

  on('session.start', { isInteractive: true }, async ($, e, next) => {
    if (resumedStewardSkillPath) {
      const skillPath = resumedStewardSkillPath
      resumedStewardSkillPath = undefined
      void $.prompt.submit({ text: wakeRitual(wakingPathBeside(skillPath)) })
    }
    return next(e)
  })
}
