import { useCallback } from 'react'
import { Link } from 'react-router-dom'
import {
  AlertCircle,
  Banknote,
  PackageCheck,
  RefreshCw,
  ShoppingBag,
  Store,
  Users,
} from 'lucide-react'
import { fetchOverviewData } from '../api/adminApi'
import { StatusBadge } from '../components/StatusBadge'
import { useAdminResource } from '../hooks/useAdminResource'
import { formatCurrency, formatDateTime } from '../utils/format'

export function OverviewPage() {
  const fetcher = useCallback(() => fetchOverviewData(), [])
  const { data, loading, error, reload: load } = useAdminResource(fetcher, null)

  const metrics = data?.metrics || {
    totalSuppliers: 0,
    approvedSuppliers: 0,
    pendingSuppliers: 0,
    suspendedSuppliers: 0,
    totalProducts: 0,
    approvedProducts: 0,
    pendingProducts: 0,
    totalCustomers: 0,
    activeCustomers: 0,
    totalOrders: 0,
    pendingOrders: 0,
    deliveredOrders: 0,
    paidRevenue: 0,
    totalOrderVolume: 0,
  }

  return (
    <>
      <div className="page-toolbar">
        <div>
          <p className="cell-sub">Marketplace operational summary & pending review queues</p>
        </div>
        <button type="button" className="btn btn-secondary" onClick={load} disabled={loading}>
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

      <section className="kpi-grid" aria-label="Marketplace key metrics">
        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Paid Revenue</span>
            <Banknote size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">{formatCurrency(metrics.paidRevenue)}</div>
          <div className="kpi-sub">Total order volume: {formatCurrency(metrics.totalOrderVolume)}</div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Suppliers</span>
            <Store size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">{metrics.totalSuppliers}</div>
          <div className="kpi-sub">
            {metrics.approvedSuppliers} approved · {metrics.pendingSuppliers} pending ·{' '}
            {metrics.suspendedSuppliers} suspended
          </div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Products</span>
            <PackageCheck size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">{metrics.totalProducts}</div>
          <div className="kpi-sub">
            {metrics.approvedProducts} live · {metrics.pendingProducts} awaiting moderation
          </div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Marketplace Orders</span>
            <ShoppingBag size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">{metrics.totalOrders}</div>
          <div className="kpi-sub">
            {metrics.pendingOrders} pending · {metrics.deliveredOrders} delivered
          </div>
        </div>

        <div className="card kpi-card">
          <div className="kpi-top">
            <span>Customers</span>
            <Users size={18} aria-hidden="true" />
          </div>
          <div className="kpi-value">{metrics.totalCustomers}</div>
          <div className="kpi-sub">{metrics.activeCustomers} active accounts</div>
        </div>
      </section>

      <div className="overview-split">
        <section className="card" aria-labelledby="recent-orders-heading">
          <div className="card-header">
            <h2 id="recent-orders-heading" className="card-title">
              Recent Marketplace Orders
            </h2>
            <Link to="/orders" className="btn btn-secondary btn-sm">
              View all orders
            </Link>
          </div>
          <div className="table-wrap">
            {loading && !data ? (
              <div className="empty-state">Loading recent orders...</div>
            ) : (data?.recentOrders || []).length === 0 ? (
              <div className="empty-state">No orders have been placed yet.</div>
            ) : (
              <table className="data-table">
                <thead>
                  <tr>
                    <th>Order</th>
                    <th>Customer</th>
                    <th>Total</th>
                    <th>Order Status</th>
                    <th>Payment</th>
                  </tr>
                </thead>
                <tbody>
                  {data.recentOrders.map((order) => (
                    <tr key={order.id}>
                      <td>
                        <div className="cell-title mono">{order.order_number}</div>
                        <div className="cell-sub">{formatDateTime(order.created_at)}</div>
                      </td>
                      <td>
                        <div className="cell-title">{order.users?.full_name || 'Customer'}</div>
                        <div className="cell-sub">{order.users?.email}</div>
                      </td>
                      <td className="num">{formatCurrency(order.total_amount, order.currency)}</td>
                      <td>
                        <StatusBadge status={order.overall_status} />
                      </td>
                      <td>
                        <StatusBadge status={order.payment_status} />
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            )}
          </div>
        </section>

        <section className="card" aria-labelledby="pending-queues-heading">
          <div className="card-header">
            <h2 id="pending-queues-heading" className="card-title">
              Pending Approval Queues
            </h2>
          </div>
          <div className="card-body" style={{ display: 'flex', flexDirection: 'column', gap: '1.25rem' }}>
            <div>
              <div className="page-toolbar" style={{ marginBottom: '0.5rem' }}>
                <strong>Pending Suppliers ({metrics.pendingSuppliers})</strong>
                <Link to="/suppliers" className="btn btn-secondary btn-sm">
                  Review suppliers
                </Link>
              </div>
              {(data?.pendingSuppliers || []).length === 0 ? (
                <p className="cell-sub">No suppliers waiting for review.</p>
              ) : (
                <ul style={{ margin: 0, paddingLeft: '1.1rem', display: 'grid', gap: '0.4rem' }}>
                  {data.pendingSuppliers.map((sup) => (
                    <li key={sup.id}>
                      <strong>{sup.business_name}</strong>{' '}
                      <span className="cell-sub">({sup.users?.email || 'No email'})</span>
                    </li>
                  ))}
                </ul>
              )}
            </div>

            <div>
              <div className="page-toolbar" style={{ marginBottom: '0.5rem' }}>
                <strong>Pending Products ({metrics.pendingProducts})</strong>
                <Link to="/products" className="btn btn-secondary btn-sm">
                  Moderate products
                </Link>
              </div>
              {(data?.pendingProducts || []).length === 0 ? (
                <p className="cell-sub">No products waiting for moderation.</p>
              ) : (
                <ul style={{ margin: 0, paddingLeft: '1.1rem', display: 'grid', gap: '0.4rem' }}>
                  {data.pendingProducts.map((prod) => (
                    <li key={prod.id}>
                      <strong>{prod.name}</strong>{' '}
                      <span className="cell-sub">
                        — {prod.supplier_profiles?.business_name || 'Unknown supplier'} (
                        {formatCurrency(prod.price, prod.currency)})
                      </span>
                    </li>
                  ))}
                </ul>
              )}
            </div>
          </div>
        </section>
      </div>
    </>
  )
}
