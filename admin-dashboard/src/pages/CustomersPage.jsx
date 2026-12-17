import { useCallback, useState } from 'react'
import { AlertCircle, Check, Eye, PauseCircle, RefreshCw } from 'lucide-react'
import {
  fetchCustomerDetails,
  fetchCustomers,
  toggleCustomerActive,
} from '../api/adminApi'
import { ModalDialog } from '../components/ModalDialog'
import { StatusBadge } from '../components/StatusBadge'
import { useAdminResource } from '../hooks/useAdminResource'
import { formatCurrency, formatDateTime, formatError } from '../utils/format'

const STATUS_TABS = [
  { key: 'all', label: 'All' },
  { key: 'active', label: 'Active' },
  { key: 'inactive', label: 'Inactive' },
]

export function CustomersPage() {
  const [statusFilter, setStatusFilter] = useState('all')
  const [search, setSearch] = useState('')
  const [busyId, setBusyId] = useState('')
  const [feedback, setFeedback] = useState('')

  const [selectedCustomer, setSelectedCustomer] = useState(null)
  const [details, setDetails] = useState({ addresses: [], orders: [] })
  const [detailsLoading, setDetailsLoading] = useState(false)
  const [confirmToggle, setConfirmToggle] = useState(null)

  const fetcher = useCallback(
    () => fetchCustomers({ status: statusFilter, search }),
    [statusFilter, search]
  )
  const {
    data: customers,
    loading,
    error,
    setError,
    reload: load,
  } = useAdminResource(fetcher, [])

  const openDetails = async (customer) => {
    setSelectedCustomer(customer)
    setDetailsLoading(true)
    try {
      const res = await fetchCustomerDetails(customer.id)
      setDetails(res)
    } catch (err) {
      setError(formatError(err))
    } finally {
      setDetailsLoading(false)
    }
  }

  const executeToggleActive = async () => {
    if (!confirmToggle) return
    const target = confirmToggle
    const nextActive = !target.is_active
    setConfirmToggle(null)
    setBusyId(target.id)
    setError('')
    setFeedback('')
    try {
      await toggleCustomerActive(target.id, nextActive)
      setFeedback(
        `Customer "${target.full_name}" ${nextActive ? 'activated' : 'deactivated'}.`
      )
      await load()
    } catch (err) {
      setError(formatError(err))
    } finally {
      setBusyId('')
    }
  }

  return (
    <>
      <div className="page-toolbar">
        <div className="tab-strip" role="tablist" aria-label="Customer status filter">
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
          <label htmlFor="customer-search" className="visually-hidden">
            Search customers
          </label>
          <input
            id="customer-search"
            type="search"
            className="input"
            style={{ width: '250px' }}
            placeholder="Search name, email, phone..."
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
            <div className="empty-state">Loading customer accounts...</div>
          ) : customers.length === 0 ? (
            <div className="empty-state">No customers match the current filter.</div>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Customer</th>
                  <th>Phone</th>
                  <th>Orders</th>
                  <th>Paid Spend</th>
                  <th>Status</th>
                  <th>Joined</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {customers.map((customer) => {
                  const isBusy = busyId === customer.id
                  return (
                    <tr key={customer.id}>
                      <td>
                        <div className="cell-title">{customer.full_name}</div>
                        <div className="cell-sub">{customer.email}</div>
                      </td>
                      <td>{customer.phone_number || '—'}</td>
                      <td className="num">{customer.orderCount}</td>
                      <td className="num">{formatCurrency(customer.totalSpent)}</td>
                      <td>
                        <StatusBadge status={customer.is_active ? 'active' : 'inactive'} />
                      </td>
                      <td className="cell-sub">{formatDateTime(customer.created_at)}</td>
                      <td>
                        <div className="actions-row">
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            onClick={() => openDetails(customer)}
                          >
                            <Eye size={14} aria-hidden="true" />
                            <span>Details</span>
                          </button>

                          <button
                            type="button"
                            className={`btn btn-sm ${customer.is_active ? 'btn-warning' : 'btn-success'}`}
                            disabled={isBusy}
                            onClick={() => setConfirmToggle(customer)}
                          >
                            {customer.is_active ? (
                              <>
                                <PauseCircle size={14} aria-hidden="true" />
                                <span>Deactivate</span>
                              </>
                            ) : (
                              <>
                                <Check size={14} aria-hidden="true" />
                                <span>Activate</span>
                              </>
                            )}
                          </button>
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
        open={Boolean(selectedCustomer)}
        onClose={() => setSelectedCustomer(null)}
        title={selectedCustomer ? selectedCustomer.full_name : 'Customer Profile'}
        wide
      >
        {selectedCustomer ? (
          <div>
            <div className="detail-grid">
              <div className="detail-item">
                <div className="detail-label">Email</div>
                <div className="detail-value">{selectedCustomer.email}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Phone</div>
                <div className="detail-value">{selectedCustomer.phone_number || '—'}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Account Status</div>
                <div className="detail-value">
                  <StatusBadge status={selectedCustomer.is_active ? 'active' : 'inactive'} />
                </div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Total Orders / Paid Spend</div>
                <div className="detail-value">
                  {selectedCustomer.orderCount} orders · {formatCurrency(selectedCustomer.totalSpent)}
                </div>
              </div>
            </div>

            {detailsLoading ? (
              <p className="cell-sub">Loading addresses and orders...</p>
            ) : (
              <>
                <h2 style={{ fontSize: '0.98rem', marginBottom: '0.5rem' }}>Saved Delivery Addresses</h2>
                {details.addresses.length === 0 ? (
                  <p className="cell-sub" style={{ marginBottom: '1rem' }}>
                    No saved addresses.
                  </p>
                ) : (
                  <ul style={{ marginTop: 0, marginBottom: '1rem', paddingLeft: '1.1rem' }}>
                    {details.addresses.map((addr) => (
                      <li key={addr.id} style={{ marginBottom: '0.35rem' }}>
                        <strong>{addr.label}</strong> ({addr.recipient_name}, {addr.phone_number}):{' '}
                        {addr.address_line}
                        {addr.city ? `, ${addr.city}` : ''}
                        {addr.is_default ? ' [Default]' : ''}
                      </li>
                    ))}
                  </ul>
                )}

                <h2 style={{ fontSize: '0.98rem', marginBottom: '0.5rem' }}>Recent Orders</h2>
                {details.orders.length === 0 ? (
                  <p className="cell-sub">No orders placed yet.</p>
                ) : (
                  <div className="table-wrap">
                    <table className="data-table">
                      <thead>
                        <tr>
                          <th>Order #</th>
                          <th>Total</th>
                          <th>Order Status</th>
                          <th>Payment</th>
                          <th>Date</th>
                        </tr>
                      </thead>
                      <tbody>
                        {details.orders.map((ord) => (
                          <tr key={ord.id}>
                            <td className="mono">{ord.order_number}</td>
                            <td className="num">{formatCurrency(ord.total_amount, ord.currency)}</td>
                            <td>
                              <StatusBadge status={ord.overall_status} />
                            </td>
                            <td>
                              <StatusBadge status={ord.payment_status} />
                            </td>
                            <td className="cell-sub">{formatDateTime(ord.created_at)}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                )}
              </>
            )}
          </div>
        ) : null}
      </ModalDialog>

      <ModalDialog
        open={Boolean(confirmToggle)}
        onClose={() => setConfirmToggle(null)}
        title={
          confirmToggle?.is_active
            ? `Deactivate "${confirmToggle?.full_name}"?`
            : `Activate "${confirmToggle?.full_name}"?`
        }
      >
        <p style={{ marginTop: 0 }}>
          {confirmToggle?.is_active
            ? 'Deactivated customers will be blocked by RLS from placing orders or accessing protected account routes.'
            : 'Activating restores marketplace access for this customer account.'}
        </p>
        <div className="actions-row" style={{ justifyContent: 'flex-end' }}>
          <button type="button" className="btn btn-secondary" autoFocus onClick={() => setConfirmToggle(null)}>
            Cancel
          </button>
          <button
            type="button"
            className={confirmToggle?.is_active ? 'btn btn-warning' : 'btn btn-success'}
            onClick={executeToggleActive}
          >
            {confirmToggle?.is_active ? 'Confirm Deactivate' : 'Confirm Activate'}
          </button>
        </div>
      </ModalDialog>
    </>
  )
}
