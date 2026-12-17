export function formatCurrency(amount, currency = 'RWF') {
  const value = Number(amount ?? 0)
  return new Intl.NumberFormat('en-RW', {
    style: 'currency',
    currency,
    maximumFractionDigits: currency === 'RWF' ? 0 : 2,
  }).format(Number.isFinite(value) ? value : 0)
}

export function formatDateTime(value) {
  if (!value) return '—'
  const date = new Date(value)
  if (Number.isNaN(date.getTime())) return '—'
  return new Intl.DateTimeFormat('en-GB', {
    dateStyle: 'medium',
    timeStyle: 'short',
  }).format(date)
}

export function slugify(text) {
  return String(text || '')
    .toLowerCase()
    .trim()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
}

export function formatError(err) {
  if (!err) return 'An unexpected error occurred.'
  const msg = err.message || String(err)
  if (msg.includes('Could not find the table') || msg.includes('does not exist')) {
    return `${msg} — Make sure the Supabase migration has been pushed/applied to your database.`
  }
  return msg
}

