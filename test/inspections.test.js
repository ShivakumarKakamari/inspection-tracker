const { describe, it, beforeEach } = require('node:test')
const assert = require('node:assert/strict')
const cds = require('@sap/cds')

const test = cds.test(__dirname + '/..')
test.axios.defaults.validateStatus = () => true
const { GET, POST, PATCH, DELETE } = test

const BASE = '/odata/v4/inspection'
const active = (n) => `${BASE}/Inspections(ID=10000000-0000-4000-8000-${String(n).padStart(12, '0')},IsActiveEntity=true)`
const draftOf = (ID) => `${BASE}/Inspections(ID=${ID},IsActiveEntity=false)`
const run = (url, action, data = {}) => POST(`${url}/InspectionService.${action}`, data)
const edit = (n) => run(active(n), 'draftEdit', { PreserveChanges: false })

// Sample data: 1 accepted, 2 rejected, 4 in process with an unresolved major
// finding, 5 in process with everything resolved, 6 to 8 open.
const valid = {
  title: 'Test inspection', material_ID: 'MAT-1001', batch: 'B-1', quantity: 10, plannedDate: '2027-01-10'
}

describe('Inspection Tracker', () => {
  beforeEach(() => test.data.reset())

  describe('status flow', () => {
    it('starts an open inspection', async () => {
      const { status, data } = await run(active(6), 'start')
      assert.equal(status, 200)
      assert.equal(data.status_code, 'I')
    })

    it('does not start an inspection twice', async () => {
      await run(active(6), 'start')
      assert.equal((await run(active(6), 'start')).status, 409)
    })

    it('does not accept an inspection that was not started', async () => {
      assert.equal((await run(active(6), 'accept')).status, 409)
    })

    it('accepts when all major findings are resolved', async () => {
      const { status, data } = await run(active(5), 'accept')
      assert.equal(status, 200)
      assert.equal(data.status_code, 'A')
      assert.ok(data.decidedAt)
    })

    it('does not accept with an unresolved major finding', async () => {
      const { status, data } = await run(active(4), 'accept')
      assert.equal(status, 409)
      assert.match(data.error.message, /1 still open/)
    })

    it('rejects with a reason', async () => {
      const { status, data } = await run(active(4), 'reject', { reason: 'Carton too weak' })
      assert.equal(status, 200)
      assert.equal(data.status_code, 'R')
      assert.equal(data.rejectionReason, 'Carton too weak')
    })

    it('does not reject without a real reason', async () => {
      for (const body of [{}, { reason: '' }, { reason: '   ' }]) {
        assert.equal((await run(active(4), 'reject', body)).status, 400)
      }
      assert.equal((await GET(active(4))).data.status_code, 'I')
    })

    it('returns 404 for an unknown inspection', async () => {
      assert.equal((await run(active(999), 'start')).status, 404)
    })
  })

  describe('create and edit', () => {
    it('creates an open inspection with the next number', async () => {
      const draft = await POST(`${BASE}/Inspections`, { ...valid, number: 'HACK', status_code: 'A' })
      assert.equal(draft.status, 201)
      const { status, data } = await run(draftOf(draft.data.ID), 'draftActivate')
      assert.equal(status, 201)
      assert.equal(data.number, 'INS-00009')
      assert.equal(data.status_code, 'O')
    })

    it('does not save without the required fields', async () => {
      const draft = await POST(`${BASE}/Inspections`, { title: 'Only a title' })
      assert.equal((await run(draftOf(draft.data.ID), 'draftActivate')).status, 400)
    })

    it('does not save a quantity of zero', async () => {
      const draft = await POST(`${BASE}/Inspections`, { ...valid, quantity: 0 })
      assert.equal((await run(draftOf(draft.data.ID), 'draftActivate')).status, 400)
    })

    it('does not save an unknown material', async () => {
      const draft = await POST(`${BASE}/Inspections`, { ...valid, material_ID: 'NOPE' })
      assert.equal((await run(draftOf(draft.data.ID), 'draftActivate')).status, 400)
    })

    it('does not edit a decided inspection', async () => {
      assert.equal((await edit(1)).status, 409)
      assert.equal((await edit(2)).status, 409)
    })

    it('does not save an old draft after the decision', async () => {
      const { data } = await edit(5)
      await run(active(5), 'accept')
      assert.equal((await run(draftOf(data.ID), 'draftActivate')).status, 409)
      assert.equal((await GET(active(5))).data.status_code, 'A')
    })

    it('keeps the new status when an older draft is saved', async () => {
      const { data } = await edit(6)
      await PATCH(draftOf(data.ID), { title: 'New title' })
      await run(active(6), 'start')
      assert.equal((await run(draftOf(data.ID), 'draftActivate')).status, 200)
      const saved = (await GET(active(6))).data
      assert.equal(saved.status_code, 'I')
      assert.equal(saved.title, 'New title')
    })

    it('deletes only open inspections', async () => {
      assert.equal((await DELETE(active(6))).status, 204)
      assert.equal((await DELETE(active(4))).status, 409)
      assert.equal((await DELETE(active(1))).status, 409)
    })
  })

  describe('findings', () => {
    it('needs a corrective action before a finding is resolved', async () => {
      const { data } = await edit(6)
      const finding = await POST(`${draftOf(data.ID)}/findings`, { description: 'Too thick', severity_code: 1, resolved: true })
      assert.equal(finding.status, 201)
      assert.equal((await run(draftOf(data.ID), 'draftActivate')).status, 400)

      await PATCH(`${BASE}/Findings(ID=${finding.data.ID},IsActiveEntity=false)`, { correctiveAction: 'Thinned the batch' })
      assert.equal((await run(draftOf(data.ID), 'draftActivate')).status, 200)
    })

    it('cannot be changed without going through the inspection', async () => {
      const finding = `${BASE}/Findings(ID=20000000-0000-4000-8000-000000000003,IsActiveEntity=true)`
      const { status } = await PATCH(finding, { resolved: true })
      assert.ok(status >= 400, `expected an error, got ${status}`)
      assert.equal((await GET(finding)).data.resolved, false)
    })
  })
})
