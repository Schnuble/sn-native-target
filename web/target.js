'use strict'

const byId = id => document.getElementById(id)
const beam = byId('beam')
let labels
let resultTimer
const text = (id, value) => {
  const node = byId(id)
  const next = String(value ?? '—')
  if (node.textContent !== next) node.textContent = next
}

function theme(accent) {
  if (/^#[0-9a-f]{6}$/i.test(accent)) document.body.style.setProperty('--accent', accent)
  else document.body.style.removeProperty('--accent')
}

function clipboard(data) {
  const tint = Number.isInteger(data.clipTint) ? ' · ' + labels.tint + ' ' + data.clipTint : ''
  text('clipboard', (data.clipboard || '—') + tint)
}

function shortcut(action, key) {
  const node = byId(action + 'Key')
  const enabled = typeof key === 'string' && key.length > 0
  const container = action === 'toggle' ? node : node.parentElement
  container.hidden = !enabled
  node.textContent = enabled ? (labels.keys?.[key.toUpperCase()] ?? key) : ''
}

function boards(rows) {
  byId('boards').hidden = !rows?.length
  const list = byId('nearby')
  list.replaceChildren()
  for (const row of rows || []) {
    const line = document.createElement('div')
    const name = document.createElement('dt')
    const state = document.createElement('dd')
    name.textContent = row.name
    state.textContent = (row.present ? labels.verified : labels.catalog) + ' · ' + row.distance.toFixed(1) + ' m'
    if (row.present) state.className = 'verified'
    line.append(name, state)
    list.append(line)
  }
}

function render(info, hasHead) {
  const { kind, entity, status, ms } = info
  text('kind', labels.kinds[kind] ?? labels.unknown)
  text('action', labels[info.action] ?? labels.remove)
  const error = ['failure', 'unavailable', 'timeout', 'invalid'].includes(kind)
  byId('kind').dataset.tone = error ? 'error' : kind === 'probableDoor' ? 'hint'
    : ['none', 'pending', 'noPed', 'gone'].includes(kind) ? 'empty' : 'hit'
  text('distance', Number.isFinite(info.distance) ? info.distance.toFixed(2) + ' m' : '')
  byId('problem').hidden = !info.problem
  text('problem', info.problem)
  byId('object').hidden = !entity || kind === 'gone'
  text('model', info.model || labels.unnamed)
  byId('player').parentElement.hidden = !info.player
  text('player', info.player)
  text('entity', entity)
  text('key', info.key)
  text('hash', info.hash)
  for (const id of ['tint', 'parent', 'doorId', 'mechanism']) {
    byId(id).parentElement.hidden = info[id] == null
    text(id, info[id])
  }
  byId('points').hidden = !info.hit
  text('hit', info.hit)
  byId('objectPosition').hidden = !info.origin
  text('origin', info.origin)
  text('head', !hasHead ? labels.invisible : info.bone == null ? labels.estimated : labels.bone + ' ' + info.bone)
  text('status', (status ?? '—') + (ms == null ? '' : '  ·  ' + ms + ' ms'))
}

window.addEventListener('message', ({data}) => {
  if (data?.type === 'target:hide') {
    document.body.hidden = true
    labels = null
  } else if (data?.type === 'target:theme') {
    theme(data.accent)
  } else if (data?.type === 'target:layout') {
    document.body.classList.toggle('reserve', !!data.reserve)
  } else if (data?.type === 'target:show') {
    labels = data.labels
    theme(data.accent)
    document.body.classList.toggle('reserve', !!data.reserve)
    for (const el of document.querySelectorAll('[data-label]')) el.textContent = labels[el.dataset.label]
    byId('editor').hidden = !data.keys
    for (const action of ['toggle', 'copy', 'place', 'clear', 'interact', 'tintDown', 'tintUp', 'tintReset', 'scan', 'building', 'swing']) {
      shortcut(action, data.keys?.[action])
    }
    clipboard(data)
    boards(false)
    byId('result').hidden = true
    text('command', '/' + data.command)
    const client = data.doorBridge ? labels.nativeDoors : labels.standard
    text('settings', data.range + ' m · Flags ' + data.flags + ' · ' + labels.options + ' ' + data.options + ' · ' + client)
    render({kind:'pending'}, false)
    beam.style.display = 'none'
    document.body.hidden = false
  } else if (data?.type === 'target:scan' && labels) {
    boards(data.rows)
  } else if (data?.type === 'target:checking' && labels) {
    clearTimeout(resultTimer)
    text('result', data.message)
    byId('result').dataset.tone = 'pending'
    byId('result').hidden = false
  } else if (data?.type === 'target:edit' && labels) {
    clipboard(data)
    text('result', data.message)
    byId('result').dataset.tone = data.ok ? 'success' : 'error'
    byId('result').hidden = false
    clearTimeout(resultTimer)
    resultTimer = setTimeout(() => { byId('result').hidden = true }, 2700)
  } else if (data?.type === 'target:frame' && labels) {
    const visible = Number.isFinite(data.x) && Number.isFinite(data.y)
    if (visible) {
      beam.setAttribute('x1', data.x / 100 + '%')
      beam.setAttribute('y1', data.y / 100 + '%')
    }
    beam.style.display = visible ? '' : 'none'
    if (data.info) render(data.info, visible)
  }
})

const resource = window.GetParentResourceName?.()
if (resource) {
  fetch('https://' + resource + '/targetReady', {
    method: 'POST', headers: {'Content-Type': 'application/json'}, body: '{}'
  }).catch(() => {})
}
