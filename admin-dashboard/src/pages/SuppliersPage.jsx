import { useCallback, useState } from 'react'
import { useOutletContext } from 'react-router-dom'
import { AlertCircle, Check, Eye, PauseCircle, RefreshCw, Store, X } from 'lucide-react'
import { fetchSuppliers, updateSupplierStatus } from '../api/adminApi'
import { ModalDialog } from '../components/ModalDialog'
import { StatusBadge } from '../components/StatusBadge'
import { useAuth } from '../context/useAuth'
import { useAdminResource } from '../hooks/useAdminResource'
import { formatDateTime, formatError } from '../utils/format'

const STATUS_TABS = [
  { key: 'all', label: 'All' },
  { key: 'pending', label: 'Pending' },
  { key: 'approved', label: 'Approved' },
  { key: 'suspended', label: 'Suspended' },
  { key: 'rejected', label: 'Rejected' },
]

export function SuppliersPage() {
  const { adminUser } = useAuth()
  const outletContext = useOutletContext()
  const [statusFilter, setStatusFilter] = useState('all')
  const [search, setSearch] = useState('')
  const [busyId, setBusyId] = useState('')
  const [feedback, setFeedback] = useState('')

  const [selectedSupplier, setSelectedSupplier] = useState(null)
  const [reasonAction, setReasonAction] = useState(null) // { supplier, nextStatus }
  const [reasonText, setReasonText] = useState('')

  const fetcher = useCallback(
    () => fetchSuppliers({ status: statusFilter, search }),
    [statusFilter, search]
  )
  const {
    data: suppliers,
    loading,
    error,
    setError,
    reload: load,
  } = useAdminResource(fetcher, [])

  const handleStatusChange = async (supplier, nextStatus, reason = '') => {
    setBusyId(supplier.id)
    setError('')
    setFeedback('')
    try {
      await updateSupplierStatus({
        supplier,
        nextStatus,
        reason,
        adminUserId: adminUser.id,
      })
      setFeedback(`Supplier "${supplier.business_name}" marked as ${nextStatus}.`)
      await load()
      outletContext?.refreshBadgeCounts?.()
    } catch (err) {
      setError(formatError(err))
    } finally {
      setBusyId('')
    }
  }

  const openReasonModal = (supplier, nextStatus) => {
    setReasonText('')
    setReasonAction({ supplier, nextStatus })
  }

  const submitReasonModal = async (e) => {
    e.preventDefault()
    if (!reasonAction) return
    const { supplier, nextStatus } = reasonAction
    setReasonAction(null)
    await handleStatusChange(supplier, nextStatus, reasonText)
  }

  return (
    <>
      <div className="page-toolbar">
        <div className="tab-strip" role="tablist" aria-label="Supplier status filter">
          {STATUS_TABS.map((tab) => (
            <button
              key={tab.key}
              type="button"
              role="tab"
              aria-selected={statusFilter === tab.key}
              className={`tab-btn ${statusFilter === tab.key ? 'active' : ''}`}
              onClick={() => setStatusFilter(tab.key)}
            >
              {tab.label}
            </button>
          ))}
        </div>

        <search className="search-bar">
          <label htmlFor="supplier-search" className="visually-hidden">
            Search suppliers
          </label>
          <input
            id="supplier-search"
            type="search"
            className="input"
            style={{ width: '250px' }}
            placeholder="Search business, owner, email..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
          <button type="button" className="btn btn-secondary" onClick={load} disabled={loading}>
            <RefreshCw size={16} aria-hidden="true" />
            <span>Refresh</span>
          </button>
        </search>
      </div>

      {error ? (
        <div className="alert alert-error" role="status" aria-live="polite">
          <AlertCircle size={18} aria-hidden="true" />
          <span>{error}</span>
        </div>
      ) : null}

      {feedback ? (
        <div className="alert alert-success" role="status" aria-live="polite">
          <span>{feedback}</span>
        </div>
      ) : null}

      <section className="card">
        <div className="table-wrap">
          {loading ? (
            <div className="empty-state">Loading suppliers...</div>
          ) : suppliers.length === 0 ? (
            <div className="empty-state">No suppliers match the current filter.</div>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Business</th>
                  <th>Owner / Contact</th>
                  <th>Status</th>
                  <th>Applied</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {suppliers.map((supplier) => {
                  const isBusy = busyId === supplier.id
                  return (
                    <tr key={supplier.id}>
                      <td>
                        <div className="media-cell">
                          {supplier.logo_url ? (
                            <img src={supplier.logo_url} alt="" className="thumb" />
                          ) : (
                            <div className="thumb-placeholder">
                              <Store size={18} aria-hidden="true" />
                            </div>
                          )}
                          <div>
                            <div className="cell-title">{supplier.business_name}</div>
                            <div className="cell-sub">{supplier.business_address || 'No address'}</div>
                          </div>
                        </div>
                      </td>
                      <td>
                        <div className="cell-title">{supplier.owner?.full_name || '—'}</div>
                        <div className="cell-sub">
                          {supplier.business_email || supplier.owner?.email || '—'} ·{' '}
                          {supplier.business_phone || supplier.owner?.phone_number || '—'}
                        </div>
                      </td>
                      <td>
                        <StatusBadge status={supplier.status} />
                      </td>
                      <td className="cell-sub">{formatDateTime(supplier.created_at)}</td>
                      <td>
                        <div className="actions-row">
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            onClick={() => setSelectedSupplier(supplier)}
                          >
                            <Eye size={14} aria-hidden="true" />
                            <span>View</span>
                          </button>

                          {(supplier.status === 'pending' || supplier.status === 'rejected') && (
                            <button
                              type="button"
                              className="btn btn-success btn-sm"
                              disabled={isBusy}
                              onClick={() => handleStatusChange(supplier, 'approved')}
                            >
                              <Check size={14} aria-hidden="true" />
                              <span>Approve</span>
                            </button>
                          )}

                          {supplier.status === 'pending' && (
                            <button
                              type="button"
                              className="btn btn-danger btn-sm"
                              disabled={isBusy}
                              onClick={() => openReasonModal(supplier, 'rejected')}
                            >
                              <X size={14} aria-hidden="true" />
                              <span>Reject</span>
                            </button>
                          )}

                          {supplier.status === 'approved' && (
                            <button
                              type="button"
                              className="btn btn-warning btn-sm"
                              disabled={isBusy}
                              onClick={() => openReasonModal(supplier, 'suspended')}
                            >
                              <PauseCircle size={14} aria-hidden="true" />
                              <span>Suspend</span>
                            </button>
                          )}

                          {supplier.status === 'suspended' && (
                            <button
                              type="button"
                              className="btn btn-success btn-sm"
                              disabled={isBusy}
                              onClick={() => handleStatusChange(supplier, 'approved')}
                            >
                              <Check size={14} aria-hidden="true" />
                              <span>Activate</span>
                            </button>
                          )}
                        </div>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          )}
        </div>
      </section>

      <ModalDialog
        open={Boolean(selectedSupplier)}
        onClose={() => setSelectedSupplier(null)}
        title={selectedSupplier ? selectedSupplier.business_name : 'Supplier Details'}
      >
        {selectedSupplier ? (
          <div>
            <div className="detail-grid">
              <div className="detail-item">
                <div className="detail-label">Status</div>
                <div className="detail-value">
                  <StatusBadge status={selectedSupplier.status} />
                </div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Owner</div>
                <div className="detail-value">{selectedSupplier.owner?.full_name || '—'}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Business Phone</div>
                <div className="detail-value">
                  {selectedSupplier.business_phone || selectedSupplier.owner?.phone_number || '—'}
                </div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Business Email</div>
                <div className="detail-value">
                  {selectedSupplier.business_email || selectedSupplier.owner?.email || '—'}
                </div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Address</div>
                <div className="detail-value">{selectedSupplier.business_address || '—'}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Reviewed At</div>
                <div className="detail-value">{formatDateTime(selectedSupplier.reviewed_at)}</div>
              </div>
            </div>

            <div className="form-field">
              <label>Business Description</label>
              <p>{selectedSupplier.business_description || 'No description provided.'}</p>
            </div>

            {selectedSupplier.rejection_reason ? (
              <div className="alert alert-error">
                <strong>Rejection reason:</strong> {selectedSupplier.rejection_reason}
              </div>
            ) : null}

            {selectedSupplier.suspension_reason ? (
              <div className="alert alert-warning">
                <strong>Suspension reason:</strong> {selectedSupplier.suspension_reason}
              </div>
            ) : null}
          </div>
        ) : null}
      </ModalDialog>

      <ModalDialog
        open={Boolean(reasonAction)}
        onClose={() => setReasonAction(null)}
        title={
          reasonAction?.nextStatus === 'rejected'
            ? `Reject "${reasonAction?.supplier.business_name}"`
            : `Suspend "${reasonAction?.supplier.business_name}"`
        }
        closedby="closerequest"
      >
        <form onSubmit={submitReasonModal}>
          <div className="form-field">
            <label htmlFor="supplier-reason">
              {reasonAction?.nextStatus === 'rejected' ? 'Rejection reason' : 'Suspension reason'}{' '}
              <span aria-hidden="true">*</span>
            </label>
            <textarea
              id="supplier-reason"
              name="reason"
              className="textarea"
              required
              autoFocus
              value={reasonText}
              onChange={(e) => setReasonText(e.target.value)}
              placeholder="Explain the reason so the supplier can see it in their notification..."
            />
          </div>
          <div className="actions-row" style={{ justifyContent: 'flex-end' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setReasonAction(null)}>
              Cancel
            </button>
            <button
              type="submit"
              className={reasonAction?.nextStatus === 'rejected' ? 'btn btn-danger' : 'btn btn-warning'}
            >
              {reasonAction?.nextStatus === 'rejected' ? 'Confirm Rejection' : 'Confirm Suspension'}
            </button>
          </div>
        </form>
      </ModalDialog>
    </>
  )
}
