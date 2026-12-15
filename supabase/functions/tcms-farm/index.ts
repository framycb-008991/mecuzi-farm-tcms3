const operations = new Set(['access.status', 'access.request', 'access.review', 'access.decide', 'points.read'])
const fieldOperations = new Set(['fields.read', 'field_reports.create', 'field_reports.list_own', 'field_reports.review_queue', 'field_reports.review'])
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
const centralDenials = new Set(['PASSWORD_CHANGE_REQUIRED', 'ACCOUNT_DISABLED', 'GLOBAL_LOCKED'])
const localDenials = new Set(['ACCESS_PENDING', 'ACCESS_DENIED', 'GLOBAL_LOCKED'])

Deno.serve(async (request) => {
  const id = crypto.randomUUID()
  const allowedOrigin = Deno.env.get('TCMS_PORTAL_ORIGIN')
  const origin = request.headers.get('origin')
  const headers = new Headers({ 'Cache-Control': 'no-store', Vary: 'Origin', 'X-Correlation-ID': id })
  if (origin && origin === allowedOrigin) headers.set('Access-Control-Allow-Origin', origin)
  const reply = (body: object, status = 200) => Response.json({ ...body, correlationId: id }, { status, headers })
  const fail = (error: string, status: number) => reply({ error }, status)
  if (origin && origin !== allowedOrigin) return fail('ACCESS_DENIED', 403)
  if (request.method === 'OPTIONS') {
    headers.set('Access-Control-Allow-Headers', 'authorization, content-type, apikey, x-client-info')
    headers.set('Access-Control-Allow-Methods', 'GET, POST, OPTIONS')
    return new Response(null, { status: 204, headers })
  }

  const contextUrl = Deno.env.get('TCMS_PORTAL_CONTEXT_URL')
  const expectedIssuer = Deno.env.get('TCMS_PORTAL_ISSUER')
  const farmUrl = Deno.env.get('SUPABASE_URL')
  const farmKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  const configured = Boolean(allowedOrigin && contextUrl?.startsWith('https://') && expectedIssuer && farmUrl && farmKey)
  if (request.method === 'GET') return reply({ module: 'TCMS3', version: 1, configured }, configured ? 200 : 503)
  if (request.method !== 'POST') return fail('VALIDATION_ERROR', 405)
  if (!configured) return fail('SERVICE_UNAVAILABLE', 503)
  const authorization = request.headers.get('authorization')
  if (!authorization || !/^Bearer \S+$/i.test(authorization)) return fail('UNAUTHENTICATED', 401)
  const body = await request.json().catch(() => null)
  const fieldOperation = fieldOperations.has(body?.operation)
  if (!fieldOperation && !operations.has(body?.operation)) return fail('VALIDATION_ERROR', 400)
  if (fieldOperation && Deno.env.get('TCMS_FIELD_REPORTS_ENABLED') !== 'true') return fail('SERVICE_UNAVAILABLE', 503)

  try {
    // The Portal endpoint must validate the token and look up current account state on every request.
    const response = await fetch(contextUrl!, {
      method: 'POST', headers: { authorization, 'X-Correlation-ID': id }, signal: AbortSignal.timeout(5000), redirect: 'error',
    })
    if (response.status === 401) return fail('UNAUTHENTICATED', 401)
    if (response.status === 403) {
      const { error } = await response.json()
      if (centralDenials.has(error)) return fail(error, 403)
    }
    if (!response.ok) return fail('SERVICE_UNAVAILABLE', 503)
    const actor = await response.json()
    if (actor.issuer !== expectedIssuer || typeof actor.userId !== 'string' || !uuid.test(actor.userId)) {
      return fail('UNAUTHENTICATED', 401)
    }
    if (actor.active === false) return fail('ACCOUNT_DISABLED', 403)
    if (actor.passwordChangeRequired === true) return fail('PASSWORD_CHANGE_REQUIRED', 403)
    if (actor.active !== true || actor.passwordChangeRequired !== false || typeof actor.globalLocked !== 'boolean') {
      return fail('SERVICE_UNAVAILABLE', 503)
    }

    const dispatch = fieldOperation ? 'tcms3_production' : 'tcms3_dispatch'
    const result = await fetch(`${farmUrl}/rest/v1/rpc/${dispatch}`, {
      method: 'POST',
      headers: { apikey: farmKey!, authorization: `Bearer ${farmKey}`, 'Content-Type': 'application/json' },
      signal: AbortSignal.timeout(5000),
      body: JSON.stringify({
        p_issuer: actor.issuer, p_actor: actor.userId, p_global_locked: actor.globalLocked,
        p_operation: body.operation, p_payload: body.payload ?? {}, p_correlation: id,
      }),
    })
    if (!result.ok) return fail('SERVICE_UNAVAILABLE', 503)
    const data = await result.json()
    if (localDenials.has(data?.error)) return fail(data.error, 403)
    if (data?.error === 'CONFLICT') return fail(data.error, 409)
    if (data?.error === 'VALIDATION_ERROR') return fail(data.error, 400)
    return reply({ result: data })
  } catch {
    return fail('SERVICE_UNAVAILABLE', 503)
  }
})
