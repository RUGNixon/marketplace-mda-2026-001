import { useCallback, useState } from 'react'
import { useOutletContext } from 'react-router-dom'
import { AlertCircle, Minus, Plus, RefreshCw, Save } from 'lucide-react'
import { fetchSupplierProducts, updateProductStock } from '../api/supplierApi'
import { StatusBadge } from '../components/StatusBadge'
import { useAuth } from '../context/useAuth'
import { useSupplierResource } from '../hooks/useSupplierResource'
import { formatCurrency, formatError } from '../utils/format'

const STOCK_TABS = [
  { key: 'all', label: 'All Products' },
  { key: 'out', label: 'Out of Stock (0)' },
  { key: 'low', label: 'Low Stock (1–5)' },
  { key: 'healthy', label: 'In Stock (>5)' },
]

export function InventoryPage() {
  const { supplierProfile } = useAuth()
  const outletContext = useOutletContext()
  const [stockFilter, setStockFilter] = useState('all')
  const [search, setSearch] = useState('')
  const [drafts, setDrafts] = useState({})
  const [savingId, setSavingId] = useState('')
  const [feedback, setFeedback] = useState('')

  const isSuspended =
    supplierProfile?.status === 'suspended' || supplierProfile?.status === 'rejected'

  const fetcher = useCallback(
    () => fetchSupplierProducts(supplierProfile.id, { status: 'all', search }),
    [supplierProfile.id, search]
  )
  const {
    data: products,
    loading,
    error,
    setError,
    reload: load,
  } = useSupplierResource(fetcher, [])

  const getDraft = (product) =>
    drafts[product.id] || {
      stockQuantity: product.stock_quantity,
      isActive: Boolean(product.is_active),
    }

  const setProductDraft = (product, patch) => {
    const current = getDraft(product)
    setDrafts((prev) => ({
      ...prev,
      [product.id]: { ...current, ...patch },
    }))
  }

  const handleSaveStock = async (product) => {
    const draft = getDraft(product)
    setSavingId(product.id)
    setError('')
    setFeedback('')
    try {
      await updateProductStock({
        supplierId: supplierProfile.id,
        productId: product.id,
        stockQuantity: draft.stockQuantity,
        isActive: draft.isActive,
      })
      setFeedback(`Updated stock for "${product.name}" to ${draft.stockQuantity}.`)
      setDrafts((prev) => {
        const copy = { ...prev }
        delete copy[product.id]
        return copy
      })
      load()
      outletContext?.refreshBadgeCounts?.()
    } catch (err) {
      setError(formatError(err))
    } finally {
      setSavingId('')
    }
  }

  const filtered = (products || []).filter((p) => {
    if (stockFilter === 'out') return p.stock_quantity === 0
    if (stockFilter === 'low') return p.stock_quantity > 0 && p.stock_quantity <= 5
    if (stockFilter === 'healthy') return p.stock_quantity > 5
    return true
  })

  return (
    <>
      <div className="page-toolbar">
        <div className="tab-strip" role="tablist" aria-label="Stock level filter">
          {STOCK_TABS.map((tab) => (
            <button
              key={tab.key}
              type="button"
              role="tab"
              aria-selected={stockFilter === tab.key}
              className={`tab-btn ${stockFilter === tab.key ? 'active' : ''}`}
              onClick={() => setStockFilter(tab.key)}
            >
              {tab.label}
            </button>
          ))}
        </div>

        <search className="search-bar">
          <label htmlFor="inventory-search" className="visually-hidden">
            Search inventory
          </label>
          <input
            id="inventory-search"
            type="search"
            className="input"
            style={{ width: '240px' }}
            placeholder="Search product or SKU..."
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
            <div className="empty-state">Loading inventory...</div>
          ) : filtered.length === 0 ? (
            <div className="empty-state">No products match the selected stock level.</div>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Product</th>
                  <th>Approval</th>
                  <th>Price</th>
                  <th>Stock Quantity</th>
                  <th>Visible</th>
                  <th>Action</th>
                </tr>
              </thead>
              <tbody>
                {filtered.map((product) => {
                  const draft = getDraft(product)
                  const isDirty =
                    Number(draft.stockQuantity) !== Number(product.stock_quantity) ||
                    Boolean(draft.isActive) !== Boolean(product.is_active)

                  return (
                    <tr key={product.id}>
                      <td>
                        <div className="cell-title">{product.name}</div>
                        <div className="cell-sub">
                          {product.sku ? `SKU: ${product.sku} · ` : ''}
                          {product.unit}
                        </div>
                      </td>
                      <td>
                        <StatusBadge status={product.status} />
                      </td>
                      <td className="num">{formatCurrency(product.price, product.currency)}</td>
                      <td>
                        <div className="actions-row">
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            aria-label={`Decrease stock for ${product.name}`}
                            disabled={isSuspended || Number(draft.stockQuantity) <= 0}
                            onClick={() =>
                              setProductDraft(product, {
                                stockQuantity: Math.max(0, Number(draft.stockQuantity) - 1),
                              })
                            }
                          >
                            <Minus size={14} aria-hidden="true" />
                          </button>

                          <label htmlFor={`stock-${product.id}`} className="visually-hidden">
                            Stock quantity for {product.name}
                          </label>
                          <input
                            id={`stock-${product.id}`}
                            type="number"
                            min="0"
                            className="input num"
                            style={{ width: '90px', minHeight: '34px', padding: '0.25rem 0.5rem' }}
                            disabled={isSuspended}
                            value={draft.stockQuantity}
                            onChange={(e) =>
                              setProductDraft(product, {
                                stockQuantity: Math.max(0, Number(e.target.value || 0)),
                              })
                            }
                          />

                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            aria-label={`Increase stock for ${product.name}`}
                            disabled={isSuspended}
                            onClick={() =>
                              setProductDraft(product, {
                                stockQuantity: Number(draft.stockQuantity) + 1,
                              })
                            }
                          >
                            <Plus size={14} aria-hidden="true" />
                          </button>
                        </div>
                      </td>
                      <td>
                        <input
                          id={`vis-${product.id}`}
                          type="checkbox"
                          aria-label={`Listing visibility for ${product.name}`}
                          disabled={isSuspended}
                          checked={draft.isActive}
                          onChange={(e) =>
                            setProductDraft(product, { isActive: e.target.checked })
                          }
                          style={{ width: '18px', height: '18px', accentColor: 'var(--brand)' }}
                        />
                      </td>
                      <td>
                        <button
                          type="button"
                          className="btn btn-primary btn-sm"
                          disabled={isSuspended || !isDirty || savingId === product.id}
                          onClick={() => handleSaveStock(product)}
                        >
                          <Save size={14} aria-hidden="true" />
                          <span>{savingId === product.id ? 'Saving...' : 'Save'}</span>
                        </button>
                      </td>
                    </tr>
                  )
                })}
              </tbody>
            </table>
          )}
        </div>
      </section>
    </>
  )
}

