import { useCallback, useState } from 'react'
import { useOutletContext } from 'react-router-dom'
import {
  AlertCircle,
  Edit3,
  Package,
  Plus,
  RefreshCw,
  RotateCcw,
  Star,
  Trash2,
  Upload,
} from 'lucide-react'
import {
  deleteSupplierProduct,
  fetchActiveCategories,
  fetchSupplierProductRatings,
  fetchSupplierProducts,
  saveSupplierProduct,
  uploadProductImage,
} from '../api/supplierApi'
import { ModalDialog } from '../components/ModalDialog'
import { ProductRatingsPanel, StarRatingMeter } from '../components/ProductRatingsPanel'
import { StatusBadge } from '../components/StatusBadge'
import { useAuth } from '../context/useAuth'
import { useSupplierResource } from '../hooks/useSupplierResource'
import { formatCurrency, formatDateTime, formatError, slugify } from '../utils/format'

const STATUS_TABS = [
  { key: 'all', label: 'All' },
  { key: 'approved', label: 'Approved' },
  { key: 'pending', label: 'Pending Approval' },
  { key: 'rejected', label: 'Rejected' },
  { key: 'archived', label: 'Archived' },
]

const EMPTY_PRODUCT = {
  name: '',
  slug: '',
  sku: '',
  category_id: '',
  description: '',
  unit: 'piece',
  price: '',
  currency: 'RWF',
  stock_quantity: 0,
  is_active: true,
  resubmit: false,
}

