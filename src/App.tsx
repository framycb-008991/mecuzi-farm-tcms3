import { createClient, type Session } from '@supabase/supabase-js'
import { useEffect, useState, type FormEvent } from 'react'
import PortalFarm from './PortalFarm'

const url = import.meta.env.VITE_SUPABASE_URL
const key = import.meta.env.VITE_SUPABASE_PUBLISHABLE_KEY
const standalone = import.meta.env.VITE_FARM_MODE === 'standalone'
const farm = standalone && url && key ? createClient(url, key, {
  auth: { storageKey: 'mecuzi-farm-session', detectSessionInUrl: false },
}) : null

export default function App() {
  return standalone ? <StandaloneFarm /> : <PortalFarm />
}

function StandaloneFarm() {
  const [session, setSession] = useState<Session | null>(null)
  const [working, setWorking] = useState(false)
  const [message, setMessage] = useState('')

  useEffect(() => {
    const listener = farm?.auth.onAuthStateChange((_event, next) => setSession(next))
    return () => listener?.data.subscription.unsubscribe()
  }, [])

  async function signIn(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (!farm || working) return
    const form = new FormData(event.currentTarget)
    setWorking(true)
    setMessage('')
    try {
      const { data, error } = await farm.functions.invoke('employee-sign-in', {
        body: { employeeNumber: form.get('employeeNumber'), password: form.get('password') },
      })
      if (error || !data?.access_token || !data?.refresh_token) throw new Error()
      const result = await farm.auth.setSession(data)
      if (result.error) throw result.error
    } catch {
      setMessage('Sign-in failed. Check your employee number and password and try again.')
    } finally {
      setWorking(false)
    }
  }

  async function signOut() {
    const result = await farm?.auth.signOut({ scope: 'local' })
    setMessage(result?.error ? 'Sign-out failed. Please try again.' : '')
  }

  return (
    <main>
      <h1>Mecuzi Digital Farm</h1>
      {!farm ? <p>Farm sign-in is awaiting its Supabase configuration.</p> : session ? (
        <>
          <p>You are signed in to Mecuzi Farm.</p>
          <button onClick={signOut}>Sign out</button>
        </>
      ) : (
        <form onSubmit={signIn}>
          <label>Employee number<input name="employeeNumber" autoComplete="username" maxLength={32} required /></label>
          <label>Password<input name="password" type="password" autoComplete="current-password" maxLength={128} required /></label>
          <button disabled={working}>{working ? 'Signing in…' : 'Sign in'}</button>
        </form>
      )}
      {message && <p role="alert">{message}</p>}
    </main>
  )
}
