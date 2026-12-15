import { useEffect, useState } from 'react'

const portal = import.meta.env.VITE_TCMS_PORTAL_URL
const origin = portal ? new URL(portal).origin : ''

export default function PortalFarm() {
  const [status, setStatus] = useState('Open Farm from the TCMS Portal.')
  const [available, setAvailable] = useState(false)
  const [points, setPoints] = useState<{ code: string; name: string }[]>([])

  function request(operation: string) {
    if (!origin || !window.opener) return
    window.dispatchEvent(new CustomEvent('tcms3-request', { detail: operation }))
  }

  useEffect(() => {
    if (!origin || !window.opener) return
    const opener = window.opener
    let pending = ''
    let operation = ''
    let timer: number | undefined
    let ended = false
    function send(next: string) {
      if (ended || pending) return
      window.clearTimeout(timer)
      pending = crypto.randomUUID()
      operation = next
      opener.postMessage({ type: 'tcms.module.request', version: 1, module: 'TCMS3', id: pending, operation }, origin)
      timer = window.setTimeout(() => {
        pending = ''
        setAvailable(false)
        setPoints([])
        setStatus('The Portal is unavailable. Open Farm again from the Portal.')
      }, 10000)
    }
    function receive(event: MessageEvent) {
      const data = event.data
      if (event.origin !== origin || event.source !== opener || data?.version !== 1 || data?.module !== 'TCMS3') return
      if (data.type === 'tcms.module.closed') {
        ended = true
        pending = ''
        window.clearTimeout(timer)
        setAvailable(false)
        setPoints([])
        setStatus('Your Portal session ended. Open Farm again from the Portal.')
        return
      }
      if (data.type !== 'tcms.module.response' || !pending || data.id !== pending) return
      pending = ''
      window.clearTimeout(timer)
      if (data.ok !== true) {
        setAvailable(false)
        setPoints([])
        setStatus(data.error === 'SERVICE_UNAVAILABLE' ? 'Farm access is temporarily unavailable.' : 'Farm access is unavailable for this session.')
      } else if (operation === 'points.read') {
        setPoints(Array.isArray(data.result) ? data.result : [])
      } else {
        const approved = data.result?.state === 'approved'
        if (!approved || !data.result?.permissions?.includes('farm.points.read')) setPoints([])
        setAvailable(approved && data.result?.permissions?.includes('farm.points.read') === true)
        setStatus(approved ? 'Farm access approved.' : `Farm access: ${data.result?.state || 'none'}.`)
      }
    }
    function onRequest(event: Event) { send((event as CustomEvent<string>).detail) }
    window.addEventListener('message', receive)
    window.addEventListener('tcms3-request', onRequest)
    const initial = window.setTimeout(() => send('access.status'), 0)
    const refresh = window.setInterval(() => {
      if (ended) return
      if (opener.closed) {
        ended = true
        pending = ''
        window.clearTimeout(timer)
        setAvailable(false)
        setPoints([])
        setStatus('Your Portal session ended. Open Farm again from the Portal.')
      } else send('access.status')
    }, 30000)
    return () => {
      window.clearTimeout(initial)
      window.clearInterval(refresh)
      window.clearTimeout(timer)
      window.removeEventListener('message', receive)
      window.removeEventListener('tcms3-request', onRequest)
    }
  }, [])

  return <main>
    <h1>Mecuzi Digital Farm</h1>
    <p role="status">{status}</p>
    {origin && window.opener && <>
      <button onClick={() => request('access.request')}>Request Farm access</button>{' '}
      {available && <button onClick={() => request('points.read')}>View production points</button>}
    </>}
    {points.length > 0 && <ul>{points.map(point => <li key={point.code}>{point.name}</li>)}</ul>}
    {portal && <p><a href={portal}>Back to Portal</a></p>}
  </main>
}
