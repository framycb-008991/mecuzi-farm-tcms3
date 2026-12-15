const headers = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, apikey, content-type, x-client-info',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Cache-Control': 'no-store',
}

Deno.serve(async (request) => {
  if (Deno.env.get('FARM_ENABLE_LEGACY_LOGIN') !== 'true') {
    return new Response(null, { status: 404 })
  }
  if (request.method === 'OPTIONS') return new Response(null, { status: 204, headers })
  const respond = (body: unknown, status: number) => Response.json(body, { status, headers })
  if (request.method !== 'POST') return respond({ error: 'Method not allowed' }, 405)

  const credentials = await request.json().catch(() => null)
  const employeeNumber = typeof credentials?.employeeNumber === 'string'
    ? credentials.employeeNumber.trim().toLowerCase()
    : ''
  const password = credentials?.password
  const invalid = { error: 'Invalid employee number or password' }

  if (!/^[a-z0-9][a-z0-9-]{0,31}$/.test(employeeNumber)
    || typeof password !== 'string' || !password || password.length > 128) {
    return respond(invalid, 401)
  }

  const url = Deno.env.get('SUPABASE_URL')
  const key = Deno.env.get('SUPABASE_ANON_KEY')
  if (!url || !key) return respond({ error: 'Sign-in unavailable' }, 503)

  try {
    const result = await fetch(`${url}/auth/v1/token?grant_type=password`, {
      method: 'POST',
      headers: { apikey: key, 'Content-Type': 'application/json' },
      body: JSON.stringify({ email: `${employeeNumber}@staff.mecuzi.invalid`, password }),
    })
    if (result.status === 429) return respond({ error: 'Try again later' }, 429)
    if (!result.ok) return respond(invalid, 401)
    const { access_token, refresh_token } = await result.json()
    return respond({ access_token, refresh_token }, 200)
  } catch {
    return respond({ error: 'Sign-in unavailable' }, 503)
  }
})
