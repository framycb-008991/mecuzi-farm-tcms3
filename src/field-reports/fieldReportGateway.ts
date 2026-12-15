import type { FieldReportCommand } from './fieldReportCommand'

export type FieldPlot = {
  id: string
  code: string
  name: string
  areaHa: number
  crop: string | null
  waterSource: string | null
  productionPointId: string
}

export type ReviewStatus = 'pending_review' | 'approved' | 'flagged'
export type FieldReport = { [Type in FieldReportCommand['type']]: Pick<Extract<FieldReportCommand, { type: Type }>, 'type' | 'data'> }[FieldReportCommand['type']] & {
  id: string
  shortId: string
  fieldId: string
  fieldCode: string
  productionPointId: string
  productionPointCode: string
  authorId: string
  capturedAt: string
  reviewStatus: ReviewStatus
  version: number
  reason: string | null
}

type Operations = {
  'fields.read': [Record<string, never>, FieldPlot[]]
  'field_reports.create': [FieldReportCommand, { shortId: string; duplicate: boolean }]
  'field_reports.list_own': [{ page: number }, FieldReport[]]
  'field_reports.review_queue': [{ page: number; point?: string; field?: string; type?: string; status: ReviewStatus | 'all' }, FieldReport[]]
  'field_reports.review': [{ id: string; expectedVersion: number; decision: Exclude<ReviewStatus, 'pending_review'>; reason?: string }, { reviewStatus: ReviewStatus }]
}

export function requestFieldReport<Operation extends keyof Operations>(
  origin: string, operation: Operation, payload: Operations[Operation][0], signal?: AbortSignal,
): Promise<Operations[Operation][1]> {
  return new Promise((resolve, reject) => {
    const opener = window.opener as Window | null
    if (!origin || !opener || opener.closed || signal?.aborted) {
      reject(new Error('SESSION_CLOSED'))
      return
    }
    const id = crypto.randomUUID()
    const timer = window.setTimeout(() => finish(new Error('SERVICE_UNAVAILABLE')), 10000)
    const abort = () => finish(new Error('SESSION_CLOSED'))

    function finish(error?: Error, result?: Operations[Operation][1]) {
      window.clearTimeout(timer)
      window.removeEventListener('message', receive)
      signal?.removeEventListener('abort', abort)
      if (error) reject(error)
      else resolve(result!)
    }

    function receive(event: MessageEvent) {
      const data = event.data
      if (event.source !== opener || event.origin !== origin || data?.version !== 1 || data?.module !== 'TCMS3') return
      if (data.type === 'tcms.module.closed') finish(new Error('SESSION_CLOSED'))
      if (data.type !== 'tcms.module.response' || data.id !== id) return
      if (data.ok === true) finish(undefined, data.result)
      else finish(new Error(typeof data.error === 'string' ? data.error : 'SERVICE_UNAVAILABLE'))
    }

    window.addEventListener('message', receive)
    signal?.addEventListener('abort', abort, { once: true })
    opener.postMessage({ type: 'tcms.module.request', version: 1, module: 'TCMS3', id, operation, payload }, origin)
  })
}

export function fieldReportError(error: unknown) {
  switch (error instanceof Error ? error.message : '') {
    case 'ACCESS_DENIED': return 'Sem permissão para esta operação. Contacte o administrador.'
    case 'CONFLICT': return 'O registo já foi alterado. Atualize a lista e tente novamente.'
    case 'VALIDATION_ERROR': return 'Verifique os dados do registo e tente novamente.'
    case 'SESSION_CLOSED': return 'A sessão terminou. Abra o Farm a partir do Portal.'
    default: return 'Serviço indisponível. Tente novamente.'
  }
}
