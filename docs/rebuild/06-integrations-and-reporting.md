# Integrations and reporting

## Ingestion and alerts

- Biometric time clock at Point B. Support the vendor’s CSV or DAT export first through a versioned mapping. Preview validation, reject unknown staff, deduplicate events with source keys and record corrections. Keep any raw import file private. Add direct sync after hardware details are confirmed.
- Weather and wildfire. Follow [weather integration](references/WEATHER_INTEGRATION_SPEC.md) for scheduling, alert levels, geography, providers and manual reports. Ingest weather from Open-Meteo and active fire detections from NASA FIRMS. Store provider timestamps, freshness and stable source IDs. Calculate fire danger with the specified inputs. Capture field smoke/fire observations, scope alerts by role and geography, and audit acknowledgment. Display stale or unavailable sources and keep human reporting available.
- Use server-only provider secrets, retry with bounded backoff, record job outcomes and do not send duplicate external notifications. Separate admin failure alerts from operational alerts.
- Run recurring ingestion and summary triggers through a hosted scheduler. Store job IDs, scheduled times, attempts and outcomes. Keep jobs idempotent and protect job invocation. Move long export workloads to a worker with a restricted credential.

## Institutional reports

Generate signed-off snapshots from authorized records. Include time period, source version, locale, approver where applicable and audit reference. Notify recipients through approved channels. Keep generated files in scoped private Storage and record export access. Support daily production aggregates plus administrative weekly, monthly, quarterly and semiannual consolidation.

| Due in Mozambique time | Outputs |
|---|---|
| Friday 17:00 | Weekly operations summary in dashboards and PDF suitable for sharing. |
| Monday or Tuesday | Weekly inventory and asset check in the web audit view. |
| Day 5 | Monthly admin package as DOCX, XLSX and PPTX. Stock declaration as XLSX/PDF and health or incident log as PDF/DOCX through the designated channels. |
| Day 20 | Monthly budget request through Excel or approval portal. |
| Day 25 | Cash-for-Work plan in XLSX or PDF. |
| Day 28 | Council strategic report in Traditional Chinese as DOCX or PPTX. |

Verify exact recipients and template fields from [proposal §8](references/proposal.md). Test the three supported locales against approved sample outputs. Never include individual wellbeing details in general reporting. Implement reminder and report generation as separate jobs so a failed export does not lose the deadline notice.
