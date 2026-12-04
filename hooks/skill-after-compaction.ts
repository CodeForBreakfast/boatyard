import type { Register } from 'claude-code'

// A seat runs one of these skills for its whole session.
const SEAT_SKILL = /(^|:)(steward|worker)$/

const seatSkillKey = (sessionId: string) => `seat-skill/${sessionId}`

const readSkillAgain = (path: string) =>
  [
    'This session was just compacted, and Claude Code kept at most the start of your boatyard skill.',
    `Read the whole of ${path} with the Read tool before you act again,`,
    'so every rule below the cut is back in your context.',
  ].join(' ')

// Claude Code tells a compacted session not to load a skill again, so the
// seat reads the skill's file instead.
export const register: Register = (on) => {
  on('skill.prompt', { pluginName: 'boatyard', skill: SEAT_SKILL }, async ($, e, next) => {
    if (e.path) {
      // ponytail: one key per seat session, never pruned, as steward-resume's.
      await $.store.set(seatSkillKey(await $.session.id()), e.path)
    }
    return next(e)
  })

  on('classic.SessionStart', { source: 'compact' }, async ($, e, next) => {
    const result = await next(e)
    const path = await $.store.get(seatSkillKey(e.session_id))
    if (typeof path !== 'string') return result
    return { ...result, additionalContext: [...(result.additionalContext ?? []), readSkillAgain(path)] }
  })
}
