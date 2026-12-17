import { AlertTriangle, CheckCircle2, Clock, PauseCircle, Truck, XCircle } from 'lucide-react'

const STATUS_MAP = {
  approved: { tone: 'success', Icon: CheckCircle2, label: 'Approved' },
  successful: { tone: 'success', Icon: CheckCircle2, label: 'Successful' },
  delivered: { tone: 'success', Icon: CheckCircle2, label: 'Delivered' },
  active: { tone: 'success', Icon: CheckCircle2, label: 'Active' },

  pending: { tone: 'warning', Icon: Clock, label: 'Pending' },
  waiting_for_approval: { tone: 'warning', Icon: Clock, label: 'Waiting Approval' },

  confirmed: { tone: 'info', Icon: CheckCircle2, label: 'Confirmed' },
  processing: { tone: 'info', Icon: Clock, label: 'Processing' },
  shipped: { tone: 'info', Icon: Truck, label: 'Shipped' },
  refunded: { tone: 'info', Icon: AlertTriangle, label: 'Refunded' },

  rejected: { tone: 'danger', Icon: XCircle, label: 'Rejected' },
  suspended: { tone: 'danger', Icon: PauseCircle, label: 'Suspended' },
  cancelled: { tone: 'danger', Icon: XCircle, label: 'Cancelled' },
  failed: { tone: 'danger', Icon: XCircle, label: 'Failed' },
  inactive: { tone: 'danger', Icon: PauseCircle, label: 'Inactive' },

  archived: { tone: 'neutral', Icon: PauseCircle, label: 'Archived' },
}

export function StatusBadge({ status, label }) {
  const key = String(status || '').toLowerCase()
  const config = STATUS_MAP[key] || {
    tone: 'neutral',
    Icon: Clock,
    label: status || 'Unknown',
  }
  const Icon = config.Icon

  return (
    <span className={`badge badge--${config.tone}`}>
      <Icon size={13} aria-hidden="true" />
      <span>{label || config.label}</span>
    </span>
  )
}

