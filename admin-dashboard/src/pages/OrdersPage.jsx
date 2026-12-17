import { useCallback, useState } from 'react'
import { useOutletContext } from 'react-router-dom'
import { AlertCircle, Eye, RefreshCw } from 'lucide-react'
import {
  fetchOrders,
  updateOrderPaymentStatus,
  updateSubOrderStatus,
} from '../api/adminApi'
import { ModalDialog } from '../components/ModalDialog'
import { StatusBadge } from '../components/StatusBadge'
import { useAdminResource } from '../hooks/useAdminResource'
import { formatCurrency, formatDateTime, formatError } from '../utils/format'

const ORDER_STATUSES = ['pending', 'confirmed', 'processing', 'shipped', 'delivered', 'cancelled']
const PAYMENT_STATUSES = ['pending', 'waiting_for_approval', 'successful', 'failed', 'refunded']

export function OrdersPage() {
  const outletContext = useOutletContext()
  const [overallFilter, setOverallFilter] = useState('all')
  const [paymentFilter, setPaymentFilter] = useState('all')
  const [search, setSearch] = useState('')
  const [savingId, setSavingId] = useState('')
  const [feedback, setFeedback] = useState('')

  const [selectedOrderId, setSelectedOrderId] = useState(null)
  const [subDrafts, setSubDrafts] = useState({})
  const [paymentDraft, setPaymentDraft] = useState('pending')

  const fetcher = useCallback(
    () =>
      fetchOrders({
        overallStatus: overallFilter,
        paymentStatus: paymentFilter,
        search,
      }),
    [overallFilter, paymentFilter, search]
  )
  const {
    data: orders,
    loading,
    error,
    setError,
    reload: load,
  } = useAdminResource(fetcher, [])

  const selectedOrder = orders.find((o) => o.id === selectedOrderId) || null

  const openOrderModal = (order) => {
    const drafts = {}
    for (const so of order.sub_orders || []) {
      drafts[so.id] = {
        status: so.status,
        tracking_number: so.tracking_number || '',
        cancellation_reason: so.cancellation_reason || '',
      }
    }
    setSubDrafts(drafts)
    setPaymentDraft(order.payment_status)
    setSelectedOrderId(order.id)
  }

  const handleSaveSubOrder = async (subOrder) => {
    const draft = subDrafts[subOrder.id]
    if (!draft) return
    setSavingId(subOrder.id)
    setError('')
    setFeedback('')
    try {
      await updateSubOrderStatus({
        subOrderId: subOrder.id,
        status: draft.status,
        trackingNumber: draft.tracking_number,
        cancellationReason: draft.cancellation_reason,
      })
      setFeedback(`Sub-order ${subOrder.sub_order_number} updated to ${draft.status}.`)
      await load()
      outletContext?.refreshBadgeCounts?.()
    } catch (err) {
      setError(formatError(err))
    } finally {
      setSavingId('')
    }
  }

  const handleSavePaymentStatus = async () => {
    if (!selectedOrder) return
    setSavingId(selectedOrder.id)
    setError('')
    setFeedback('')
    try {
      await updateOrderPaymentStatus({
        orderId: selectedOrder.id,
        paymentStatus: paymentDraft,
      })
      setFeedback(`Order ${selectedOrder.order_number} payment status updated to ${paymentDraft}.`)
      await load()
    } catch (err) {
      setError(formatError(err))
    } finally {
      setSavingId('')
    }
  }

  return (
    <>
      <div className="page-toolbar">
        <search className="search-bar">
          <label htmlFor="order-status-filter" className="visually-hidden">
            Order status
          </label>
          <select
            id="order-status-filter"
            className="select"
            style={{ width: '170px' }}
            value={overallFilter}
            onChange={(e) => setOverallFilter(e.target.value)}
          >
            <option value="all">All order statuses</option>
            {ORDER_STATUSES.map((s) => (
              <option key={s} value={s}>
                {s}
              </option>
            ))}
          </select>

          <label htmlFor="order-payment-filter" className="visually-hidden">
            Payment status
          </label>
          <select
            id="order-payment-filter"
            className="select"
            style={{ width: '190px' }}
            value={paymentFilter}
            onChange={(e) => setPaymentFilter(e.target.value)}
          >
            <option value="all">All payment statuses</option>
            {PAYMENT_STATUSES.map((s) => (
              <option key={s} value={s}>
                {s.replaceAll('_', ' ')}
              </option>
            ))}
          </select>

          <label htmlFor="order-search" className="visually-hidden">
            Search orders
          </label>
          <input
            id="order-search"
            type="search"
            className="input"
            style={{ width: '250px' }}
            placeholder="Order #, customer, supplier, phone..."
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
            <div className="empty-state">Loading marketplace orders...</div>
          ) : orders.length === 0 ? (
            <div className="empty-state">No orders match the current filter.</div>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Order #</th>
                  <th>Customer</th>
                  <th>Suppliers</th>
                  <th>Total</th>
                  <th>Order Status</th>
                  <th>Payment</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {orders.map((order) => (
                  <tr key={order.id}>
                    <td>
                      <div className="cell-title mono">{order.order_number}</div>
                      <div className="cell-sub">{formatDateTime(order.created_at)}</div>
                    </td>
                    <td>
                      <div className="cell-title">{order.customer?.full_name || '—'}</div>
                      <div className="cell-sub">{order.delivery_phone}</div>
                    </td>
                    <td>
                      <div className="cell-title">{(order.sub_orders || []).length} sub-order(s)</div>
                      <div className="cell-sub">
                        {(order.sub_orders || [])
                          .map((so) => so.supplier?.business_name)
                          .filter(Boolean)
                          .join(', ') || '—'}
                      </div>
                    </td>
                    <td className="num">{formatCurrency(order.total_amount, order.currency)}</td>
                    <td>
                      <StatusBadge status={order.overall_status} />
                    </td>
                    <td>
                      <StatusBadge status={order.payment_status} />
                    </td>
                    <td>
                      <button
                        type="button"
                        className="btn btn-secondary btn-sm"
                        onClick={() => openOrderModal(order)}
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
        title={selectedOrder ? `Order ${selectedOrder.order_number}` : 'Order Details'}
        wide
      >
        {selectedOrder ? (
          <div style={{ display: 'flex', flexDirection: 'column', gap: '1.25rem' }}>
            <div className="detail-grid">
              <div className="detail-item">
                <div className="detail-label">Customer</div>
                <div className="detail-value">{selectedOrder.customer?.full_name || '—'}</div>
                <div className="cell-sub">{selectedOrder.customer?.email}</div>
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
                <div className="detail-label">Total & Overall Status</div>
                <div className="detail-value">
                  {formatCurrency(selectedOrder.total_amount, selectedOrder.currency)}{' '}
                  <StatusBadge status={selectedOrder.overall_status} />
                </div>
              </div>
            </div>

            {selectedOrder.notes ? (
              <div className="alert alert-warning">
                <strong>Customer note:</strong> {selectedOrder.notes}
              </div>
            ) : null}

            <div className="card" style={{ padding: '1rem' }}>
              <div className="page-toolbar">
                <div>
                  <strong>Payment Status</strong>
                  <div className="cell-sub">
                    Provider: {selectedOrder.payment_provider || 'Not specified'}
                  </div>
                </div>
                <div className="actions-row">
                  <label htmlFor="modal-payment-status" className="visually-hidden">
                    Order payment status
                  </label>
                  <select
                    id="modal-payment-status"
                    className="select"
                    style={{ width: '190px' }}
                    value={paymentDraft}
                    onChange={(e) => setPaymentDraft(e.target.value)}
                  >
                    {PAYMENT_STATUSES.map((s) => (
                      <option key={s} value={s}>
                        {s.replaceAll('_', ' ')}
                      </option>
                    ))}
                  </select>
                  <button
                    type="button"
                    className="btn btn-primary btn-sm"
                    disabled={savingId === selectedOrder.id}
                    onClick={handleSavePaymentStatus}
                  >
                    Update payment
                  </button>
                </div>
              </div>

              {(selectedOrder.payments || []).length > 0 ? (
                <div className="table-wrap" style={{ marginTop: '0.75rem' }}>
                  <table className="data-table">
                    <thead>
                      <tr>
                        <th>Internal Ref</th>
                        <th>External Ref</th>
                        <th>Provider</th>
                        <th>Amount</th>
                        <th>Status</th>
                      </tr>
                    </thead>
                    <tbody>
                      {selectedOrder.payments.map((pay) => (
                        <tr key={pay.id}>
                          <td className="mono">{pay.internal_reference}</td>
                          <td className="mono">{pay.external_reference || '—'}</td>
                          <td>{pay.provider}</td>
                          <td className="num">{formatCurrency(pay.amount, pay.currency)}</td>
                          <td>
                            <StatusBadge status={pay.status} />
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              ) : null}
            </div>

            <div>
              <h2 style={{ fontSize: '1rem', marginBottom: '0.75rem' }}>Supplier Sub-Orders</h2>
              <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
                {(selectedOrder.sub_orders || []).map((so) => {
                  const draft = subDrafts[so.id] || {
                    status: so.status,
                    tracking_number: so.tracking_number || '',
                    cancellation_reason: so.cancellation_reason || '',
                  }

                  return (
                    <div key={so.id} className="card" style={{ padding: '1rem' }}>
                      <div className="page-toolbar" style={{ marginBottom: '0.75rem' }}>
                        <div>
                          <div className="cell-title">
                            <span className="mono">{so.sub_order_number}</span> —{' '}
                            {so.supplier?.business_name || 'Unknown Supplier'}
                          </div>
                          <div className="cell-sub">
                            Subtotal: {formatCurrency(so.subtotal, selectedOrder.currency)}
                          </div>
                        </div>
                        <StatusBadge status={so.status} />
                      </div>

                      <div className="table-wrap" style={{ marginBottom: '0.85rem' }}>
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
                            {(so.order_items || []).map((item) => (
                              <tr key={item.id}>
                                <td>
                                  <div className="media-cell">
                                    {item.product_image_snapshot ? (
                                      <img src={item.product_image_snapshot} alt="" className="thumb" />
                                    ) : null}
                                    <span>{item.product_name_snapshot}</span>
                                  </div>
                                </td>
                                <td className="num">
                                  {formatCurrency(item.unit_price, selectedOrder.currency)}
                                </td>
                                <td className="num">{item.quantity}</td>
                                <td className="num">
                                  {formatCurrency(item.line_total, selectedOrder.currency)}
                                </td>
                              </tr>
                            ))}
                          </tbody>
                        </table>
                      </div>

                      <div className="detail-grid" style={{ marginBottom: 0 }}>
                        <div className="form-field" style={{ marginBottom: 0 }}>
                          <label htmlFor={`so-status-${so.id}`}>Sub-order status</label>
                          <select
                            id={`so-status-${so.id}`}
                            className="select"
                            value={draft.status}
                            onChange={(e) =>
                              setSubDrafts((prev) => ({
                                ...prev,
                                [so.id]: { ...draft, status: e.target.value },
                              }))
                            }
                          >
                            {ORDER_STATUSES.map((s) => (
                              <option key={s} value={s}>
                                {s}
                              </option>
                            ))}
                          </select>
                        </div>

                        <div className="form-field" style={{ marginBottom: 0 }}>
                          <label htmlFor={`so-track-${so.id}`}>Tracking number</label>
                          <input
                            id={`so-track-${so.id}`}
                            type="text"
                            className="input"
                            value={draft.tracking_number}
                            onChange={(e) =>
                              setSubDrafts((prev) => ({
                                ...prev,
                                [so.id]: { ...draft, tracking_number: e.target.value },
                              }))
                            }
                            placeholder="Optional tracking ref"
                          />
                        </div>

                        {draft.status === 'cancelled' ? (
                          <div className="form-field" style={{ marginBottom: 0 }}>
                            <label htmlFor={`so-cancel-${so.id}`}>Cancellation reason</label>
                            <input
                              id={`so-cancel-${so.id}`}
                              type="text"
                              className="input"
                              value={draft.cancellation_reason}
                              onChange={(e) =>
                                setSubDrafts((prev) => ({
                                  ...prev,
                                  [so.id]: { ...draft, cancellation_reason: e.target.value },
                                }))
                              }
                              placeholder="Reason for cancellation"
                            />
                          </div>
                        ) : null}
                      </div>

                      <div className="actions-row" style={{ justifyContent: 'flex-end', marginTop: '0.75rem' }}>
                        <button
                          type="button"
                          className="btn btn-primary btn-sm"
                          disabled={savingId === so.id}
                          onClick={() => handleSaveSubOrder(so)}
                        >
                          {savingId === so.id ? 'Saving...' : 'Update sub-order'}
                        </button>
                      </div>
                    </div>
                  )
                })}
              </div>
            </div>
          </div>
        ) : null}
      </ModalDialog>
    </>
  )
}
