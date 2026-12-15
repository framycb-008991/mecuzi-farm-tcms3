import { useEffect, useRef, useState, type FormEvent } from 'react'
import { createFieldReportCommand, reportTypes, type FieldReportCommand, type ReportType } from './fieldReportCommand'
import { fieldReportError, requestFieldReport, type FieldPlot, type FieldReport, type ReviewStatus } from './fieldReportGateway'
import './field-report-preview.css'

const types = Object.keys(reportTypes) as ReportType[]
const tabs = ['Meus Talhões', 'Novo Registo de Campo', 'Estado de Sincronização', 'Fila de Revisão'] as const
const reviewStates: Record<ReviewStatus, string> = { pending_review: 'Pendente de Revisão', approved: 'Aprovado', flagged: 'Sinalizado' }
const crops = {
  caju_dwarf: 'Caju anão', caju_cowpea: 'Caju e feijão-nhemba', caju_clone: 'Caju clonal',
  vegetables: 'Hortícolas', caju_mixed: 'Caju misto', green_manure: 'Adubo verde',
  cowpea_maize: 'Feijão-nhemba e milho', cowpea_b: 'Feijão-nhemba B',
}
const health = { optimal: 'Ótimo', good: 'Bom', attention: 'Atenção', critical: 'Crítico' }
const issues = { pest: 'Praga', fungal_disease: 'Doença fúngica', irrigation_fault: 'Falha de irrigação', wildfire_damage: 'Danos de incêndio', water: 'Água', other: 'Outra' }
const severity = { low: 'Baixa', medium: 'Média', critical_urgent: 'Crítica / Urgente' }
const dateFormatter = new Intl.DateTimeFormat('en-CA', { timeZone: 'Africa/Maputo', year: 'numeric', month: '2-digit', day: '2-digit' })
const timeFormatter = new Intl.DateTimeFormat('en-GB', { timeZone: 'Africa/Maputo', hour: '2-digit', minute: '2-digit', hourCycle: 'h23' })
const captureFormatter = new Intl.DateTimeFormat('pt-MZ', { dateStyle: 'short', timeStyle: 'short', timeZone: 'Africa/Maputo' })

function maputoDate(date: Date) {
  const parts = dateFormatter.formatToParts(date)
  return ['year', 'month', 'day'].map(type => parts.find(part => part.type === type)?.value).join('-')
}

function reportDetail(command: FieldReport) {
  switch (command.type) {
    case 'harvest': return `${command.data.qtyKg} kg`
    case 'inspection': return health[command.data.healthStatus as keyof typeof health]
    case 'planting': {
      const data = command.data
      return `${crops[data.cropPlanted as keyof typeof crops]} · ${data.areaM2} m²`
    }
    case 'issue': {
      const data = command.data
      return `${issues[data.issueType as keyof typeof issues]} · ${severity[data.severity as keyof typeof severity]}`
    }
  }
}

