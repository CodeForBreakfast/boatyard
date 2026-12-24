import type { On } from 'claude-code'
import { expect, test } from 'claude-code/testing'

// The engine beneath the plugin: one session and the plugin's store.
function session(on: On) {
  const store: Record<string, unknown> = {}
  on('store.get', (_$, e) => ({ value: store[e.key] }))
  on('store.set', (_$, e) => {
    store[e.key] = e.value
    return { value: undefined }
  })
  on('session.id', () => ({ value: 'session-1' }))
  on('env.get', () => ({ value: undefined }))
  on('skill.prompt', (_$, e) => ({ text: e.text }))
  on('classic.SessionStart', () => ({}))
}

const SKILLS = '/plugins/boatyard/skills'

const loadSkill = (skill: string, pluginName = 'boatyard') => ({
  skill: `${pluginName}:${skill}`,
  text: `the ${skill} skill`,
  pluginName,
  source: 'plugin',
  path: `${SKILLS}/${skill}/SKILL.md`,
})

test('a compacted steward is told to read its whole skill file again', async ($, on) => {
  session(on)
  await $.skill.prompt(loadSkill('steward'))

  const result = await $.classic.SessionStart({ source: 'compact', session_id: 'session-1' })
  expect(result.additionalContext?.length).toBe(1)
  expect(result.additionalContext?.[0]).toContain(`${SKILLS}/steward/SKILL.md`)
})

test('a compacted worker is told to read its whole skill file again', async ($, on) => {
  session(on)
  await $.skill.prompt(loadSkill('worker'))

  const result = await $.classic.SessionStart({ source: 'compact', session_id: 'session-1' })
  expect(result.additionalContext?.[0]).toContain(`${SKILLS}/worker/SKILL.md`)
})

test('a seat that muster handed to the steward skill is pointed at the steward skill', async ($, on) => {
  session(on)
  await $.skill.prompt(loadSkill('muster'))
  await $.skill.prompt(loadSkill('steward'))

  const result = await $.classic.SessionStart({ source: 'compact', session_id: 'session-1' })
  expect(result.additionalContext?.length).toBe(1)
  expect(result.additionalContext?.[0]).toContain(`${SKILLS}/steward/SKILL.md`)
})

test('a seat compacted while it musters an effort is not sent to the steward skill', async ($, on) => {
  session(on)
  await $.skill.prompt(loadSkill('muster'))

  const result = await $.classic.SessionStart({ source: 'compact', session_id: 'session-1' })
  expect(result.additionalContext ?? []).toEqual([])
})

test('a resumed steward is left to its wake ritual', async ($, on) => {
  session(on)
  await $.skill.prompt(loadSkill('steward'))

  const result = await $.classic.SessionStart({ source: 'resume', session_id: 'session-1' })
  expect(result.additionalContext ?? []).toEqual([])
})

test("a compacted session that loaded no seat's skill is left alone", async ($, on) => {
  session(on)
  await $.skill.prompt(loadSkill('tally'))

  const result = await $.classic.SessionStart({ source: 'compact', session_id: 'session-1' })
  expect(result.additionalContext ?? []).toEqual([])
})

test("another plugin's steward skill is left alone", async ($, on) => {
  session(on)
  await $.skill.prompt(loadSkill('steward', 'elsewhere'))

  const result = await $.classic.SessionStart({ source: 'compact', session_id: 'session-1' })
  expect(result.additionalContext ?? []).toEqual([])
})
