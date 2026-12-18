import { useCallback, useState } from 'react'
import { useOutletContext } from 'react-router-dom'
import { AlertCircle, Eye, RefreshCw } from 'lucide-react'
import { fetchSupplierOrders, updateSupplierSubOrder } from '../api/supplierApi'
import { ModalDialog } from '../components/ModalDialog'
import { StatusBadge } from '../components/StatusBadge'
import { useAuth } from '../context/useAuth'
import { useSupplierResource } from '../hooks/useSupplierResource'
import { formatCurrency, formatDateTime, formatError } from '../utils/format'

const ORDER_TABS = [
  { key: 'incoming', label: 'Incoming Orders' },
  { key: 'history', label: 'Order History' },
  { key: 'all', label: 'All Orders' },
]

const SUB_ORDER_STATUSES = ['pending', 'confirmed', 'processing', 'shipped', 'delivered', 'cancelled']

export function OrdersPage() {
  const { supplierProfile } = useAuth()
  const outletContext = useOutletContext()
  const [tab, setTab] = useState('incoming')
  const [search, setSearch] = useState('')
  const [saving, setSaving] = useState(false)
  const [feedback, setFeedback] = useState('')

  const [selectedOrderId, setSelectedOrderId] = useState(null)
  const [draftStatus, setDraftStatus] = useState('pending')
  const [draftTracking, setDraftTracking] = useState('')
  const [draftCancelReason, setDraftCancelReason] = useState('')

  const fetcher = useCallback(() => fetchSupplierOrders({ tab, search }), [tab, search])
  const {
    data: orders,
    loading,
    error,
    setError,
    reload: load,
  } = useSupplierResource(fetcher, [])

  const selectedOrder = (orders || []).find((o) => o.id === selectedOrderId) || null

  const openOrderModal = (so) => {
    setSelectedOrderId(so.id)
    setDraftStatus(so.status)
    setDraftTracking(so.tracking_number || '')
    setDraftCancelReason(so.cancellation_reason || '')
  }

  const handleUpdateOrder = async (e) => {
    e.preventDefault()
    if (!selectedOrder) return
    setSaving(true)
    setError('')
    setFeedback('')
    try {
      await updateSupplierSubOrder({
        subOrderId: selectedOrder.id,
        supplierId: supplierProfile.id,
        status: draftStatus,
        trackingNumber: draftTracking,
        cancellationReason: draftCancelReason,
      })
      setSelectedOrderId(null)
      setFeedback(`Order ${selectedOrder.sub_order_number} updated to ${draftStatus}.`)
      load()
      outletContext?.refreshBadgeCounts?.()
    } catch (err) {
      setError(formatError(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <>
      <div className="page-toolbar">
        <div className="tab-strip" role="tablist" aria-label="Order view filter">
          {ORDER_TABS.map((t) => (
            <button
              key={t.key}
              type="button"
              role="tab"
              aria-selected={tab === t.key}
              className={`tab-btn ${tab === t.key ? 'active' : ''}`}
              onClick={() => setTab(t.key)}
            >
              {t.label}
            </button>
          ))}
        </div>

        <search className="search-bar">
          <label htmlFor="sup-order-search" className="visually-hidden">
            Search orders
          </label>
          <input
            id="sup-order-search"
            type="search"
            className="input"
            style={{ width: '250px' }}
            placeholder="Sub-order #, customer, item..."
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
            <div className="empty-state">Loading your orders...</div>
          ) : orders.length === 0 ? (
            <div className="empty-state">No orders in this view.</div>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Sub-Order</th>
                  <th>Customer & Delivery</th>
                  <th>Items</th>
                  <th>Subtotal</th>
                  <th>Payment</th>
                  <th>Fulfillment</th>
                  <th>Action</th>
                </tr>
              </thead>
              <tbody>
                {orders.map((so) => (
                  <tr key={so.id}>
                    <td>
                      <div className="cell-title mono">{so.sub_order_number}</div>
                      <div className="cell-sub">{formatDateTime(so.created_at)}</div>
                    </td>
                    <td>
                      <div className="cell-title">{so.customer_name || 'Customer'}</div>
                      <div className="cell-sub">{so.delivery_phone}</div>
                    </td>
                    <td className="num">{(so.items || []).length} item(s)</td>
                    <td className="num">{formatCurrency(so.subtotal, so.currency)}</td>
                    <td>
                      <StatusBadge status={so.payment_status} />
                    </td>
                    <td>
                      <StatusBadge status={so.status} />
                    </td>
                    <td>
                      <button
                        type="button"
                        className="btn btn-secondary btn-sm"
                        onClick={() => openOrderModal(so)}
                      >
                        <Eye size={14} aria-hidden="true" />
                        <span>Manage</span>
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>
      </section>

      <ModalDialog
        open={Boolean(selectedOrder)}
        onClose={() => setSelectedOrderId(null)}
        title={selectedOrder ? `Sub-Order ${selectedOrder.sub_order_number}` : 'Order Details'}
        wide
      >
        {selectedOrder ? (
          <form onSubmit={handleUpdateOrder}>
            <div className="detail-grid">
              <div className="detail-item">
                <div className="detail-label">Customer</div>
                <div className="detail-value">{selectedOrder.customer_name || '—'}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Delivery Phone</div>
                <div className="detail-value">{selectedOrder.delivery_phone}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Delivery Address</div>
                <div className="detail-value">{selectedOrder.delivery_address}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Your Subtotal & Payment</div>
                <div className="detail-value">
                  {formatCurrency(selectedOrder.subtotal, selectedOrder.currency)}{' '}
                  <StatusBadge status={selectedOrder.payment_status} />
                </div>
              </div>
            </div>

            {selectedOrder.notes ? (
              <div className="alert alert-warning" style={{ marginBottom: '1rem' }}>
                <strong>Customer note:</strong> {selectedOrder.notes}
              </div>
            ) : null}

            <div className="table-wrap" style={{ marginBottom: '1rem' }}>
              <table className="data-table">
                <thead>
                  <tr>
                    <th>Item</th>
                    <th>Unit Price</th>
                    <th>Qty</th>
                    <th>Line Total</th>
                  </tr>
                </thead>
                <tbody>
                  {(selectedOrder.items || []).map((item) => (
                    <tr key={item.id}>
                      <td>
                        <div className="media-cell">
                          {item.product_image_snapshot ? (
                            <img src={item.product_image_snapshot} alt="" className="thumb" />
                          ) : null}
                          <span>{item.product_name_snapshot}</span>
                        </div>
                      </td>
                      <td className="num">{formatCurrency(item.unit_price, selectedOrder.currency)}</td>
                      <td className="num">{item.quantity}</td>
                      <td className="num">{formatCurrency(item.line_total, selectedOrder.currency)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            <div className="detail-grid" style={{ marginBottom: '1rem' }}>
              <div className="form-field" style={{ marginBottom: 0 }}>
                <label htmlFor="so-status">Fulfillment Status</label>
                <select
                  id="so-status"
                  name="status"
                  className="select"
                  value={draftStatus}
                  onChange={(e) => setDraftStatus(e.target.value)}
                >
                  {SUB_ORDER_STATUSES.map((s) => (
                    <option key={s} value={s}>
                      {s}
                    </option>
                  ))}
                </select>
              </div>

              <div className="form-field" style={{ marginBottom: 0 }}>
                <label htmlFor="so-tracking">Tracking / Courier Reference</label>
                <input
                  id="so-tracking"
                  name="tracking_number"
                  type="text"
                  className="input"
                  value={draftTracking}
                  onChange={(e) => setDraftTracking(e.target.value)}
                  placeholder="Optional delivery tracking code"
                />
              </div>
            </div>

            {draftStatus === 'cancelled' ? (
              <div className="form-field">
                <label htmlFor="so-cancel-reason">
                  Cancellation reason <span aria-hidden="true">*</span>
                </label>
                <textarea
                  id="so-cancel-reason"
                  name="cancellation_reason"
                  className="textarea"
                  required
                  value={draftCancelReason}
                  onChange={(e) => setDraftCancelReason(e.target.value)}
                  placeholder="Explain why this order is being cancelled (stock will automatically be restored)..."
                />
              </div>
            ) : null}

            <div className="actions-row" style={{ justifyContent: 'flex-end' }}>
              <button
                type="button"
                className="btn btn-secondary"
                onClick={() => setSelectedOrderId(null)}
              >
                Close
              </button>
              <button type="submit" className="btn btn-primary" disabled={saving}>
                {saving ? 'Updating...' : 'Update Order Status'}
              </button>
            </div>
          </form>
        ) : null}
      </ModalDialog>
    </>
  )
}