export default function FieldReportPreview({ origin, onBack }: { origin: string; onBack: () => void }) {
  const [tab, setTab] = useState(0)
  const [type, setType] = useState<ReportType>(types[0])
  const [field, setField] = useState('')
  const [fields, setFields] = useState<FieldPlot[]>([])
  const [reports, setReports] = useState<FieldReport[]>([])
  const [reviewPlots, setReviewPlots] = useState<Pick<FieldReport, 'fieldId' | 'fieldCode' | 'productionPointId' | 'productionPointCode'>[]>([])
  const [flaggedId, setFlaggedId] = useState<string | null>(null)
  const [message, setMessage] = useState('')
  const [reviewState, setReviewState] = useState<ReviewStatus | 'all'>('pending_review')
  const [reviewField, setReviewField] = useState('')
  const [reviewType, setReviewType] = useState('')
  const [reviewPoint, setReviewPoint] = useState('')
  const [now, setNow] = useState(() => new Date())
  const [loading, setLoading] = useState(true)
  const [working, setWorking] = useState(false)
  const [error, setError] = useState('')
  const [refresh, setRefresh] = useState(0)
  const [page, setPage] = useState(1)
  const retryCommand = useRef<FieldReportCommand | null>(null)
  const today = maputoDate(now)
  const maputoNow = `${today}T${timeFormatter.format(now)}`
  const firstDate = maputoDate(new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000))
  const selected = fields.find(item => item.id === field)
  const reviewPoints = new Map(reviewPlots.map(plot => [plot.productionPointId, plot.productionPointCode]))

  useEffect(() => {
    const controller = new AbortController()
    async function load() {
      setLoading(true)
      setError('')
      try {
        if (tab < 2) {
          const assigned = await requestFieldReport(origin, 'fields.read', {}, controller.signal)
          setFields(assigned)
          setField(current => assigned.some(plot => plot.id === current) ? current : assigned[0]?.id ?? '')
          return
        }
        const rows = tab === 2
          ? await requestFieldReport(origin, 'field_reports.list_own', { page }, controller.signal)
          : await requestFieldReport(origin, 'field_reports.review_queue', {
            page, status: reviewState, point: reviewPoint || undefined, field: reviewField || undefined, type: reviewType || undefined,
          }, controller.signal)
        setReports(rows)
        if (tab === 3) setReviewPlots(previous => {
          const plots = new Map(previous.map(plot => [plot.fieldId, plot]))
          for (const { fieldId, fieldCode, productionPointId, productionPointCode } of rows) {
            plots.set(fieldId, { fieldId, fieldCode, productionPointId, productionPointCode })
          }
          return [...plots.values()]
        })
      } catch (error) {
        if (controller.signal.aborted) return
        setFields([])
        setReports([])
        setReviewPlots([])
        setError(fieldReportError(error))
      } finally {
        if (!controller.signal.aborted) setLoading(false)
      }
    }
    void load()
    return () => controller.abort()
  }, [origin, tab, page, reviewPoint, reviewField, reviewState, reviewType, refresh])

  function openTab(index: number) {
    if (index === tab) return
    if (index === 1) setNow(new Date())
    retryCommand.current = null
    setFlaggedId(null)
    setReports([])
    setLoading(true)
    setPage(1)
    setTab(index)
  }

  function changePage(next: number) {
    setFlaggedId(null)
    setReports([])
    setLoading(true)
    setPage(next)
  }

  function resetFilter() {
    changePage(1)
    setRefresh(value => value + 1)
  }

  async function record(event: FormEvent<HTMLFormElement>) {
    event.preventDefault()
    if (working || !selected) return
    setWorking(true)
    setError('')
    try {
      const command = retryCommand.current ?? createFieldReportCommand(type, selected.id, new FormData(event.currentTarget))
      retryCommand.current = command
      const result = await requestFieldReport(origin, 'field_reports.create', command)
      setMessage(`${result.shortId} — Registo gravado`)
      openTab(2)
    } catch (error) {
      setError(fieldReportError(error))
    } finally {
      setWorking(false)
    }
  }

  async function review(id: string, decision: 'approved' | 'flagged', reason?: string) {
    const report = reports.find(item => item.id === id)
    if (working || !report) return
    setWorking(true)
    setError('')
    try {
      const result = await requestFieldReport(origin, 'field_reports.review', { id, expectedVersion: report.version, decision, reason })
      setMessage(`${report.shortId} — ${reviewStates[result.reviewStatus]}`)
      setFlaggedId(null)
      setRefresh(value => value + 1)
    } catch (error) {
      setError(fieldReportError(error))
    } finally {
      setWorking(false)
    }
  }

  return <div className="field-preview">
    <header className="field-top"><div><strong>Mecuzi Farm Management</strong><small>Fundação Tzu Chi Moçambique</small></div><button type="button" onClick={onBack}>Voltar à entrada TCMS3</button></header>
    <div className="field-layout">
      <nav aria-label="Interface ativa"><p>INTERFACE ATIVA</p>{tabs.map((label, index) =>
        <button key={label} type="button" disabled={working} aria-current={tab === index ? 'page' : undefined} onClick={() => openTab(index)}>{label}</button>)}
      </nav>
      <main className="field-content">
        <div className="field-hero"><h1>Registos de Campo</h1><p>Unidade Mecuzi</p></div>
        {loading && <p role="status">A carregar…</p>}
        {error && <p role="alert">{error} <button type="button" disabled={working || loading} onClick={() => setRefresh(value => value + 1)}>Atualizar</button></p>}
        {message && <p role="status">{message}</p>}
        {tab === 0 && <section className="field-card">
          <div className="field-card-header"><h2>Talhões Atribuídos ao Técnico</h2></div>
          {!loading && !error && fields.length === 0 && <p>Não tem talhões atribuídos. Contacte o Gestor de Produção.</p>}
          <div className="field-grid">{fields.map(item => <article className="field-card" key={item.id}>
            <div className="field-card-header"><h3>Talhão {item.code} · {item.name}</h3><span className="field-badge">{item.areaHa} ha</span></div>
            <p><strong>Cultura:</strong> {item.crop}</p><p><strong>Fonte de Água:</strong> {item.waterSource}</p>
            <button className="field-primary" onClick={() => { setField(item.id); openTab(1) }}>+ Lançar Registo de Campo</button>
          </article>)}</div>
        </section>}
        {tab === 1 && <section className="field-card">
          <div className="field-card-header"><h2>Novo Registo de Campo</h2></div>
          <form onSubmit={record} onChange={() => { retryCommand.current = null }}>
            <fieldset disabled={working}><legend>Tipo de Atividade / Registo</legend><div className="field-types">{types.map(item =>
              <button key={item} type="button" aria-pressed={item === type} onClick={() => { if (type !== item) retryCommand.current = null; setType(item) }}>{reportTypes[item]}</button>)}</div></fieldset>
            <fieldset disabled={working} aria-label="Dados do registo de campo">
            <div className="field-grid">
              <label>Talhão de Destino<select value={field} onChange={event => setField(event.target.value)}>{fields.map(item => <option key={item.id} value={item.id}>Talhão {item.code} ({item.name} - {item.areaHa} ha)</option>)}</select></label>
              <label>Data da atividade<input name="activityDate" type="date" min={firstDate} max={today} defaultValue={today} required /></label>
              {type === 'harvest' && <>
                <label>Quantidade (kg)<input name="qtyKg" type="number" step="0.5" min="0.5" max="100000" required /></label>
                <label>Classificação<select name="qualityGrade"><option value="">Selecionar</option><option value="grade_a">Grau A</option><option value="grade_b">Grau B</option><option value="grade_c">Grau C</option></select></label>
                <label>Castanhas por kg<input name="nutsPerKg" type="number" min="50" max="400" /></label>
                <label>Humidade (%)<input name="moisturePct" type="number" min="0" max="100" step="0.1" /></label>
              </>}
              {type === 'inspection' && <>
                <label>Estado fitossanitário<select name="healthStatus">{Object.entries(health).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></label>
                <label>Praga observada<select name="pestObserved"><option value="none">Nenhuma</option><option value="other">Outra (descrever nas observações)</option></select></label>
                <label>Área inspecionada (ha)<input name="areaInspectedHa" type="number" min="0.01" step="0.01" max={selected?.areaHa} /></label>
              </>}
              {type === 'planting' && <>
                <label>Cultura plantada<select name="cropPlanted" required><option value="">Selecionar</option>{Object.entries(crops).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></label>
                <label>Área plantada (m²)<input name="areaM2" type="number" min="1" max={(selected?.areaHa ?? 0) * 10000} required /></label>
                <label>Sementes utilizadas (kg)<input name="seedsUsedKg" type="number" min="0" step="0.01" /></label>
              </>}
              {type === 'issue' && <>
                <label>Tipo de anomalia<select name="issueType">{Object.entries(issues).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></label>
                <label>Gravidade<select name="severity">{Object.entries(severity).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></label>
                <label>Detetada em (hora de Maputo)<input name="detectedAt" type="datetime-local" defaultValue={maputoNow} max={maputoNow} required /></label>
              </>}
            </div>
            <label>Observações de Campo / Sanidade<textarea name="notes" rows={3} maxLength={2000} placeholder="Detalhes observados no lote..." /></label>
            </fieldset>
            <div className="field-camera"><strong>Fotografia de Evidência de Campo</strong><small>Captura de fotografia indisponível.</small></div>
            <button className="field-primary" type="submit" disabled={working || loading || !selected}>Gravar Registo</button>
          </form>
        </section>}
        {tab >= 2 && <section className="field-card">
          <div className="field-card-header"><h2>{tab === 2 ? 'Fila de Sincronização de Campo' : 'Fila de Revisão de Registos de Campo'}</h2><button type="button" disabled={working || loading} onClick={() => setRefresh(value => value + 1)}>Atualizar registos</button></div>
          {tab === 3 && <fieldset className="field-grid field-review-filters" aria-label="Filtros de revisão" disabled={working}>
            <label>Ponto<select value={reviewPoint} onChange={event => { setReviewPoint(event.target.value); setReviewField(''); resetFilter() }}><option value="">Todos</option>{Array.from(reviewPoints, ([id, code]) => <option key={id} value={id}>Ponto {code}</option>)}</select></label>
            <label>Talhão<select value={reviewField} onChange={event => { setReviewField(event.target.value); resetFilter() }}><option value="">Todos</option>{reviewPlots.filter(plot => !reviewPoint || plot.productionPointId === reviewPoint).map(item => <option key={item.fieldId} value={item.fieldId}>{item.fieldCode}</option>)}</select></label>
            <label>Tipo<select value={reviewType} onChange={event => { setReviewType(event.target.value); resetFilter() }}><option value="">Todos</option>{types.map(item => <option key={item} value={item}>{reportTypes[item]}</option>)}</select></label>
            <label>Estado<select value={reviewState} onChange={event => { setReviewState(event.target.value as ReviewStatus | 'all'); resetFilter() }}><option value="all">Todos</option>{Object.entries(reviewStates).map(([key, label]) => <option key={key} value={key}>{label}</option>)}</select></label>
          </fieldset>}
          {!loading && !error && reports.length === 0 && <p>Sem registos para os filtros selecionados.</p>}
          {!loading && reports.length > 0 && <div className="field-table"><table><thead><tr>
            <th>ID / Data</th>{tab === 3 && <th>Técnico</th>}<th>Talhão</th><th>Tipo / Medição</th><th>{tab === 2 ? 'Estado no Dispositivo' : 'Notas'}</th><th>Revisão</th>
          </tr></thead><tbody>{reports.map(report => <tr key={report.id}>
            <td>{report.shortId}<small>Atividade: {report.data.activityDate}</small><small>Registo: {captureFormatter.format(new Date(report.capturedAt))}</small></td>{tab === 3 && <td>{report.authorId.slice(0, 8)}</td>}<td>{report.fieldCode}</td><td>{reportTypes[report.type]}<br />{reportDetail(report)}</td><td>{tab === 2 ? 'Sincronizado' : report.data.notes}</td>
            <td>{tab === 3 && report.reviewStatus === 'pending_review' ? <div className="field-actions">
              <button className="field-approve" disabled={working} onClick={() => void review(report.id, 'approved')}>Aprovar</button><button className="field-flag" disabled={working} onClick={() => setFlaggedId(report.id)}>Sinalizar</button>
            </div> : <>{reviewStates[report.reviewStatus]}{report.reason && <small>{report.reason}</small>}</>}</td>
          </tr>)}</tbody></table></div>}
          {tab === 3 && flaggedId && <form onSubmit={event => {
            event.preventDefault()
            const input = event.currentTarget.elements.namedItem('reason') as HTMLTextAreaElement
            const reason = input.value.trim()
            if (reason) void review(flaggedId, 'flagged', reason)
            else { input.setCustomValidity('Indique o motivo da sinalização.'); input.reportValidity() }
          }} key={flaggedId}><label>Motivo da sinalização ({flaggedId.slice(0, 8)})<textarea name="reason" required maxLength={500} onInput={event => event.currentTarget.setCustomValidity('')} /></label>
            <div className="field-actions"><button type="submit" disabled={working || loading}>Sinalizar</button><button type="button" disabled={working} onClick={() => setFlaggedId(null)}>Cancelar</button></div>
          </form>}
          {(page > 1 || reports.length === 50) && <div className="field-actions">
            <button type="button" disabled={working || loading || page === 1} onClick={() => changePage(page - 1)}>Anterior</button>
            <button type="button" disabled={working || loading || reports.length < 50} onClick={() => changePage(page + 1)}>Seguinte</button>
          </div>}
        </section>}
      </main>
    </div>
  </div>
}
