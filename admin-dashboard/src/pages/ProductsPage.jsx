import { useCallback, useState } from 'react'
import { useOutletContext } from 'react-router-dom'
import { AlertCircle, Archive, Check, Eye, Package, RefreshCw, X } from 'lucide-react'
import { fetchCategories, fetchProductRatings, fetchProducts, moderateProduct } from '../api/adminApi'
import { ModalDialog } from '../components/ModalDialog'
import { ProductRatingsPanel, StarRatingMeter } from '../components/ProductRatingsPanel'
import { StatusBadge } from '../components/StatusBadge'
import { useAuth } from '../context/useAuth'
import { useAdminResource } from '../hooks/useAdminResource'
import { formatCurrency, formatDateTime, formatError } from '../utils/format'

const STATUS_TABS = [
  { key: 'all', label: 'All' },
  { key: 'pending', label: 'Pending' },
  { key: 'approved', label: 'Approved' },
  { key: 'rejected', label: 'Rejected' },
  { key: 'archived', label: 'Archived' },
]

export function ProductsPage() {
  const { adminUser } = useAuth()
  const outletContext = useOutletContext()
  const [statusFilter, setStatusFilter] = useState('all')
  const [categoryFilter, setCategoryFilter] = useState('all')
  const [search, setSearch] = useState('')
  const [busyId, setBusyId] = useState('')
  const [feedback, setFeedback] = useState('')

  const [selectedProduct, setSelectedProduct] = useState(null)
  const [rejectTarget, setRejectTarget] = useState(null)
  const [rejectionReason, setRejectionReason] = useState('')

  const fetcher = useCallback(async () => {
    const [products, categories] = await Promise.all([
      fetchProducts({ status: statusFilter, categoryId: categoryFilter, search }),
      fetchCategories(),
    ])
    return { products, categories }
  }, [statusFilter, categoryFilter, search])

  const {
    data,
    loading,
    error,
    setError,
    reload: load,
  } = useAdminResource(fetcher, { products: [], categories: [] })

  const products = data?.products || []
  const categories = data?.categories || []

  const handleModerate = async (product, nextStatus, reason = '', isActive) => {
    setBusyId(product.id)
    setError('')
    setFeedback('')
    try {
      await moderateProduct({
        product,
        nextStatus,
        reason,
        isActive,
        adminUserId: adminUser.id,
      })
      setFeedback(`Product "${product.name}" updated to ${nextStatus}.`)
      await load()
      outletContext?.refreshBadgeCounts?.()
    } catch (err) {
      setError(formatError(err))
    } finally {
      setBusyId('')
    }
  }

  const submitRejection = async (e) => {
    e.preventDefault()
    if (!rejectTarget) return
    const target = rejectTarget
    setRejectTarget(null)
    await handleModerate(target, 'rejected', rejectionReason, false)
  }

  const getPrimaryImage = (product) => {
    const imgs = [...(product.images || [])].sort(
      (a, b) => Number(b.is_primary) - Number(a.is_primary) || a.sort_order - b.sort_order
    )
    return imgs[0]?.image_url || ''
  }

  return (
    <>
      <div className="page-toolbar">
        <div className="tab-strip" role="tablist" aria-label="Product status filter">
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
          <label htmlFor="product-category-filter" className="visually-hidden">
            Filter by category
          </label>
          <select
            id="product-category-filter"
            className="select"
            style={{ width: '180px' }}
            value={categoryFilter}
            onChange={(e) => setCategoryFilter(e.target.value)}
          >
            <option value="all">All categories</option>
            {categories.map((cat) => (
              <option key={cat.id} value={cat.id}>
                {cat.name}
              </option>
            ))}
          </select>

          <label htmlFor="product-search" className="visually-hidden">
            Search products
          </label>
          <input
            id="product-search"
            type="search"
            className="input"
            style={{ width: '230px' }}
            placeholder="Search product, SKU, supplier..."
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
            <div className="empty-state">Loading products...</div>
          ) : products.length === 0 ? (
            <div className="empty-state">No products match the current filter.</div>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Product</th>
                  <th>Supplier</th>
                  <th>Category</th>
                  <th>Price</th>
                  <th>Stock</th>
                  <th>Rating</th>
                  <th>Status</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {products.map((product) => {
                  const thumb = getPrimaryImage(product)
                  const isBusy = busyId === product.id
                  return (
                    <tr key={product.id}>
                      <td>
                        <div className="media-cell">
                          {thumb ? (
                            <img src={thumb} alt="" className="thumb" />
                          ) : (
                            <div className="thumb-placeholder">
                              <Package size={18} aria-hidden="true" />
                            </div>
                          )}
                          <div>
                            <div className="cell-title">{product.name}</div>
                            <div className="cell-sub">
                              {product.sku ? `SKU: ${product.sku}` : 'No SKU'} · {product.unit}
                            </div>
                          </div>
                        </div>
                      </td>
                      <td>
                        <div className="cell-title">{product.supplier?.business_name || '—'}</div>
                        <div className="cell-sub">
                          <StatusBadge status={product.supplier?.status} />
                        </div>
                      </td>
                      <td>{product.category?.name || 'Uncategorized'}</td>
                      <td className="num">{formatCurrency(product.price, product.currency)}</td>
                      <td className="num">{product.stock_quantity}</td>
                      <td>
                        <StarRatingMeter value={product.rating_avg} count={product.rating_count} />
                      </td>
                      <td>
                        <StatusBadge status={product.status} />
                      </td>
                      <td>
                        <div className="actions-row">
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            onClick={() => setSelectedProduct(product)}
                          >
                            <Eye size={14} aria-hidden="true" />
                            <span>Inspect</span>
                          </button>

                          {product.status !== 'approved' && (
                            <button
                              type="button"
                              className="btn btn-success btn-sm"
                              disabled={isBusy}
                              onClick={() => handleModerate(product, 'approved', '', true)}
                            >
                              <Check size={14} aria-hidden="true" />
                              <span>Approve</span>
                            </button>
                          )}

                          {product.status !== 'rejected' && (
                            <button
                              type="button"
                              className="btn btn-danger btn-sm"
                              disabled={isBusy}
                              onClick={() => {
                                setRejectionReason('')
                                setRejectTarget(product)
                              }}
                            >
                              <X size={14} aria-hidden="true" />
                              <span>Reject</span>
                            </button>
                          )}

                          {product.status !== 'archived' && (
                            <button
                              type="button"
                              className="btn btn-secondary btn-sm"
                              disabled={isBusy}
                              onClick={() => handleModerate(product, 'archived', '', false)}
                            >
                              <Archive size={14} aria-hidden="true" />
                              <span>Archive</span>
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
        open={Boolean(selectedProduct)}
        onClose={() => setSelectedProduct(null)}
        title={selectedProduct ? selectedProduct.name : 'Product Inspection'}
        wide
      >
        {selectedProduct ? (
          <div>
            {(selectedProduct.images || []).length > 0 ? (
              <div className="image-gallery">
                {selectedProduct.images.map((img) => (
                  <img key={img.id} src={img.image_url} alt={selectedProduct.name} />
                ))}
              </div>
            ) : null}

            <div className="detail-grid">
              <div className="detail-item">
                <div className="detail-label">Moderation Status</div>
                <div className="detail-value">
                  <StatusBadge status={selectedProduct.status} />
                </div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Supplier</div>
                <div className="detail-value">{selectedProduct.supplier?.business_name || '—'}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Category</div>
                <div className="detail-value">{selectedProduct.category?.name || 'Uncategorized'}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Price</div>
                <div className="detail-value">
                  {formatCurrency(selectedProduct.price, selectedProduct.currency)} / {selectedProduct.unit}
                </div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Stock</div>
                <div className="detail-value">{selectedProduct.stock_quantity}</div>
              </div>
              <div className="detail-item">
                <div className="detail-label">Last Reviewed</div>
                <div className="detail-value">{formatDateTime(selectedProduct.reviewed_at)}</div>
              </div>
            </div>

            <div className="form-field">
              <label>Description</label>
              <p>{selectedProduct.description || 'No description provided.'}</p>
            </div>

            {selectedProduct.rejection_reason ? (
              <div className="alert alert-error">
                <strong>Rejection reason:</strong> {selectedProduct.rejection_reason}
              </div>
            ) : null}

            <ProductRatingsPanel product={selectedProduct} fetchRatings={fetchProductRatings} />
          </div>
        ) : null}
      </ModalDialog>

      <ModalDialog
        open={Boolean(rejectTarget)}
        onClose={() => setRejectTarget(null)}
        title={rejectTarget ? `Reject "${rejectTarget.name}"` : 'Reject Product'}
        closedby="closerequest"
      >
        <form onSubmit={submitRejection}>
          <div className="form-field">
            <label htmlFor="product-rejection-reason">
              Rejection reason <span aria-hidden="true">*</span>
            </label>
            <textarea
              id="product-rejection-reason"
              name="rejection_reason"
              className="textarea"
              required
              autoFocus
              value={rejectionReason}
              onChange={(e) => setRejectionReason(e.target.value)}
              placeholder="Explain why the product was rejected (e.g., unclear images, wrong category, missing price/details)..."
            />
          </div>
          <div className="actions-row" style={{ justifyContent: 'flex-end' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setRejectTarget(null)}>
              Cancel
            </button>
            <button type="submit" className="btn btn-danger">
              Confirm Rejection
            </button>
          </div>
        </form>
      </ModalDialog>
    </>
  )
}