export function ProductsPage() {
  const { supplierProfile } = useAuth()
  const outletContext = useOutletContext()
  const [statusFilter, setStatusFilter] = useState('all')
  const [search, setSearch] = useState('')
  const [feedback, setFeedback] = useState('')

  const [modalOpen, setModalOpen] = useState(false)
  const [editingProduct, setEditingProduct] = useState(null)
  const [form, setForm] = useState(EMPTY_PRODUCT)
  const [slugTouched, setSlugTouched] = useState(false)
  const [images, setImages] = useState([])
  const [imageUrlInput, setImageUrlInput] = useState('')
  const [uploading, setUploading] = useState(false)
  const [saving, setSaving] = useState(false)
  const [deleteTarget, setDeleteTarget] = useState(null)
  const [ratingsTarget, setRatingsTarget] = useState(null)

  const isSuspended =
    supplierProfile?.status === 'suspended' || supplierProfile?.status === 'rejected'

  const fetcher = useCallback(async () => {
    const [products, categories] = await Promise.all([
      fetchSupplierProducts(supplierProfile.id, { status: statusFilter, search }),
      fetchActiveCategories(),
    ])
    return { products, categories }
  }, [supplierProfile.id, statusFilter, search])

  const {
    data,
    loading,
    error,
    setError,
    reload: load,
  } = useSupplierResource(fetcher, { products: [], categories: [] })

  const products = data?.products || []
  const categories = data?.categories || []

  const openCreate = () => {
    setEditingProduct(null)
    setForm(EMPTY_PRODUCT)
    setSlugTouched(false)
    setImages([])
    setImageUrlInput('')
    setModalOpen(true)
  }

  const openEdit = (product) => {
    setEditingProduct(product)
    setForm({
      name: product.name,
      slug: product.slug || slugify(product.name),
      sku: product.sku || '',
      category_id: product.category_id || '',
      description: product.description || '',
      unit: product.unit || 'piece',
      price: String(product.price),
      currency: product.currency || 'RWF',
      stock_quantity: product.stock_quantity ?? 0,
      is_active: Boolean(product.is_active),
      resubmit: product.status === 'rejected',
    })
    setSlugTouched(true)
    const sorted = [...(product.images || [])].sort(
      (a, b) => Number(b.is_primary) - Number(a.is_primary) || a.sort_order - b.sort_order
    )
    setImages(sorted.map((img) => ({ image_url: img.image_url, is_primary: Boolean(img.is_primary) })))
    setImageUrlInput('')
    setModalOpen(true)
  }

  const handleNameChange = (value) => {
    setForm((prev) => ({
      ...prev,
      name: value,
      slug: slugTouched ? prev.slug : slugify(value),
    }))
  }

  const handleFileUpload = async (e) => {
    const files = Array.from(e.target.files || [])
    if (files.length === 0) return
    setUploading(true)
    setError('')
    try {
      const urls = await Promise.all(
        files.map((file) => uploadProductImage(supplierProfile.id, file))
      )
      setImages((prev) => {
        const next = [...prev]
        for (const url of urls) {
          next.push({ image_url: url, is_primary: next.length === 0 })
        }
        return next
      })
    } catch (err) {
      setError(formatError(err))
    } finally {
      setUploading(false)
      e.target.value = ''
    }
  }

  const addImageUrl = () => {
    const url = imageUrlInput.trim()
    if (!url) return
    setImages((prev) => [...prev, { image_url: url, is_primary: prev.length === 0 }])
    setImageUrlInput('')
  }

  const setPrimaryImage = (idx) => {
    setImages((prev) => prev.map((img, i) => ({ ...img, is_primary: i === idx })))
  }

  const removeImage = (idx) => {
    setImages((prev) => {
      const filtered = prev.filter((_, i) => i !== idx)
      if (filtered.length > 0 && !filtered.some((img) => img.is_primary)) {
        filtered[0] = { ...filtered[0], is_primary: true }
      }
      return filtered
    })
  }

  const handleSave = async (e) => {
    e.preventDefault()
    setSaving(true)
    setError('')
    setFeedback('')
    try {
      await saveSupplierProduct({
        supplierId: supplierProfile.id,
        productId: editingProduct?.id || null,
        payload: form,
        images,
      })
      setModalOpen(false)
      setFeedback(
        editingProduct
          ? `Product "${form.name}" updated.`
          : `Product "${form.name}" created and submitted for admin approval.`
      )
      load()
      outletContext?.refreshBadgeCounts?.()
    } catch (err) {
      setError(formatError(err))
    } finally {
      setSaving(false)
    }
  }

  const confirmDelete = async () => {
    if (!deleteTarget) return
    const target = deleteTarget
    setDeleteTarget(null)
    setError('')
    setFeedback('')
    try {
      await deleteSupplierProduct(supplierProfile.id, target.id)
      setFeedback(`Product "${target.name}" deleted.`)
      load()
      outletContext?.refreshBadgeCounts?.()
    } catch (err) {
      setError(formatError(err))
    }
  }

  const getPrimaryThumb = (product) => {
    const sorted = [...(product.images || [])].sort(
      (a, b) => Number(b.is_primary) - Number(a.is_primary) || a.sort_order - b.sort_order
    )
    return sorted[0]?.image_url || ''
  }

  return (
    <>
      <div className="page-toolbar">
        <div className="tab-strip" role="tablist" aria-label="Product approval status filter">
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
          <label htmlFor="sup-product-search" className="visually-hidden">
            Search your products
          </label>
          <input
            id="sup-product-search"
            type="search"
            className="input"
            style={{ width: '230px' }}
            placeholder="Search name, SKU, category..."
            value={search}
            onChange={(e) => setSearch(e.target.value)}
          />
          <button type="button" className="btn btn-secondary" onClick={load} disabled={loading}>
            <RefreshCw size={16} aria-hidden="true" />
            <span>Refresh</span>
          </button>
          <button
            type="button"
            className="btn btn-primary"
            disabled={isSuspended}
            onClick={openCreate}
          >
            <Plus size={16} aria-hidden="true" />
            <span>Add Product</span>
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
            <div className="empty-state">No products found. Click "Add Product" to create your first listing.</div>
          ) : (
            <table className="data-table">
              <thead>
                <tr>
                  <th>Product</th>
                  <th>Category</th>
                  <th>Price</th>
                  <th>Stock</th>
                  <th>Rating</th>
                  <th>Approval Status</th>
                  <th>Updated</th>
                  <th>Actions</th>
                </tr>
              </thead>
              <tbody>
                {products.map((product) => {
                  const thumb = getPrimaryThumb(product)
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
                              {product.sku ? `SKU: ${product.sku} · ` : ''}
                              {product.unit} · {product.is_active ? 'Visible' : 'Hidden'}
                            </div>
                          </div>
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
                        {product.status === 'rejected' && product.rejection_reason ? (
                          <div className="cell-sub" style={{ color: 'var(--danger-text)', marginTop: '0.2rem' }}>
                            Reason: {product.rejection_reason}
                          </div>
                        ) : null}
                      </td>
                      <td className="cell-sub">{formatDateTime(product.updated_at)}</td>
                      <td>
                        <div className="actions-row">
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            aria-label={`Reviews for ${product.name}`}
                            onClick={() => setRatingsTarget(product)}
                          >
                            <Star size={14} aria-hidden="true" />
                            <span>Reviews</span>
                          </button>
                          <button
                            type="button"
                            className="btn btn-secondary btn-sm"
                            disabled={isSuspended}
                            onClick={() => openEdit(product)}
                          >
                            {product.status === 'rejected' ? (
                              <>
                                <RotateCcw size={14} aria-hidden="true" />
                                <span>Edit & Resubmit</span>
                              </>
                            ) : (
                              <>
                                <Edit3 size={14} aria-hidden="true" />
                                <span>Edit</span>
                              </>
                            )}
                          </button>
                          <button
                            type="button"
                            className="btn btn-danger btn-sm"
                            onClick={() => setDeleteTarget(product)}
                          >
                            <Trash2 size={14} aria-hidden="true" />
                            <span>Delete</span>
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
        open={modalOpen}
        onClose={() => setModalOpen(false)}
        title={editingProduct ? `Edit "${editingProduct.name}"` : 'Add New Product'}
        wide
        closedby="closerequest"
      >
        <form onSubmit={handleSave}>
          {editingProduct?.status === 'rejected' && editingProduct.rejection_reason ? (
            <div className="alert alert-error" style={{ marginBottom: '1rem' }}>
              <span>
                <strong>Admin rejection feedback:</strong> {editingProduct.rejection_reason}
              </span>
            </div>
          ) : null}

          <div className="detail-grid" style={{ marginBottom: '1rem' }}>
            <div className="form-field" style={{ marginBottom: 0 }}>
              <label htmlFor="prod-name">
                Product name <span aria-hidden="true">*</span>
              </label>
              <input
                id="prod-name"
                name="name"
                type="text"
                className="input"
                required
                autoFocus
                value={form.name}
                onChange={(e) => handleNameChange(e.target.value)}
              />
            </div>

            <div className="form-field" style={{ marginBottom: 0 }}>
              <label htmlFor="prod-category">Category</label>
              <select
                id="prod-category"
                name="category_id"
                className="select"
                value={form.category_id}
                onChange={(e) => setForm((p) => ({ ...p, category_id: e.target.value }))}
              >
                <option value="">Uncategorized</option>
                {categories.map((cat) => (
                  <option key={cat.id} value={cat.id}>
                    {cat.name}
                  </option>
                ))}
              </select>
            </div>
          </div>

          <div className="detail-grid" style={{ marginBottom: '1rem' }}>
            <div className="form-field" style={{ marginBottom: 0 }}>
              <label htmlFor="prod-price">
                Price ({form.currency}) <span aria-hidden="true">*</span>
              </label>
              <input
                id="prod-price"
                name="price"
                type="number"
                step="0.01"
                min="0"
                className="input"
                required
                value={form.price}
                onChange={(e) => setForm((p) => ({ ...p, price: e.target.value }))}
              />
            </div>

            <div className="form-field" style={{ marginBottom: 0 }}>
              <label htmlFor="prod-stock">
                Stock quantity <span aria-hidden="true">*</span>
              </label>
              <input
                id="prod-stock"
                name="stock_quantity"
                type="number"
                min="0"
                className="input"
                required
                value={form.stock_quantity}
                onChange={(e) => setForm((p) => ({ ...p, stock_quantity: e.target.value }))}
              />
            </div>

            <div className="form-field" style={{ marginBottom: 0 }}>
              <label htmlFor="prod-unit">Unit</label>
              <input
                id="prod-unit"
                name="unit"
                type="text"
                className="input"
                value={form.unit}
                onChange={(e) => setForm((p) => ({ ...p, unit: e.target.value }))}
                placeholder="piece, kg, box..."
              />
            </div>
          </div>

          <div className="detail-grid" style={{ marginBottom: '1rem' }}>
            <div className="form-field" style={{ marginBottom: 0 }}>
              <label htmlFor="prod-sku">SKU (optional)</label>
              <input
                id="prod-sku"
                name="sku"
                type="text"
                className="input mono"
                value={form.sku}
                onChange={(e) => setForm((p) => ({ ...p, sku: e.target.value }))}
              />
            </div>

            <div className="form-field" style={{ marginBottom: 0 }}>
              <label htmlFor="prod-slug">Slug</label>
              <input
                id="prod-slug"
                name="slug"
                type="text"
                className="input mono"
                value={form.slug}
                onChange={(e) => {
                  setSlugTouched(true)
                  setForm((p) => ({ ...p, slug: e.target.value }))
                }}
              />
            </div>

            <div className="form-field" style={{ marginBottom: 0 }}>
              <label>Listing visibility</label>
              <div className="checkbox-row">
                <input
                  id="prod-active"
                  name="is_active"
                  type="checkbox"
                  checked={form.is_active}
                  onChange={(e) => setForm((p) => ({ ...p, is_active: e.target.checked }))}
                />
                <label htmlFor="prod-active" style={{ fontWeight: 500 }}>
                  Active in storefront (when approved)
                </label>
              </div>
            </div>
          </div>

          <div className="form-field">
            <label htmlFor="prod-description">Description</label>
            <textarea
              id="prod-description"
              name="description"
              className="textarea"
              value={form.description}
              onChange={(e) => setForm((p) => ({ ...p, description: e.target.value }))}
            />
          </div>

          <div className="form-field">
            <label>Product Images</label>
            <div className="actions-row">
              <label htmlFor="prod-image-upload" className="btn btn-secondary btn-sm">
                <Upload size={14} aria-hidden="true" />
                <span>{uploading ? 'Uploading...' : 'Upload Image(s)'}</span>
              </label>
              <input
                id="prod-image-upload"
                type="file"
                accept="image/*"
                multiple
                className="visually-hidden"
                disabled={uploading}
                onChange={handleFileUpload}
              />

              <label htmlFor="prod-image-url" className="visually-hidden">
                Add image by URL
              </label>
              <input
                id="prod-image-url"
                type="url"
                className="input"
                style={{ maxWidth: '300px' }}
                placeholder="Or paste image URL..."
                value={imageUrlInput}
                onChange={(e) => setImageUrlInput(e.target.value)}
              />
              <button type="button" className="btn btn-secondary btn-sm" onClick={addImageUrl}>
                Add URL
              </button>
            </div>

            {images.length > 0 ? (
              <div className="image-upload-grid">
                {images.map((img, idx) => (
                  <div key={`${img.image_url}-${idx}`} className="image-card">
                    <img src={img.image_url} alt={`Product preview ${idx + 1}`} />
                    <button
                      type="button"
                      className={`btn btn-sm ${img.is_primary ? 'btn-primary' : 'btn-secondary'}`}
                      onClick={() => setPrimaryImage(idx)}
                    >
                      <Star size={12} aria-hidden="true" />
                      <span>{img.is_primary ? 'Primary' : 'Set primary'}</span>
                    </button>
                    <button
                      type="button"
                      className="btn btn-danger btn-sm"
                      onClick={() => removeImage(idx)}
                    >
                      Remove
                    </button>
                  </div>
                ))}
              </div>
            ) : (
              <span className="form-hint">Upload at least one clear product photo.</span>
            )}
          </div>

          {editingProduct?.status === 'rejected' ? (
            <div className="checkbox-row" style={{ marginBottom: '0.75rem' }}>
              <input
                id="prod-resubmit"
                type="checkbox"
                checked={form.resubmit}
                onChange={(e) => setForm((p) => ({ ...p, resubmit: e.target.checked }))}
              />
              <label htmlFor="prod-resubmit" style={{ fontWeight: 600 }}>
                Resubmit for administrator approval
              </label>
            </div>
          ) : null}

          <div className="actions-row" style={{ justifyContent: 'flex-end' }}>
            <button type="button" className="btn btn-secondary" onClick={() => setModalOpen(false)}>
              Cancel
            </button>
            <button type="submit" className="btn btn-primary" disabled={saving || uploading}>
              {saving ? 'Saving...' : editingProduct ? 'Save Changes' : 'Create Product'}
            </button>
          </div>
        </form>
      </ModalDialog>

      <ModalDialog
        open={Boolean(deleteTarget)}
        onClose={() => setDeleteTarget(null)}
        title={`Delete "${deleteTarget?.name}"?`}
      >
        <p style={{ marginTop: 0 }}>
          This permanently removes the product from your catalog. Existing past order snapshots are
          preserved.
        </p>
        <div className="actions-row" style={{ justifyContent: 'flex-end' }}>
          <button type="button" className="btn btn-secondary" autoFocus onClick={() => setDeleteTarget(null)}>
            Cancel
          </button>
          <button type="button" className="btn btn-danger" onClick={confirmDelete}>
            Delete Product
          </button>
        </div>
      </ModalDialog>

      <ModalDialog
        open={Boolean(ratingsTarget)}
        onClose={() => setRatingsTarget(null)}
        title={ratingsTarget ? `Ratings & Reviews — ${ratingsTarget.name}` : 'Product Ratings'}
        wide
      >
        {ratingsTarget ? (
          <ProductRatingsPanel product={ratingsTarget} fetchRatings={fetchSupplierProductRatings} />
        ) : null}
      </ModalDialog>
    </>
  )
}

