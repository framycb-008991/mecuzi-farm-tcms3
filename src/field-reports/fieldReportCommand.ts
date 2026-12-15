export const reportTypes = {
  harvest: 'Colheita',
  inspection: 'Inspeção Fitossanitária',
  planting: 'Plantio / Tratos',
  issue: 'Anomalia / Praga',
} as const

export type ReportType = keyof typeof reportTypes

type ReportData = {
  harvest: { qtyKg: number; qualityGrade?: string; nutsPerKg?: number; moisturePct?: number }
  inspection: { healthStatus: string; pestObserved: string; areaInspectedHa?: number }
  planting: { cropPlanted: string; areaM2: number; seedsUsedKg?: number }
  issue: { issueType: string; severity: string; detectedAt: string }
}

export type FieldReportCommand = {
  [Type in ReportType]: {
    clientCommandId: string
    capturedAt: string
    schemaVersion: 1
    type: Type
    fieldId: string
    attachmentIds: string[]
    data: ReportData[Type] & { activityDate: string; notes: string }
  }
}[ReportType]

export function createFieldReportCommand(type: ReportType, fieldId: string, form: FormData): FieldReportCommand {
  const value = (name: string) => String(form.get(name) ?? '')
  const number = (name: string) => Number(value(name))
  const optionalNumber = (name: string) => value(name) === '' ? undefined : number(name)
  const common = {
    clientCommandId: crypto.randomUUID(),
    capturedAt: new Date().toISOString(),
    schemaVersion: 1 as const,
    fieldId,
    attachmentIds: [],
  }
  const data = { activityDate: value('activityDate'), notes: value('notes') }
  switch (type) {
    case 'harvest':
      return { ...common, type, data: { ...data, qtyKg: number('qtyKg'), qualityGrade: value('qualityGrade') || undefined,
        nutsPerKg: optionalNumber('nutsPerKg'), moisturePct: optionalNumber('moisturePct') } }
    case 'inspection':
      return { ...common, type, data: { ...data, healthStatus: value('healthStatus'), pestObserved: value('pestObserved'),
        areaInspectedHa: optionalNumber('areaInspectedHa') } }
    case 'planting':
      return { ...common, type, data: { ...data, cropPlanted: value('cropPlanted'), areaM2: number('areaM2'),
        seedsUsedKg: optionalNumber('seedsUsedKg') } }
    case 'issue':
      return { ...common, type, data: { ...data, issueType: value('issueType'), severity: value('severity'),
        detectedAt: new Date(`${value('detectedAt')}:00+02:00`).toISOString() } }
  }
}
