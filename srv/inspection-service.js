const cds = require('@sap/cds')

const OPEN = 'O', IN_PROCESS = 'I', ACCEPTED = 'A', REJECTED = 'R'
const MAJOR = 2 // severity codes: 1 critical, 2 major, 3 minor

module.exports = class InspectionService extends cds.ApplicationService {
  init() {
    const { Inspections, Findings } = this.entities

    /** Reads the current status, or stops the request if the inspection is gone. */
    const statusOf = async (req) => {
      const { ID } = req.params[0]
      const found = await SELECT.one.from(Inspections, ID).columns('status_code')
      return found ? found.status_code : req.reject(404, 'INSPECTION_NOT_FOUND')
    }

    // Changes the status only if it is still the expected one, so two users
    // who decide at the same moment cannot overwrite each other.
    const moveStatus = async (req, from, data) => {
      const { ID } = req.params[0]
      const changed = await UPDATE(Inspections).set(data).where({ ID, status_code: from })
      if (!changed) return req.reject(409, 'STATUS_CHANGED')
      return SELECT.one.from(Inspections, ID)
    }

    const rejectIfDecided = async (req) => {
      const status = await statusOf(req)
      if (status === ACCEPTED || status === REJECTED) req.reject(409, 'ALREADY_DECIDED')
    }

    const checkFindings = (req) => {
      req.data.findings?.forEach((finding, i) => {
        if (finding.resolved && !finding.correctiveAction?.trim()) {
          req.error(400, 'ACTION_REQUIRED', `findings[${i}].correctiveAction`)
        }
      })
    }

    this.before('CREATE', Inspections, async (req) => {
      checkFindings(req)
      const { last } = await SELECT.one.from(Inspections).columns('max(number) as last')
      const next = Number(last?.slice(4) ?? 0) + 1
      req.data.number = `INS-${String(next).padStart(5, '0')}`
      req.data.status_code = OPEN
    })

    this.before('EDIT', Inspections, rejectIfDecided)

    this.before('UPDATE', Inspections, async (req) => {
      await rejectIfDecided(req)
      checkFindings(req)
      // A draft can hold an old status, so never write these fields from it
      for (const field of ['number', 'status_code', 'decidedAt', 'rejectionReason']) delete req.data[field]
    })

    this.before('DELETE', Inspections, async (req) => {
      if (await statusOf(req) !== OPEN) req.reject(409, 'DELETE_ONLY_OPEN')
    })

    this.on('start', Inspections, async (req) => {
      if (await statusOf(req) !== OPEN) return req.reject(409, 'START_ONLY_OPEN')
      return moveStatus(req, OPEN, { status_code: IN_PROCESS })
    })

    this.on('accept', Inspections, async (req) => {
      if (await statusOf(req) !== IN_PROCESS) return req.reject(409, 'DECIDE_ONLY_IN_PROCESS')
      const { ID } = req.params[0]
      const { count } = await SELECT.one.from(Findings).columns('count(*) as count')
        .where`inspection_ID = ${ID} and severity_code <= ${MAJOR} and (resolved = false or resolved is null)`
      if (count > 0) return req.reject(409, 'UNRESOLVED_FINDINGS', [count])
      return moveStatus(req, IN_PROCESS, { status_code: ACCEPTED, decidedAt: new Date().toISOString() })
    })

    this.on('reject', Inspections, async (req) => {
      const reason = req.data.reason?.trim()
      if (!reason) return req.reject(400, 'REASON_REQUIRED', 'reason')
      if (await statusOf(req) !== IN_PROCESS) return req.reject(409, 'DECIDE_ONLY_IN_PROCESS')
      return moveStatus(req, IN_PROCESS, {
        status_code: REJECTED, decidedAt: new Date().toISOString(), rejectionReason: reason
      })
    })

    return super.init()
  }
}
