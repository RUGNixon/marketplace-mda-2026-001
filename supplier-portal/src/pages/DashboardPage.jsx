import { useCallback } from 'react'
import { Link } from 'react-router-dom'
import {
  AlertCircle,
  AlertTriangle,
  Banknote,
  Bell,
  Package,
  RefreshCw,
  ShoppingBag,
  Star,
} from 'lucide-react'
import { fetchSupplierDashboard, markNotificationRead } from '../api/supplierApi'
import { StatusBadge } from '../components/StatusBadge'
import { useAuth } from '../context/useAuth'
import { useSupplierResource } from '../hooks/useSupplierResource'
import { formatCurrency, formatDateTime, formatError } from '../utils/format'

export function DashboardPage() {
  const { user, supplierProfile } = useAuth()

  const fetcher = useCallback(
    () => fetchSupplierDashboard(supplierProfile.id, user.id),
    [supplierProfile.id, user.id]
  )
  const { data, loading, error, setError, reload } = useSupplierResource(fetcher, null)

  const metrics = data?.metrics || {
    totalSales: 0,
    grossSubOrderValue: 0,
    totalOrders: 0,
    incomingOrders: 0,
    deliveredOrders: 0,
    totalProducts: 0,
    approvedProducts: 0,
    pendingProducts: 0,
    rejectedProducts: 0,
    lowStockCount: 0,
    storeRatingAvg: 0,
    totalRatings: 0,
  }

  const handleMarkRead = async (id) => {
    try {
      await markNotificationRead(id)
      reload()
    } catch (err) {
      setError(formatError(err))
    }
  }

  return (
    <>
      <div className="page-toolbar">
        <p className="cell-sub" style={{ margin: 0 }}>
          Sales performance, order fulfillment queue, and catalog approval summary
        </p>
        <button type="button" className="btn btn-secondary" onClick={reload} disabled={loading}>
          <RefreshCw size={16} aria-hidden="true" />
          <span>{loading ? 'Refreshing...' : 'Refresh'}</span>
        </button>
      </div>

      {error ? (
        <div className="alert alert-error" role="status" aria-live="polite">
          <AlertCircle size={18} aria-hidden="true" />
          <span>{error}</span>
        </div>
      ) : null}

      <section className="kpi-grid" aria-label="Supplier sales and order summary">
        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Paid Sales</span>
            <Banknote size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">{formatCurrency(metrics.totalSales)}</div>
          <div className="kpi-sub">
            Total order value: {formatCurrency(metrics.grossSubOrderValue)}
          </div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Orders</span>
            <ShoppingBag size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">{metrics.totalOrders}</div>
          <div className="kpi-sub">
            {metrics.incomingOrders} active · {metrics.deliveredOrders} delivered
          </div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Products & Approval</span>
            <Package size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">{metrics.totalProducts}</div>
          <div className="kpi-sub">
            {metrics.approvedProducts} approved · {metrics.pendingProducts} pending ·{' '}
            {metrics.rejectedProducts} rejected
          </div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Low Stock Alerts</span>
            <AlertTriangle size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">{metrics.lowStockCount}</div>
          <div className="kpi-sub">Products with 5 or fewer units left</div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Customer Rating</span>
            <Star size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">
            {metrics.totalRatings > 0 ? `${Number(metrics.storeRatingAvg).toFixed(1)} ★` : '—'}
          </div>
          <div className="kpi-sub">
            {metrics.totalRatings > 0
              ? `Across ${metrics.totalRatings} verified ${metrics.totalRatings === 1 ? 'review' : 'reviews'}`
              : 'No product ratings received yet'}
          </div>
        </div>
      </section>

      <div className="overview-split">
        <section className="card" aria-labelledby="recent-suborders-heading">
          <div className="card-header">
            <h2 id="recent-suborders-heading" className="card-title">
              Recent Orders
            </h2>
            <Link to="/orders" className="btn btn-secondary btn-sm">
              Manage orders
            </Link>
          </div>
          <div className="table-wrap">
            {loading && !data ? (
              <div className="empty-state">Loading orders...</div>
            ) : (data?.recentOrders || []).length === 0 ? (
              <div className="empty-state">No orders received yet.</div>
            ) : (
              <table className="data-table">
                <thead>
                  <tr>
                    <th>Sub-Order</th>
                    <th>Customer</th>
                    <th>Subtotal</th>
                    <th>Status</th>
                  </tr>
                </thead>
                <tbody>
                  {data.recentOrders.map((so) => (
                    <tr key={so.id}>
                      <td>
                        <div className="cell-title mono">{so.sub_order_number}</div>
                        <div className="cell-sub">{formatDateTime(so.created_at)}</div>
                      </td>
                      <td>
                        <div className="cell-title">{so.customer_name || 'Customer'}</div>
                        <div className="cell-sub">{so.delivery_phone}</div>
                      </td>
                      <td className="num">{formatCurrency(so.subtotal, so.currency)}</td>
                      <td>
                        <StatusBadge status={so.status} />
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        </section>

        <div style={{ display: 'flex', flexDirection: 'column', gap: '1rem' }}>
          <section className="card" aria-labelledby="low-stock-heading">
            <div className="card-header">
              <h2 id="low-stock-heading" className="card-title">
                Low Stock Watchlist
              </h2>
              <Link to="/inventory" className="btn btn-secondary btn-sm">
                Update stock
              </Link>
            </div>
            <div className="card-body">
              {(data?.lowStockProducts || []).length === 0 ? (
                <p className="cell-sub">All active products have healthy stock levels.</p>
              ) : (
                <ul style={{ margin: 0, paddingLeft: '1.1rem', display: 'grid', gap: '0.45rem' }}>
                  {data.lowStockProducts.map((p) => (
                    <li key={p.id}>
                      <strong>{p.name}</strong> —{' '}
                      <span className="num">
                        {p.stock_quantity} left
                      </span>{' '}
                      <StatusBadge status={p.status} />
                    </li>
                  ))}
                </ul>
              )}
            </div>
          </section>

          <section className="card" aria-labelledby="notifications-heading">
            <div className="card-header">
              <h2 id="notifications-heading" className="card-title">
                <span style={{ display: 'inline-flex', alignItems: 'center', gap: '0.4rem' }}>
                  <Bell size={16} aria-hidden="true" />
                  <span>Recent Notifications</span>
                </span>
              </h2>
            </div>
            <div className="card-body" style={{ display: 'flex', flexDirection: 'column', gap: '0.65rem' }}>
              {(data?.notifications || []).length === 0 ? (
                <p className="cell-sub">No notifications yet.</p>
              ) : (
                data.notifications.map((n) => (
                  <div
                    key={n.id}
                    className={n.is_read ? 'detail-item' : 'alert alert-info'}
                    style={{
                      display: 'flex',
                      justifyContent: 'space-between',
                      alignItems: 'flex-start',
                      gap: '0.75rem',
                    }}
                  >
                    <div>
                      <div className="cell-title">{n.title}</div>
                      <div className="cell-sub">{n.message}</div>
                      <div className="cell-sub">{formatDateTime(n.created_at)}</div>
                    </div>
                    {!n.is_read ? (
                      <button
                        type="button"
                        className="btn btn-secondary btn-sm"
                        onClick={() => handleMarkRead(n.id)}
                      >
                        Mark read
                      </button>
                    ) : null}
                  </div>
                ))
              )}
            </div>
          </section>
        </div>
      </div>
    </>
  )
}

