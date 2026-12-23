'use strict'

const byId = id => document.getElementById(id)
const footer = document.querySelector('footer')
const beam = byId('beam')
const trail = byId('trail')
const details = byId('details')
const feedback = byId('feedback')
const money = new Intl.NumberFormat('en-US', {style: 'currency', currency: 'USD', maximumFractionDigits: 0})
const metres = value => value.toFixed(2) + ' m'
let labels, keys, range, sample, clipKind, feedbackTimer
let previousActions = ''

function write(el, value) {
  const next = value == null ? '' : String(value)
  if (el.textContent !== next) el.textContent = next
}

function row(container, label, value, strong = false) {
  const term = document.createElement('dt')
  const description = document.createElement('dd')
  term.classList.toggle('strong', strong)
  write(term, label)
  write(description, value)
  container.append(term, description)
  return description
}

// Keep the small, frequently updated data grid mounted between samples.
const fields = new Map()
function detail(name, value, strong = false) {
  if (!fields.has(name)) fields.set(name, row(details, labels[name], '', strong))
  const el = fields.get(name)
  el.hidden = el.previousElementSibling.hidden = value == null
  write(el, value)
}

function shortcut(action) {
  const key = keys[action]
  return key && (labels.keys[key] || key)
}

function actions(info) {
  const items = []
  function add(action, label = action, primary = false) {
    const key = shortcut(action)
    if (key && labels[label]) items.push([key, labels[label], primary])
  }
  if (info.buildingAction) add('building', info.buildingAction, !info.swingAction)
  if (info.swingAction) add('swing', info.swingAction, true)
  if (info.entity && info.kind !== 'gone') add('copy')
  if (!byId('clip').hidden) {
    if (info.hit && info.kind !== 'self' && !['player', 'npc'].includes(clipKind)) add('place', 'place', true)
    add('clear')
  }
  if (!info.buildingAction && !['protected', 'noAction'].includes(info.action)) {
    if (info.kind !== 'probableDoor' || ['remove', 'passage', 'closePassage'].includes(info.action)) {
      add('interact', info.action)
    }
  }
  if (info.tint != null) {
    const tints = [shortcut('tintDown'), shortcut('tintUp')].filter(Boolean)
    if (tints.length) items.push([tints.join(' / '), labels.tint])
    if (info.canResetTint) add('tintReset')
  }
  if (!byId('boards').hidden) add('scan')
  const signature = JSON.stringify(items)
  if (signature === previousActions) return
  previousActions = signature
  footer.replaceChildren()
  footer.hidden = !items.length
  for (const [key, label, primary = false] of items) {
    const item = document.createElement('span')
    const cap = document.createElement('kbd')
    item.classList.toggle('primary', primary)
    write(cap, key)
    item.append(cap, label)
    footer.append(item)
  }
}

function render(info) {
  sample = info
  write(byId('kind'), labels.kinds[info.kind] || labels.unknown)
  write(byId('distance'), Number.isFinite(info.distance) ? metres(info.distance) : labels.range + ' ' + range + ' m')
  const model = info.model || (info.key ? labels.unnamed : '')
  byId('model').hidden = !model
  write(byId('model'), model)
  byId('problem').hidden = !info.problem
  write(byId('problem'), info.problem)
  const cash = info.cash
  detail('player', info.player, true)
  detail('mechanism', info.mechanism, true)
  detail('cash', cash && (cash.amount != null ? money.format(cash.amount) : labels.cashStates[cash.status]), true)
  detail('looted', cash?.looted == null ? null : cash.looted ? labels.yes : labels.no)
  for (const key of ['doorId', 'key', 'hash', 'entity', 'networkId', 'parent', 'tint', 'origin', 'hit']) detail(key, info[key])
  details.hidden = !details.querySelector('dd:not([hidden])')
  actions(info)
}

function clipboard(data) {
  const el = byId('clip')
  el.replaceChildren()
  el.hidden = !data.clipboard
  clipKind = data.clipKind
  if (data.clipboard) row(el, labels.clipboard, data.clipboard + (data.clipTint == null ? '' : ' · ' + labels.tint + ' ' + data.clipTint))
}

function boards(rows) {
  const el = byId('boards')
  el.replaceChildren()
  el.hidden = !rows?.length
  for (const item of rows || []) row(el, (item.present ? labels.verified : labels.catalog) + ' ' + metres(item.distance), item.name)
}

window.addEventListener('message', ({data}) => {
  if (data?.type === 'target:hide') {
    document.body.hidden = true
    labels = null
    clearTimeout(feedbackTimer)
  } else if (data?.type === 'target:show') {
    labels = data.labels
    keys = data.keys
    range = data.range
    write(byId('title'), labels.title)
    write(byId('toggle'), shortcut('toggle') || '/' + data.command)
    fields.clear()
    details.replaceChildren()
    feedback.hidden = true
    trail.style.display = 'none'
    clipboard(data)
    boards(false)
    render({kind: 'pending'})
    document.body.hidden = false
  } else if (!labels) {
    return
  } else if (data?.type === 'target:frame') {
    const visible = Number.isFinite(data.x) && Number.isFinite(data.y)
    if (visible) {
      beam.setAttribute('x1', data.x / 100 + '%')
      beam.setAttribute('y1', data.y / 100 + '%')
    }
    trail.style.display = visible ? '' : 'none'
    if (data.info) render(data.info)
  } else if (data?.type === 'target:scan') {
    boards(data.rows)
    actions(sample)
  } else if (data?.type === 'target:checking' || data?.type === 'target:edit') {
    clearTimeout(feedbackTimer)
    if (data.type === 'target:edit') {
      clipboard(data)
      actions(sample)
      feedbackTimer = setTimeout(() => { feedback.hidden = true }, 2700)
    }
    write(feedback, data.message)
    feedback.hidden = false
  }
})

const resource = window.GetParentResourceName?.()
if (resource) {
  fetch('https://' + resource + '/targetReady', {
    method: 'POST', headers: {'Content-Type': 'application/json'}, body: '{}'
  }).catch(() => {})
}
