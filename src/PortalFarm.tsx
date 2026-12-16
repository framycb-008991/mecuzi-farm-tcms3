import { lazy, Suspense, useEffect, useState } from 'react'

const portal = import.meta.env.VITE_TCMS_PORTAL_URL
const origin = portal ? new URL(portal).origin : ''
const FieldReports = import.meta.env.VITE_FARM_FIELD_REPORTS === 'true' ? lazy(() => import('./field-reports/FieldReportPreview')) : null

type PortalRequest = { operation: string; payload?: Record<string, unknown> }

export default function PortalFarm() {
  const [status, setStatus] = useState('Open Farm from the TCMS Portal.')
  const [manager, setManager] = useState(false)
  const [available, setAvailable] = useState(false)
  const [showFieldReports, setShowFieldReports] = useState(false)
  const [points, setPoints] = useState<{ code: string; name: string }[]>([])

  const [pointsMessage, setPointsMessage] = useState('')

  function request(operation: string) {
    if (!origin || !window.opener) return
    window.dispatchEvent(new CustomEvent<PortalRequest>('tcms3-request', { detail: { operation } }))
  }

  useEffect(() => {
    if (!origin || !window.opener) return
    const opener = window.opener
    let pending = ''
    let operation = ''
    let timer: number | undefined
    let ended = false
    function send(next: PortalRequest) {
      if (ended) return
      if (pending) {
        if (next.operation === 'points.read') setPointsMessage('Another request is in progress. Please try again.')
        return
      }
      if (next.operation === 'points.read') {
        setPoints([])
        setPointsMessage('Loading production points…')
      }
      window.clearTimeout(timer)
      pending = crypto.randomUUID()
      operation = next.operation
      opener.postMessage({
        type: 'tcms.module.request', version: 1, module: 'TCMS3', id: pending, operation,
        ...(next.payload === undefined ? {} : { payload: next.payload }),
      }, origin)
      timer = window.setTimeout(() => {
        pending = ''
        setPointsMessage('')
        setAvailable(false)
        setPoints([])
        setStatus('The Portal is unavailable. Open Farm again from the Portal.')
      }, 10000)
    }
    function receive(event: MessageEvent) {
      const data = event.data
      if (event.origin !== origin || event.source !== opener || data?.version !== 1 || data?.module !== 'TCMS3') return
      if (data.type === 'tcms.module.closed') {
        setShowFieldReports(false)
        ended = true
        pending = ''
        window.clearTimeout(timer)
        setPointsMessage('')
        setAvailable(false)
        setPoints([])
        setStatus('Your Portal session ended. Open Farm again from the Portal.')
        return
      }
      if (data.type !== 'tcms.module.response' || !pending || data.id !== pending) return
      pending = ''
      window.clearTimeout(timer)
      if (data.ok !== true) {
        setPointsMessage('')
        setAvailable(false)
        setPoints([])
        setStatus(data.error === 'SERVICE_UNAVAILABLE' ? 'Farm access is temporarily unavailable.' : 'Farm access is unavailable for this session.')
      } else if (operation === 'points.read') {
        const rows = data.result
        if (!Array.isArray(rows) || !rows.every(row =>
          typeof row?.code === 'string' && typeof row.name === 'string' && row.name.trim()
        )) {
          setPointsMessage('Farm returned an unexpected response. Please contact the Farm manager.')
          return
        }
        setPoints(rows)
        setPointsMessage(rows.length ? 'Production points: ' + rows.length : 'No production points were returned. Please check with the Farm manager.')
      } else {
        const approved = data.result?.state === 'approved'
        setManager(approved && data.result?.permissions?.includes('farm.access.review') === true)
        if (!approved) setShowFieldReports(false)
        if (!approved || !data.result?.permissions?.includes('farm.points.read')) {
          setPoints([])
          setPointsMessage('')
        }
        setAvailable(approved && data.result?.permissions?.includes('farm.points.read') === true)
        setStatus(approved ? 'Farm access approved.' : `Farm access: ${data.result?.state || 'none'}.`)
      }
    }
    function onRequest(event: Event) { send((event as CustomEvent<PortalRequest>).detail) }
    window.addEventListener('message', receive)
    window.addEventListener('tcms3-request', onRequest)
    const initial = window.setTimeout(() => send({ operation: 'access.status' }), 0)
    const refresh = window.setInterval(() => {
      if (ended) return
      if (opener.closed) {
        setShowFieldReports(false)
        ended = true
        pending = ''
        window.clearTimeout(timer)
        setPointsMessage('')
        setAvailable(false)
        setPoints([])
        setStatus('Your Portal session ended. Open Farm again from the Portal.')
      } else send({ operation: 'access.status' })
    }, 30000)
    return () => {
      window.clearTimeout(initial)
      window.clearInterval(refresh)
      window.clearTimeout(timer)
      window.removeEventListener('message', receive)
      window.removeEventListener('tcms3-request', onRequest)
    }
  }, [])

  if (FieldReports && available && showFieldReports) {
    return <Suspense fallback={<p>A carregar…</p>}><FieldReports origin={origin} onBack={() => setShowFieldReports(false)} /></Suspense>
  }

  return <main>
    <h1>Mecuzi Digital Farm</h1>
    <p role="status">{status}</p>
    {origin && window.opener && <>
      {!available && <button onClick={() => request('access.request')}>Request Farm access</button>}{' '}
      {available && <button onClick={() => request('points.read')}>View production points</button>}
      {FieldReports && available && <button onClick={() => setShowFieldReports(true)}>Registos de Campo</button>}
    </>}
    {available && pointsMessage && <p role="status">{pointsMessage}</p>}
    {available && points.length > 0 && <ul>{points.map((point, index) => <li key={index}>{point.code} — {point.name}</li>)}</ul>}
    {available && manager && <p><a href={new URL('permissions.html#farm',portal).href} target="_blank" rel="noopener noreferrer">Manage Farm access</a></p>}
    {portal && !available && <p><a href={portal+'#farm'}>Continue to Farm with TCMS</a></p>}
    {portal && <p><a href={portal}>Back to Portal</a></p>}
  </main>
}
